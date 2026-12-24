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

    func testPlanes() {
        open(); shot("ar"); tree("ar")
        at(30, 3).tap(); sleep(1); shot("num"); tree("num")
        at(30, 2).tap(); sleep(1); shot("sym"); tree("sym")
        at(30, 3).tap(); sleep(1)
        at(300, 3).tap(); sleep(1); shot("tashkeel"); tree("tashkeel")
    }
    func testPresses() {
        open()
        for r in 0..<3 { for c in 0..<(r == 2 ? 9 : 11) { press(at(col(c), r), "ar-\(r)-\(c)") } }
        press(at(300, 3), "ar-3-tashkeel")
        press(at(190, 3), "ar-3-space")
        at(30, 3).tap(); sleep(1)
        for r in 0..<2 { for c in 0..<10 { press(at(6.67 + CGFloat(c) * 43.3 + 18, r), "num-\(r)-\(c)") } }
    }
    func press(_ c: XCUICoordinate, _ n: String) {
        let done = expectation(description: n)
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.5) { self.shot("press-\(n)"); done.fulfill() }
        c.press(forDuration: 2.2)
        wait(for: [done], timeout: 10)
    }
}
