import XCTest

final class LookTest: XCTestCase {
    func shot(_ n: String) { try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/kb-\(n).png")) }
    func testLook() {
        let app = XCUIApplication(); app.launch()
        app.buttons["معاينة اللوحة"].firstMatch.tap()
        _ = app.otherElements["preview"].waitForExistence(timeout: 10)
        sleep(1); shot("light")
        app.buttons["داكن"].tap(); sleep(1); shot("dark")
    }
}
