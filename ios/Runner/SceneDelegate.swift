import Flutter
import UIKit

/// Takes the files opened from chat, mail or Files.
class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    if let file = connectionOptions.urlContexts.first?.url { Files.shared.accept(file) }
  }

  override func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
    if let file = contexts.first?.url, file.isFileURL {
      Files.shared.accept(file)
    } else {
      super.scene(scene, openURLContexts: contexts)
    }
  }
}
