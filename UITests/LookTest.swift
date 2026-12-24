import XCTest

/// Uses the app the way its owner would, and takes pictures on the way.
final class LookTest: XCTestCase {
    private let app = XCUIApplication()
    private let look = ProcessInfo.processInfo.environment["LOOK"] ?? "light"

    override func setUp() { continueAfterFailure = true }

    private func shot(_ n: String) { try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/tj-\(look)-\(n).png")) }
    private func note(_ s: String) {
        let u = URL(fileURLWithPath: "/tmp/tj-\(look)-notes.txt")
        try? (((try? String(contentsOf: u, encoding: .utf8)) ?? "") + s + "\n").write(to: u, atomically: true, encoding: .utf8)
    }
    private func see(_ what: String, _ words: String, in a: XCUIApplication? = nil, seconds: Double = 12) {
        let e = (a ?? app).descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
        let ok = e.waitForExistence(timeout: seconds)
        note("\(ok ? "ok  " : "FAIL") \(what)")
        XCTAssertTrue(ok, what)
    }
    private func tap(_ name: String) {
        let e = app.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
        guard e.waitForExistence(timeout: 8) else { note("FAIL no button «\(name)»"); return XCTFail("no button \(name)") }
        e.tap()
    }

    func testApp() {
        app.launchEnvironment = ["TJ_KEY": ""]
        app.launch(); sleep(2)
        shot("a-first"); let card = app.buttons["احصل على مفتاح مجاني"].firstMatch.waitForExistence(timeout: 30) || app.links["احصل على مفتاح مجاني"].firstMatch.exists
        note("\(card ? "ok  " : "FAIL") asks for the key when there is none"); if !card { try? app.debugDescription.write(toFile: "/tmp/tj-\(look)-first.txt", atomically: true, encoding: .utf8) }
        app.terminate()

        app.launchEnvironment = ["TJ_KEY": "test-key", "TJ_IMAGE": "/tmp/bill.png"]
        app.launch(); usleep(1_200_000); shot("b-thinking")
        see("explains the picture", "فاتورة كهرباء سنوية"); sleep(1); shot("c-result")
        app.swipeUp(); sleep(1); shot("d-more")
        tap("هل أستطيع الدفع على أقساط؟")
        see("answers a question", "تقبل التقسيط"); sleep(1); shot("e-asked")
        tap("رد عليه"); sleep(1); shot("f-replies")
        tap("أريد الدفع على ثلاثة أقساط")
        see("writes the reply", "Raten bezahlen"); sleep(1); shot("g-reply")
        app.terminate()

        app.launchEnvironment = ["TJ_KEY": "test-key"]
        app.launch(); sleep(2); shot("h-home")
        see("remembers it", "فاتورة كهرباء سنوية")
        let field = app.descendants(matching: .any)["text"].firstMatch
        field.tap(); sleep(1)
        UIPasteboard.general.string = "Buongiorno, lunedì alle 9 passa il tecnico per il riscaldamento. È in casa?"
        field.press(forDuration: 1.3); sleep(1)
        for n in ["Paste", "لصق"] where app.menuItems[n].exists { app.menuItems[n].tap(); break }
        sleep(1); shot("i-typed")
        app.buttons["go"].firstMatch.tap()
        see("explains a text", "رسالة من صاحب البيت"); sleep(1); shot("j-text")
        app.navigationBars.buttons.firstMatch.tap(); sleep(1)

        // Arabic goes the other way.
        field.tap(); sleep(1)
        UIPasteboard.general.string = "نحب نبدّل الموعد لنهار الخميس"
        field.press(forDuration: 1.3); sleep(1)
        for n in ["Paste", "لصق"] where app.menuItems[n].exists { app.menuItems[n].tap(); break }
        sleep(1); app.buttons["go"].firstMatch.tap()
        see("puts Arabic into another language", "Raten"); sleep(1); shot("k-say")
        app.navigationBars.buttons.firstMatch.tap(); sleep(1)
        tap("الإعدادات"); sleep(1); shot("l-settings")
    }

    /// Chooses the app in Settings, then translates a word selected in Safari. Notes only: how iOS shows this may change.
    func testDefault() {
        app.launchEnvironment = ["TJ_KEY": "test-key"]
        app.launch(); sleep(2)
        tap("الإعدادات"); sleep(1)
        tap("اجعله التطبيق الأساسي للترجمة"); sleep(4); shot("m-defaults")
        let s = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        func press(_ names: [String]) -> Bool {
            for n in names {
                let e = s.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", n)).allElementsBoundByIndex.last { $0.isHittable }
                if let e { e.tap(); sleep(2); return true }
            }
            return false
        }
        func find(_ names: [String]) { for _ in 0..<4 { if press(names) { return }; s.swipeUp(); sleep(1) } }
        // The simulator opens the first page of Settings instead of the list of defaults.
        if !s.staticTexts["التطبيقات الافتراضية"].exists { find(["التطبيقات"]); shot("m-apps") }
        find(["التطبيقات الافتراضية", "Default Apps"]); shot("m-list")
        find(["ترجمة", "الترجمة", "Translation"])
        shot("n-translation")
        note("Turjuman among the phone's translators: \(press(["ترجمان"]) ? "ok   yes" : "NO")"); shot("o-chosen")

        let web = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        web.launch(); sleep(4)
        web.open(URL(string: "http://127.0.0.1:8099/page")!); sleep(5)
        for n in ["Continue", "متابعة"] where web.buttons[n].exists { web.buttons[n].tap(); sleep(1) }
        shot("p-page")
        web.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).press(forDuration: 1.4); sleep(2); shot("q-menu")
        var found = false
        for _ in 0..<4 where !found {
            for n in ["ترجمة", "Translate"] where web.menuItems[n].exists || web.buttons[n].exists {
                (web.menuItems[n].exists ? web.menuItems[n] : web.buttons[n]).firstMatch.tap(); found = true; break
            }
            if !found { let more = web.buttons.matching(NSPredicate(format: "label CONTAINS 'التالي' OR label CONTAINS 'Forward' OR label CONTAINS 'المزيد'")).firstMatch; if more.exists { more.tap(); sleep(1) } }
        }
        sleep(6); shot("r-sheet")
        note("translate in the menu: \(found)")
        try? web.debugDescription.write(toFile: "/tmp/tj-\(look)-web.txt", atomically: true, encoding: .utf8)
    }

