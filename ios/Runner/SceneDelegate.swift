import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    guard let receiver = UIApplication.shared.delegate as? AppDelegate else { return }
    for context in connectionOptions.urlContexts { receiver.receiveStudy(context.url) }
    for activity in connectionOptions.userActivities {
      if activity.activityType == NSUserActivityTypeBrowsingWeb, let url = activity.webpageURL {
        receiver.receiveStudy(url)
      }
    }
  }

  override func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
    guard let receiver = UIApplication.shared.delegate as? AppDelegate else {
      super.scene(scene, openURLContexts: contexts)
      return
    }
    let remaining = Set(contexts.filter { !receiver.receiveStudy($0.url) })
    if !remaining.isEmpty { super.scene(scene, openURLContexts: remaining) }
  }

  override func scene(_ scene: UIScene, continue activity: NSUserActivity) {
    if activity.activityType == NSUserActivityTypeBrowsingWeb, let url = activity.webpageURL,
      let receiver = UIApplication.shared.delegate as? AppDelegate, receiver.receiveStudy(url) { return }
    super.scene(scene, continue: activity)
  }
}
