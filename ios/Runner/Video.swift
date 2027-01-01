import AVFoundation
import Accelerate
import CoreImage
import Flutter
import UIKit

private struct Trouble: LocalizedError {
  let errorDescription: String?
  init(_ text: String) { errorDescription = text }
}

/// Writes and reads videos with the coders of the device. The same calls as
/// Film.kt and Clip.kt answer on Android.
final class Video {
  static let shared = Video()
  private let studio = DispatchQueue(label: "org.playmaker.video")
  private var channel: FlutterMethodChannel?
  private var film: Film?
  private var clip: Clip?

  func listen(_ messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "playmaker/video", binaryMessenger: messenger)
    channel?.setMethodCallHandler { [weak self] call, result in
      guard let self else { return }
      // The screen stays on while a video is made.
      if call.method == "open" { UIApplication.shared.isIdleTimerDisabled = true }
      if call.method == "close" { UIApplication.shared.isIdleTimerDisabled = false }
      self.studio.async {
        do {
          let answer = try self.answer(call)
          DispatchQueue.main.async { result(answer) }
        } catch {
          let text = error.localizedDescription
          DispatchQueue.main.async { result(FlutterError(code: "video", message: text, details: nil)) }
        }
      }
    }
  }

  private func answer(_ call: FlutterMethodCall) throws -> Any? {
    let words = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "read":
      clip = nil
      clip = try Clip(
        words["path"] as! String, side: words["side"] as! Int,
        from: words["from"] as! Double, seconds: (words["seconds"] as! NSNumber).doubleValue)
      return clip!.length
    case "next":
      guard let (picture, time) = try clip?.next() else { return nil }
      return [FlutterStandardTypedData(bytes: picture), time]
    case "done": clip = nil
    case "open":
      film = try Film(
        words["path"] as! String, words["width"] as! Int, words["height"] as! Int, words["fps"] as! Int)
    case "add": try film!.add((call.arguments as! FlutterStandardTypedData).data)
    case "close":
      let done = film
      film = nil
      try done?.close(call.arguments as! Bool)
    default: throw Trouble(call.method)
    }
    return nil
  }
}

/// Writes RGBA pictures into an H.264 MP4.
private final class Film {
  private let writer: AVAssetWriter
  private let input: AVAssetWriterInput
  private let feed: AVAssetWriterInputPixelBufferAdaptor
  private let file: URL
  private let width: Int, height: Int, fps: Int
  private var frames = 0

  init(_ path: String, _ width: Int, _ height: Int, _ fps: Int) throws {
    (self.width, self.height, self.fps) = (width, height, fps)
    file = URL(fileURLWithPath: path)
    try? FileManager.default.removeItem(at: file)
    writer = try AVAssetWriter(outputURL: file, fileType: .mp4)
    input = AVAssetWriterInput(
      mediaType: .video,
      outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: width, AVVideoHeightKey: height,
        AVVideoColorPropertiesKey: [
          AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
          AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
          AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ],
        AVVideoCompressionPropertiesKey: [
          AVVideoAverageBitRateKey: 10_000_000,
          AVVideoExpectedSourceFrameRateKey: fps,
          AVVideoMaxKeyFrameIntervalKey: fps * 2,
        ],
      ])
    input.expectsMediaDataInRealTime = false
    feed = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
      ])
    writer.add(input)
    guard writer.startWriting() else { throw writer.error ?? Trouble("No encoder") }
    writer.startSession(atSourceTime: .zero)
  }

  func add(_ rgba: Data) throws {
    while !input.isReadyForMoreMediaData {
      if writer.status != .writing { throw writer.error ?? Trouble("The video stopped") }
      usleep(1000)
    }
    var made: CVPixelBuffer?
    guard let pool = feed.pixelBufferPool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made) == 0,
      let picture = made
    else { throw Trouble("No memory for the picture") }
    CVPixelBufferLockBaseAddress(picture, [])
    rgba.withUnsafeBytes { bytes in
      var from = vImage_Buffer(
        data: UnsafeMutableRawPointer(mutating: bytes.baseAddress!), height: vImagePixelCount(height),
        width: vImagePixelCount(width), rowBytes: width * 4)
      var to = vImage_Buffer(
        data: CVPixelBufferGetBaseAddress(picture)!, height: vImagePixelCount(height),
        width: vImagePixelCount(width), rowBytes: CVPixelBufferGetBytesPerRow(picture))
      vImagePermuteChannels_ARGB8888(&from, &to, [2, 1, 0, 3], vImage_Flags(kvImageNoFlags))
    }
    CVPixelBufferUnlockBaseAddress(picture, [])
    guard feed.append(picture, withPresentationTime: CMTime(value: CMTimeValue(frames), timescale: CMTimeScale(fps)))
    else { throw writer.error ?? Trouble("The video stopped") }
    frames += 1
  }

  func close(_ keep: Bool) throws {
    guard keep else {
      writer.cancelWriting()
      try? FileManager.default.removeItem(at: file)
      return
    }
    input.markAsFinished()
    writer.endSession(atSourceTime: CMTime(value: CMTimeValue(frames), timescale: CMTimeScale(fps)))
    let wait = DispatchSemaphore(value: 0)
    writer.finishWriting { wait.signal() }
    wait.wait()
    guard writer.status == .completed else { throw writer.error ?? Trouble("The video was not finished") }
  }
}

