import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var studyChannel: FlutterMethodChannel?
  private var pendingStudy: String?
  private var studyReceiverReady = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let launched = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "com.asodya.certifications/study_links", binaryMessenger: controller.binaryMessenger)
      studyChannel = channel
      channel.setMethodCallHandler { [weak self] call, result in
        guard call.method == "ready" else { result(FlutterMethodNotImplemented); return }
        self?.studyReceiverReady = true
        result(self?.pendingStudy)
        self?.pendingStudy = nil
      }
    }
    if let initialURL = launchOptions?[.url] as? URL { _ = receiveStudy(initialURL) }
    return launched
  }

  override func application(
    _ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if receiveStudy(url) { return true }
    return super.application(app, open: url, options: options)
  }

  override func application(
    _ application: UIApplication, continue userActivity: NSUserActivity,
    restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void
  ) -> Bool {
    if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
      let url = userActivity.webpageURL, receiveStudy(url) { return true }
    return super.application(application, continue: userActivity, restorationHandler: restorationHandler)
  }

  private func receiveStudy(_ url: URL) -> Bool {
    let value = url.absoluteString
    let pattern = #"^(?:https://certifications\.asodya\.com|asodya-certifications://open)/v1/studies/[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$"#
    guard value.utf8.count <= 256,
      value.range(of: pattern, options: .regularExpression) == value.startIndex..<value.endIndex
    else { return false }
    if studyReceiverReady { studyChannel?.invokeMethod("openStudy", arguments: value) }
    else { pendingStudy = value }
    return true
  }
}