    /// What the shortcut «اشرح الشاشة» does: a picture on the clipboard, and the app's own address.
    func testScreen() {
        app.launchEnvironment = ["TJ_KEY": "test-key"]
        app.launch(); sleep(2)
        UIPasteboard.general.image = UIImage(contentsOfFile: "/tmp/bill.png")
        app.open(URL(string: "turjuman://clipboard")!); sleep(3); shot("v-asks")
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for a in [home, app] {
            let b = a.buttons.matching(NSPredicate(format: "label CONTAINS 'السماح' AND NOT (label CONTAINS 'عدم')")).firstMatch
            if b.exists { b.tap(); break }
        }
        see("explains the screen", "فاتورة كهرباء سنوية", seconds: 20); shot("w-screen")
    }

    /// «مشاركة» in Photos.
    func testShare() {
        let p = XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow")
        p.launch()
        // Photos asks about notifications when it feels like it, sometimes only after ten seconds.
        let no = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["عدم السماح"]
        if no.waitForExistence(timeout: 25) { no.tap(); sleep(2) }
        for n in ["Continue", "متابعة", "Not Now", "ليس الآن"] where p.buttons[n].exists { p.buttons[n].tap(); sleep(2) }
        p.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 366, dy: 208)).tap(); sleep(3); shot("s-photo")
        let share = p.buttons.matching(NSPredicate(format: "label CONTAINS 'Share' OR label CONTAINS 'مشاركة'")).firstMatch
        guard share.waitForExistence(timeout: 5) else { note("no share button"); try? p.debugDescription.write(toFile: "/tmp/tj-\(look)-photos.txt", atomically: true, encoding: .utf8); return }
        share.tap(); sleep(4); shot("t-sheet")
        let ours = p.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'ترجمان'")).firstMatch
        if !ours.exists { p.cells.firstMatch.swipeLeft(); sleep(1) }
        guard ours.exists else { note("Turjuman not in the share sheet"); try? p.debugDescription.write(toFile: "/tmp/tj-\(look)-share.txt", atomically: true, encoding: .utf8); return }
        ours.tap(); sleep(8); shot("u-shared")
        note("ok   shared from Photos")
    }
}
