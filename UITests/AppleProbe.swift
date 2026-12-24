import XCTest

/// Measures Apple's Arabic keyboard by coordinates, so no key lookup can fail.
final class AppleProbe: XCTestCase {
    let app = XCUIApplication()
    var kb = CGRect.zero
    let tag = ProcessInfo.processInfo.environment["LOOK"] ?? "light"

    func shot(_ n: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/kb-\(tag)-\(n).png"))
    }
    func tree(_ n: String) {
        try? app.keyboards.firstMatch.debugDescription.write(toFile: "/tmp/kb-\(tag)-\(n).txt", atomically: true, encoding: .utf8)
    }
    func at(_ x: CGFloat, _ row: Int) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: kb.minY + 7 + CGFloat(row) * 56 + 28))
    }
    func open() {
        app.launch()
        app.textViews["field"].tap()
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 30)
        sleep(3)
        for n in ["Continue", "متابعة", "إكمال"] where app.buttons[n].exists { app.buttons[n].tap(); sleep(1) }
        kb = app.keyboards.firstMatch.frame
    }
    func col(_ i: Int) -> CGFloat { 6.67 + CGFloat(i) * 39.333 + 16.7 }

    /// The English keyboard: capitals, digits, symbols, and what long presses hide.
    func testEnglish() {
        open(); shot("en"); tree("en")
        at(31, 2).tap(); sleep(1); shot("en-shift")
        at(31, 2).doubleTap(); sleep(1); shot("en-caps")
        at(31, 2).tap(); sleep(1)
        at(30, 3).tap(); sleep(1); shot("en-num"); tree("en-num")
        at(30, 2).tap(); sleep(1); shot("en-sym"); tree("en-sym")
        at(30, 3).tap(); sleep(1)
        let u: CGFloat = 43.4
        for (i, l) in "qwertyuiop".enumerated() where "eruio".contains(l) { press(at(6.67 + CGFloat(i) * u + 18, 0), "en-\(l)") }
        for (i, l) in "asdfghjkl".enumerated() where "asl".contains(l) { press(at(28.3 + CGFloat(i) * u + 18, 1), "en-\(l)") }
        press(at(71.3 + 2 * u + 18, 2), "en-c"); press(at(71.3 + 5 * u + 18, 2), "en-n")
    }
    func press(_ c: XCUICoordinate, _ n: String) {
        let done = expectation(description: n)
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.5) { self.shot("press-\(n)"); done.fulfill() }
        c.press(forDuration: 2.2)
        wait(for: [done], timeout: 10)
    }
}
