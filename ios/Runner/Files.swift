import AVFoundation
import Flutter
import UIKit
import UniformTypeIdentifiers

/// What the app asks of the device: files, sharing, printing, sound and the
/// folder of a club. The same calls as MainActivity.kt answers on Android.
final class Files: NSObject, UIDocumentPickerDelegate {
  static let shared = Files()
  private var channel: FlutterMethodChannel?
  private var pending: [String: String]?
  private var choosing: FlutterResult?
  private var player: AVAudioPlayer?
  private let shelf = DispatchQueue(label: "org.playmaker.folder")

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
    case "folder":
      choosing?(nil)
      choosing = result
      let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
      picker.delegate = self
      guard let top else {
        choosing = nil
        return result(fail("folder"))
      }
      top.present(picker, animated: true)
    case "list", "get", "put", "drop":
      shelf.async {
        do {
          let answer = try self.folder(call.method, words)
          DispatchQueue.main.async { result(answer) }
        } catch {
          DispatchQueue.main.async { result(self.fail(call.method, error)) }
        }
      }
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

  // MARK: The folder of a club

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let result = choosing
    choosing = nil
    guard let folder = urls.first else { result?(nil); return }
    let open = folder.startAccessingSecurityScopedResource()
    defer { if open { folder.stopAccessingSecurityScopedResource() } }
    do {
      let mark = try folder.bookmarkData()
      result?(["tree": mark.base64EncodedString(), "name": folder.lastPathComponent])
    } catch { result?(fail("folder", error)) }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    choosing?(nil)
    choosing = nil
  }

  private func folder(_ step: String, _ words: [String: Any]) throws -> Any? {
    guard let mark = Data(base64Encoded: words["tree"] as! String) else { throw CocoaError(.fileNoSuchFile) }
    var stale = false
    let folder = try URL(resolvingBookmarkData: mark, bookmarkDataIsStale: &stale)
    let open = folder.startAccessingSecurityScopedResource()
    defer { if open { folder.stopAccessingSecurityScopedResource() } }
    let disk = FileManager.default
    if step == "list" {
      return try disk.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        .map { plain($0.lastPathComponent) }
    }
    let file = folder.appendingPathComponent(words["name"] as! String)
    var trouble: NSError?
    var found: Result<Any?, Error> = .success(nil)
    let agent = NSFileCoordinator()
    switch step {
    case "get":
      // This also fetches a file that is still only in the cloud.
      agent.coordinate(readingItemAt: file, options: [], error: &trouble) { at in
        found = Result {
          let data = try Data(contentsOf: at)
          guard data.count <= words["most"] as! Int, let text = String(data: data, encoding: .utf8)
          else { throw CocoaError(.fileReadCorruptFile) }
          return text
        }
      }
    case "put":
      agent.coordinate(writingItemAt: file, options: .forReplacing, error: &trouble) { at in
        found = Result {
          try Data((words["text"] as! String).utf8).write(to: at, options: .atomic)
          return nil
        }
      }
    default:
      agent.coordinate(writingItemAt: file, options: .forDeleting, error: &trouble) { at in
        found = Result {
          try disk.removeItem(at: at)
          return nil
        }
      }
    }
    if let trouble { throw trouble }
    return try found.get()
  }

  /// iCloud names a file that is not on the device yet ".name.icloud".
  private func plain(_ name: String) -> String {
    name.hasPrefix(".") && name.hasSuffix(".icloud") ? String(name.dropFirst().dropLast(7)) : name
  }
}