/// Reads a video as small upright JPEG pictures.
private final class Clip {
  let length: Double
  private let reader: AVAssetReader
  private let output: AVAssetReaderTrackOutput
  private let turn: CGAffineTransform
  private let side: Int, from: Double, seconds: Double
  private let painter = CIContext(options: [.cacheIntermediates: false])
  private let colours = CGColorSpace(name: CGColorSpace.sRGB)!
  private var last = -1.0, started = false

  init(_ path: String, side: Int, from: Double, seconds: Double) throws {
    (self.side, self.from, self.seconds) = (side, from, seconds)
    let film = AVURLAsset(url: URL(fileURLWithPath: path))
    guard let track = film.tracks(withMediaType: .video).first
    else { throw Trouble("There is no picture in this file.") }
    length = film.duration.seconds.isFinite ? film.duration.seconds : 0
    turn = track.preferredTransform
    reader = try AVAssetReader(asset: film)
    output = AVAssetReaderTrackOutput(
      track: track,
      outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
    output.alwaysCopiesSampleData = false
    guard reader.canAdd(output) else { throw Trouble("This kind of video cannot be read here.") }
    reader.add(output)
    reader.timeRange = CMTimeRange(
      start: CMTime(seconds: from, preferredTimescale: 600), duration: .positiveInfinity)
  }

  deinit { if started { reader.cancelReading() } }

  func next() throws -> (Data, Double)? {
    if !started {
      started = true
      guard reader.startReading() else { throw reader.error ?? Trouble("The video stopped.") }
    }
    while let sample = output.copyNextSampleBuffer() {
      let t = CMSampleBufferGetPresentationTimeStamp(sample).seconds - from
      if t > seconds { return nil }
      // More than 60 a second are not needed.
      guard t > -0.001, last < 0 || t - last >= 1 / 61.0, let picture = CMSampleBufferGetImageBuffer(sample)
      else { continue }
      last = t
      // The turn of the file counts from the top, a CIImage from the bottom.
      let still = CIImage(cvPixelBuffer: picture)
      let flip = CGAffineTransform(scaleX: 1, y: -1)
      var upright = still.transformed(by: flip.concatenating(turn).concatenating(flip))
      let scale = min(1, CGFloat(side) / max(upright.extent.width, upright.extent.height))
      upright = upright.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
      upright = upright.transformed(
        by: CGAffineTransform(translationX: -upright.extent.minX, y: -upright.extent.minY))
      let options = [
        CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.82
      ]
      guard let data = painter.jpegRepresentation(of: upright, colorSpace: colours, options: options)
      else { throw Trouble("This kind of video cannot be read here.") }
      return (data, t)
    }
    if reader.status == .failed { throw reader.error ?? Trouble("The video stopped.") }
    return nil
  }
}
