import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private var studyChannel: FlutterMethodChannel?
  private var pendingStudy: String?
  private var studyReceiverReady = false

  func configureStudyReceiver(_ controller: FlutterViewController) {
    let channel = FlutterMethodChannel(
      name: "com.asodya.certifications/study_links", binaryMessenger: controller.engine.binaryMessenger)
    studyChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "ready" else { result(FlutterMethodNotImplemented); return }
      self?.studyReceiverReady = true
      result(self?.pendingStudy)
      self?.pendingStudy = nil
    }
  }

  override func application(_ application: NSApplication, open urls: [URL]) {
    let pattern = #"^(?:https://certifications\.asodya\.com|asodya-certifications://open)/v1/studies/[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$"#
    for url in urls {
      let value = url.absoluteString
      guard value.utf8.count <= 256,
        value.range(of: pattern, options: .regularExpression) == value.startIndex..<value.endIndex
      else { continue }
      if studyReceiverReady { studyChannel?.invokeMethod("openStudy", arguments: value) }
      else { pendingStudy = value }
      mainFlutterWindow?.makeKeyAndOrderFront(nil)
      application.activate(ignoringOtherApps: true)
    }
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
}
