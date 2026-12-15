import XCTest
import Vision

final class SigninUITests: XCTestCase {
  private let expectedHost = "auth.asodya.com"

  private func recognizedText(_ app: XCUIApplication) throws -> [(String, CGRect)] {
    guard let image = app.screenshot().image.cgImage else {
      throw NSError(domain: "SigninQA", code: 1)
    }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    try VNImageRequestHandler(cgImage: image).perform([request])
    return (request.results ?? []).compactMap { observation in
      guard let candidate = observation.topCandidates(1).first else { return nil }
      return (candidate.string, observation.boundingBox)
    }
  }

  @MainActor
  private func tapRendered(_ text: String, app: XCUIApplication) throws {
    let button = app.buttons[text].firstMatch
    if button.waitForExistence(timeout: 5) && button.isHittable {
      button.tap()
      return
    }
    // Production Flutter may not expose a semantics tree until accessibility is
    // enabled. Validate the real rendered label before sending a native tap.
    for _ in 0..<20 {
      if let match = try recognizedText(app).first(where: {
        $0.0.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(text) == .orderedSame
      }) {
        app.coordinate(withNormalizedOffset: CGVector(dx: match.1.midX, dy: 1 - match.1.midY)).tap()
        return
      }
      Thread.sleep(forTimeInterval: 1)
    }
    XCTFail("The expected rendered native control was not found")
  }

  @MainActor
  func testProductionSignInOpensAuthAndRestoresPending() throws {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.asodya.certifications")
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
    try tapRendered("Log in", app: app)
    XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 30), "Real OS Safari must open")
    for title in ["Continue", "Start Browsing"] {
      let button = safari.buttons[title].firstMatch
      if button.exists && button.isHittable { button.tap() }
    }
    var hostSeen = false
    var emailSeen = false
    var passwordSeen = false
    for index in 0..<20 {
      // Keep URL and page content in memory only. There are no credentials and
      // no account approval in this test, and no Safari screenshot is retained.
      let address = safari.descendants(matching: .any).matching(
        NSPredicate(format: "value CONTAINS[c] %@", expectedHost)).firstMatch
      hostSeen = hostSeen || address.exists
      let words = try recognizedText(safari).map { $0.0.lowercased() }.joined(separator: " ")
      hostSeen = hostSeen || words.contains(expectedHost)
      emailSeen = emailSeen || words.contains("email") || words.contains("e-mail")
      passwordSeen = passwordSeen || words.contains("password")
      if hostSeen && emailSeen && passwordSeen { break }
      if index == 8 || index == 12 { safari.swipeUp() }
      Thread.sleep(forTimeInterval: 1)
    }
    XCTAssertTrue(hostSeen, "Expected Auth host must be visible")
    XCTAssertTrue(emailSeen && passwordSeen, "Ordinary email/password Auth form must render")
    app.activate()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
    app.terminate()
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
    // This is a real fresh process and the actual production Keychain restore.
    try tapRendered("Start again", app: app)
    // Start again destroys only this disposable device's pending handoff.
    let login = app.buttons["Log in"].firstMatch
    var clean = login.waitForExistence(timeout: 10)
    if !clean {
      clean = try recognizedText(app).contains { $0.0.caseInsensitiveCompare("Log in") == .orderedSame }
    }
    XCTAssertTrue(clean, "Pending handoff cleanup must return to ordinary login")
  }
}
