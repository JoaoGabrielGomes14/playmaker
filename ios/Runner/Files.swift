import AVFoundation
import Flutter
import UIKit
import UniformTypeIdentifiers

/// What the app asks of the device: files, sharing, printing and sound.
/// The same calls as MainActivity.kt answers on Android.
final class Files: NSObject {
  static let shared = Files()
  private var channel: FlutterMethodChannel?
  private var pending: [String: String]?
  private var player: AVAudioPlayer?

  func listen(_ messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "playmaker/files", binaryMessenger: messenger)
    channel?.setMethodCallHandler { [weak self] call, result in self?.answer(call, result) }
  }

  private var top: UIViewController? {
    let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    var page = (scene?.windows.first { $0.isKeyWindow } ?? scene?.windows.first)?.rootViewController
    while let next = page?.presentedViewController { page = next }
    return page
  }

  private func fail(_ code: String, _ error: Error? = nil) -> FlutterError {
    FlutterError(code: code, message: error?.localizedDescription, details: nil)
  }

  private func answer(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let words = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "take":
      result(pending)
      pending = nil
    case "share":
      do {
        try share(words["name"] as! String, words["text"] as? String, words["path"] as? String)
        result(nil)
      } catch { result(fail("share", error)) }
    case "print":
      let page = UIPrintInteractionController.shared
      let info = UIPrintInfo.printInfo()
      info.jobName = words["name"] as? String ?? ""
      page.printInfo = info
      page.printingItem = URL(fileURLWithPath: words["path"] as! String)
      page.present(animated: true)
      result(nil)
    case "sound":
      do {
        try AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
        player = try AVAudioPlayer(data: (call.arguments as! FlutterStandardTypedData).data)
        player?.play()
      } catch {
        // The timer still shows it.
      }
      result(nil)
    case "awake":
      UIApplication.shared.isIdleTimerDisabled = call.arguments as? Bool ?? false
      result(nil)
    case "browse":
      guard let page = URL(string: call.arguments as? String ?? "") else { return result(fail("browse")) }
      UIApplication.shared.open(page) { $0 ? result(nil) : result(self.fail("browse")) }
    default: result(FlutterMethodNotImplemented)
    }
  }

  // MARK: Sharing

  private func share(_ name: String, _ text: String?, _ path: String?) throws {
    let disk = FileManager.default
    let folder = disk.temporaryDirectory.appendingPathComponent("shared")
    try? disk.removeItem(at: folder)
    try disk.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appendingPathComponent(name)
    if let path {
      try disk.moveItem(at: URL(fileURLWithPath: path), to: file)
    } else {
      try Data((text ?? "").utf8).write(to: file)
    }
    guard let top else { throw CocoaError(.featureUnsupported) }
    let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
    // An iPad shows it beside something: here the middle of the page.
    sheet.popoverPresentationController?.sourceView = top.view
    sheet.popoverPresentationController?.sourceRect = CGRect(
      x: top.view.bounds.midX, y: top.view.bounds.midY, width: 1, height: 1)
    sheet.popoverPresentationController?.permittedArrowDirections = []
    top.present(sheet, animated: true)
  }

  /// A file somebody opened with Playmaker.
  func accept(_ file: URL) {
    let open = file.startAccessingSecurityScopedResource()
    defer { if open { file.stopAccessingSecurityScopedResource() } }
    let text = (try? Data(contentsOf: file)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    pending = ["name": file.lastPathComponent, "text": text]
    channel?.invokeMethod("received", arguments: nil)
  }
}
