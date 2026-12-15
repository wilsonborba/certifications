import XCTest

final class AppleLinkUITests: XCTestCase {
  @MainActor
  func testColdAndWarmPreparedStudyContinuation() {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.asodya.certifications")
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let link = URL(string: "asodya-certifications://open/v1/studies/00000000-0000-4000-8000-000000000079")!
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
    for phase in ["warm", "cold"] {
      if phase == "cold" { app.terminate() }
      XCUIDevice.shared.system.open(link)
      // A successful OS URL command is not acceptance of the system prompt.
      let openButton = springboard.buttons["Open"]
      if openButton.waitForExistence(timeout: 5) { openButton.tap() }
      XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
      let route = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "QA STUDY ROUTE VERIFIED")).firstMatch
      XCTAssertTrue(route.waitForExistence(timeout: 20))
      XCTAssertTrue(route.label.contains("/v1/studies/00000000-0000-4000-8000-000000000079"))
      XCTAssertTrue(app.staticTexts["QA KEYCHAIN ROUNDTRIP VERIFIED"].waitForExistence(timeout: 20))
      let picture = XCTAttachment(screenshot: app.screenshot())
      picture.name = phase + "-actual-study-continuation"
      picture.lifetime = .keepAlways
      add(picture)
    }
  }
}
