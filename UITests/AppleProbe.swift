import XCTest

final class AppleProbe: XCTestCase {
    let app = XCUIApplication()
    func shot(_ n: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/kb-\(n).png"))
        try? app.keyboards.firstMatch.debugDescription.write(toFile: "/tmp/kb-\(n).txt", atomically: true, encoding: .utf8)
    }
    func run(_ look: XCUIDevice.Appearance, _ tag: String) {
        XCUIDevice.shared.appearance = look
        app.launch()
        app.textViews["field"].tap()
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 20)
        sleep(3)
        for n in ["Continue", "متابعة", "إكمال"] where app.buttons[n].exists { app.buttons[n].tap(); sleep(1) }
        shot("\(tag)-ar")
        let kb = app.keyboards.firstMatch
        let k = kb.keys["ل"]
        if k.exists { k.press(forDuration: 0.25); k.press(forDuration: 1.6) }
        let a = kb.keys["ا"]
        if a.exists { a.press(forDuration: 1.8) }
        shot("\(tag)-ar-typed")
        for id in ["more", "numbers"] where kb.keys[id].exists { kb.keys[id].tap(); break }
        sleep(1); shot("\(tag)-ar-num")
        for id in ["shift"] {
            if kb.buttons[id].exists { kb.buttons[id].tap() } else if kb.keys[id].exists { kb.keys[id].tap() }
        }
        sleep(1); shot("\(tag)-ar-sym")
        for id in ["more", "letters"] where kb.keys[id].exists { kb.keys[id].tap(); break }
        sleep(1)
        let next = app.buttons.matching(NSPredicate(format: "identifier == 'Next keyboard' OR label CONTAINS[c] 'Next keyboard' OR label CONTAINS 'لوحة المفاتيح التالية'")).firstMatch
        if next.exists { next.tap(); sleep(2); shot("\(tag)-en")
            for id in ["more", "numbers"] where kb.keys[id].exists { kb.keys[id].tap(); break }
            sleep(1); shot("\(tag)-en-num") }
        try? app.debugDescription.write(toFile: "/tmp/kb-\(tag)-tree.txt", atomically: true, encoding: .utf8)
    }
    func testLight() { run(.light, "light") }
    func testDark() { run(.dark, "dark") }
}
