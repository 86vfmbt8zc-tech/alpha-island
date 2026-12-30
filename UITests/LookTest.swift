import XCTest

/// Looks at the keyboard and uses it. Keys are pressed by place, since the letters live in another process.
final class LookTest: XCTestCase {
    private let app = XCUIApplication()
    private let look = ProcessInfo.processInfo.environment["LOOK"] ?? "light"

    override func setUp() { continueAfterFailure = true }

    private func shot(_ n: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/kb-\(look)-\(n).png"))
    }
    private func note(_ s: String) {
        let url = URL(fileURLWithPath: "/tmp/kb-\(look)-notes.txt")
        let old = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        try? (old + s + "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    // MARK: Turning the keyboard on, the way a person does it

    /// Runs first and alone, while the simulator still speaks English.
    func testEnable() {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        let ours = "لوحة ألفا"
        func tap(_ names: String...) {
            for _ in 0..<(names[0] == ours ? 14 : 4) {
                for n in names {
                    let e = settings.descendants(matching: .any).matching(NSPredicate(format: n == ours ? "label CONTAINS %@" : "label == %@", n)).allElementsBoundByIndex.last { $0.isHittable && $0.frame.midY < settings.frame.height * 0.82 }
                    if let e {
                        e.tap(); sleep(2)
                        return
                    }
                }
                // Not from the bottom: iOS 27 has its search field there.
                settings.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 0.05, thenDragTo: settings.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))); sleep(1)
            }
            note("Settings: no «\(names[0])»")
            try? settings.debugDescription.write(toFile: "/tmp/kb-settings-\(names[0].prefix(8)).txt", atomically: true, encoding: .utf8)
        }
        settings.launch(); sleep(3)
        tap("General"); tap("Keyboard"); tap("Keyboards"); shot("s1")
        if !settings.staticTexts[ours].exists {
            tap("Add New Keyboard", "Add New Keyboard…"); sleep(2); shot("s2")
            tap(ours); sleep(1); shot("s3")
        }
        tap(ours); sleep(1); shot("s4")
        let access = settings.switches.firstMatch
        _ = access.waitForExistence(timeout: 10)
        // The question comes up late on a slow machine, so the switch is asked again until it stays on.
        for _ in 0..<4 where access.value as? String != "1" {
            access.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
            let allow = settings.alerts.buttons["Allow"]
            if allow.waitForExistence(timeout: 15) { shot("s5"); allow.tap() }
            sleep(4)
        }
        XCTAssertEqual(access.value as? String, "1", "full access")
        note("full access switch: \(access.exists ? "\(access.value ?? "?")" : "missing")")
        shot("s6")
    }

    // MARK: The preview inside the app

    func testLook() {
        app.launchArguments = ["-lawha.key", "test-key"]
        app.launch()
        app.buttons["جرّب المفتاح"].firstMatch.tap()
        XCTAssertTrue(app.buttons["المفتاح يعمل"].firstMatch.waitForExistence(timeout: 20), "the app tries the key")
        shot("home")
        app.swipeUp(); sleep(1); shot("home-more")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'الشكل والحركة'")).firstMatch.tap()
        _ = app.otherElements["preview"].waitForExistence(timeout: 20)
        sleep(1); shot("preview-light")
        at(30, row(3)).tap(); sleep(1); shot("preview-digits")
        at(30, row(2)).tap(); sleep(1); shot("preview-symbols")
        at(30, row(3)).tap()
        for t in ["tw-black"] { app.buttons["theme.\(t)"].tap(); sleep(1); shot("theme-\(t)") }
        app.buttons["move.colours"].swipeUp(); sleep(1); shot("theme-moves")
        app.buttons["sound.typer"].tap(); sleep(1); shot("theme-sound")
        app.buttons["sound.typer"].swipeUp(); sleep(1); app.buttons["sound.velvet"].swipeUp(); sleep(1)
        for t in ["royal", "gilt", "sand"] { app.buttons["theme.\(t)"].tap(); sleep(1); shot("theme-\(t)") }
        app.buttons["theme.apple"].tap()
        app.buttons["عاين الداكن"].tap(); sleep(1); shot("preview-dark")
    }

    // MARK: The real keyboard

    private let rows = ["ض ص ث ق ف غ ع ه خ ح ج", "ش س ي ب ل ا ت ن م ك ة", "ء ظ ط ذ د ز ر و ى"].map { $0.split(separator: " ").map(String.init) }

    /// The app whose screen is touched.
    private lazy var front = app
    private func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        front.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
    }
    private func row(_ r: Int) -> CGFloat { 663 + 22 + CGFloat(r) * 56 }
    private func key(_ s: String) -> XCUICoordinate {
        if s == " " { return at(190, row(3)) }
        for (r, list) in rows.enumerated() { if let c = list.firstIndex(of: s) { return at(20 / 3 + CGFloat(c) * 39.333 + 16.7, row(r)) } }
        fatalError("no key \(s)")
    }
    private func type(_ s: String) { for c in s { key(String(c)).tap() } }
    private func digitKey(_ d: Int) -> XCUICoordinate { at(20 / 3 + CGFloat((d + 9) % 10) * 43.267 + 18.6, 635) }
    /// The words on the right of the strip.
    private var middle: XCUICoordinate { at(306, 585) }
    /// On the left, always there: into the pages and out of them, and the end of a recording.
    private var more: XCUICoordinate { at(23, 585) }
    /// On the right, always there: translation on or off.
    private var live: XCUICoordinate { at(414, 585) }
    /// The first key beside the tools, and the second.
    private var side: XCUICoordinate { at(90, 585) }
    private var second: XCUICoordinate { at(176, 585) }
    /// The key beside a translation, next to the switch of the alphabets.
    private var beside: XCUICoordinate { at(176, 585) }
    /// The languages as they stand on their page, the first at the top right.
    private func tongue(_ i: Int) -> XCUICoordinate { at(440 - 6.7 - 51 - CGFloat(i % 4) * 108.2, 607 + 26 + CGFloat(i / 4) * 50) }
    /// The tabs under the pages, from the right: wallet, manner, fonts, looks, moves, sounds.
    private func tab(_ i: Int) -> XCUICoordinate { at(402.9 - CGFloat(i) * 60.9, row(3)) }
    /// Through the corner of the strip to one of them. The same corner leads back.
    private func pages(_ i: Int) { more.tap(); sleep(1); tab(i).tap(); sleep(1) }
    /// The small keys on top of a page: the one on the left edits, the one on the right hides or colours.
    private var editing: XCUICoordinate { at(35, 627) }
    private var hiding: XCUICoordinate { at(385, 627) }
    private var mic: XCUICoordinate { at(176, 585) }
    private var voice: XCUICoordinate { at(263, 585) }
    private var scriptButton: XCUICoordinate { at(112, 585) }
    /// The right end of the strip: throws away what is being said. In its place the translation stands otherwise.
    private var cancel: XCUICoordinate { live }
    private var lang: XCUICoordinate { at(349, 585) }
    private var enter: XCUICoordinate { at(380, row(3)) }
    private var delete: XCUICoordinate { at(408, row(2)) }

    private var field: XCUIElement { app.textViews["field"] }
    private var text: String { field.value as? String ?? "?" }
    private func expect(_ what: String, _ wanted: String, seconds: Int = 12) {
        for _ in 0..<(seconds * 2) { if text == wanted { break }; usleep(500_000) }
        let got = text
        note("\(got == wanted ? "ok  " : "FAIL") \(what): «\(got.prefix(120))»" + (got == wanted ? "" : " wanted «\(wanted)»"))
        XCTAssertEqual(got, wanted, what)
    }

    /// The system explains its keyboard the first time; that page covers the keys.
    private func dismissTips() {
        for n in ["Continue", "متابعة", "إكمال"] where app.buttons[n].exists { app.buttons[n].tap(); sleep(2) }
    }

    /// Goes round the keyboards until ours swallows the settings line.
    private func reachOurs() {
        for i in 0..<8 {
            sleep(5)
            if !app.keyboards.firstMatch.exists { field.tap(); sleep(3) }
            // Our keyboard may be busy with it: a long line takes a while, and leaving would cut it short.
            for _ in 0..<20 {
                let now = text
                if now.isEmpty {
                    // It may have been read just before the globe was touched: then Apple's keyboard is up now.
                    guard app.keyboards.keys["q"].exists || app.keyboards.keys["Q"].exists else { return }
                    note("     Apple's keyboard is up, on to ours")
                    at(42, 916).tap(); sleep(3)
                    continue
                }
                sleep(2)
                if now == text { break }
            }
            dismissTips()
            shot("0-round\(i)")
            at(42, 916).tap()
        }
    }

    private func open(_ more: [String] = []) {
        // A long list of words makes a settings line of several thousand letters, the hardest case for the hand-over.
        app.launchArguments = ["-lawha.key", "test-key", "-lawha.name", "أمين", "-lawha.mail", "amine@example.com", "-lawha.words", (1...60).map { "كلمة\($0)" }.joined(separator: "،")] + more
        app.launch()
        app.buttons["تركيب المفتاح والتجربة"].firstMatch.tap()
        _ = field.waitForExistence(timeout: 20)
        sleep(4)
        shot("0-first")
        try? app.debugDescription.write(toFile: "/tmp/kb-\(look)-tree.txt", atomically: true, encoding: .utf8)
    }

    /// The key must reach the keyboard without being carried there: first by itself, then by copying it.
    /// Runs before the others, while the keyboard knows nothing yet. Enter translates only when there is a key.
    func testArrival() {
        var words = ""
        func start(_ env: [String: String], line: Bool = false) {
            app.launchArguments = ["-lawha.key", "test-key", "-lawha.name", "أمين", "-lawha.words", words]
            app.launchEnvironment = line ? env : env.merging(["LAWHA_NO_LINE": "1"]) { a, _ in a }
            app.launch()
            app.buttons["تركيب المفتاح والتجربة"].firstMatch.tap()
            _ = field.waitForExistence(timeout: 20)
            // A tap would move the cursor away from the end of the line.
            if !line { field.tap() }
            sleep(5)
            dismissTips()
        }
        let sea = "Ich gehe morgen ans Meer"
        start([:])
        for i in 0..<5 {
            key("س").tap(); sleep(1); enter.tap()
            for _ in 0..<12 { if text == sea { break }; usleep(500_000) }
            shot("0-arrival\(i)")
            if text == sea { break }
            app.terminate(); start([:])
            at(42, 916).tap(); sleep(3); dismissTips()
        }
        expect("the key arrives through the keychain", sea, seconds: 1)

        start(["LAWHA_FORGET": "1"])
        sleep(1); shot("0-nokey")
        key("س").tap(); sleep(1); enter.tap(); sleep(3)
        note("without a key Enter gives «\(text)»")
        delete.tap(); delete.tap()
        UIPasteboard.general.string = "test-copied"
        sleep(3); shot("0-copied")
        pasteFromStrip(); sleep(3)
        key("س").tap(); sleep(1); enter.tap()
        expect("the key arrives by copying it", sea)

        // Where a signer keeps the two apart, the line in the field has to bring everything, however long it is.
        words = (1...60).map { "كلمة\($0)" }.joined(separator: "،")
        start(["LAWHA_FORGET": "1"], line: true)
        for _ in 0..<40 { if text.isEmpty { break }; sleep(1) }
        expect("the long line is read and goes", "", seconds: 1)
        sleep(2)
        key("س").tap(); sleep(1); enter.tap()
        expect("the key arrives in the line", sea)
        shot("0-line")
        app.launchEnvironment = [:]
    }

    /// In an app of the older design, where the system leaves no space over a keyboard.
    func testOld() {
        open()
        reachOurs()
        let old = XCUIApplication(bundleIdentifier: "com.dh4hr1.oldhost")
        old.launch(); sleep(4)
        front = old
        let t = old.textViews["old"]
        t.tap(); sleep(3)
        for i in 0..<5 {
            shot("s-old\(i)")
            key("س").tap(); sleep(1); more.tap(); sleep(1); scriptButton.tap(); sleep(1); latinKey("q").tap(); sleep(1)
            let v = t.value as? String ?? ""
            note("old design, round \(i): «\(v)»")
            // Only on ours does the button on the strip change the alphabet.
            if v == "سq" {
                more.tap(); sleep(1); scriptButton.tap(); sleep(1); shot("s-old-ours")
                return signIn(old)
            }
            t.tap(); while (t.value as? String ?? "").isEmpty == false { delete.tap(); usleep(200_000) }
            at(42, 916).tap(); sleep(4)
        }
        XCTFail("our keyboard was not found in the old design")
    }

    /// The fields of a sign-in: his own details, and the number out of a message.
    private func signIn(_ old: XCUIApplication) {
        func value(_ n: String) -> String { old.textFields[n].value as? String ?? "" }
        old.textFields["mail"].tap(); sleep(4); shot("s-mail")
        middle.tap(); sleep(2)
        note("\(value("mail") == "amine@example.com" ? "ok  " : "FAIL") his address goes into its field: «\(value("mail"))»")
        XCTAssertEqual(value("mail"), "amine@example.com")
        old.textFields["code"].tap(); sleep(4); shot("s-code-empty")
        UIPasteboard.general.string = "Your verification code is 482913. Do not share it."
        sleep(4); shot("s-code")
        middle.tap(); sleep(3); allowPaste(); sleep(3); shot("s-code-in")
        note("\(value("code") == "482913" ? "ok  " : "FAIL") only the number is typed: «\(value("code"))»")
        XCTAssertEqual(value("code"), "482913")
        old.textFields["name"].tap(); sleep(3); shot("s-name")
        form(old)
        // The same field again and again: a keyboard that has gone must leave nothing behind. The log tells the memory.
        for _ in 0..<12 {
            old.buttons["hide"].tap(); usleep(800_000)
            old.textViews["old"].tap(); usleep(1_500_000)
        }
    }

    /// Addresses are Latin by themselves, his details follow the letters on the keys, and a field that says nothing gets what comes next.
    private func form(_ old: XCUIApplication) {
        func check(_ what: String, _ got: String, _ wanted: String) {
            note("\(got == wanted ? "ok  " : "FAIL") \(what): «\(got)»")
            XCTAssertEqual(got, wanted, what)
        }
        func value(_ n: String) -> String { old.textFields[n].value as? String ?? "" }
        old.textFields["mail"].tap(); sleep(3)
        latinKey("x").tap(); sleep(1); shot("f-mail")
        check("Latin letters by themselves in an address", value("mail").filter { $0 == "x" }.count == 2 ? "x" : value("mail"), "x")
        let t = old.textViews["old"], before = (t.value as? String ?? "").filter { $0 == "س" }.count
        t.tap(); sleep(3); key("س").tap(); sleep(1)
        check("and his own again after it", "\((t.value as? String ?? "").filter { $0 == "س" }.count)", "\(before + 1)")
        old.textFields["first"].tap(); sleep(3); shot("f-first-ar")
        scriptButton.tap(); sleep(1); shot("f-first-en")
        middle.tap(); sleep(1)
        check("his name in the letters on the keys", value("first"), "Salem")
        old.textFields["free"].tap(); sleep(3); shot("f-free")
        middle.tap(); sleep(1)
        check("what comes next in a form", value("free"), "Hedi")
        scriptButton.tap(); sleep(1)
    }

    /// The space bar moves the cursor: letter by letter, through both alphabets, and from line to line.
    func testCursor() {
        open()
        reachOurs()
        guard text.isEmpty else { return XCTFail("not our keyboard") }
        live.tap(); sleep(1)
        func steer(_ dx: CGFloat, _ v: CGFloat = 60) {
            at(190, row(3)).press(forDuration: 0.9, thenDragTo: at(190 + dx, row(3)), withVelocity: XCUIGestureVelocity(v), thenHoldForDuration: 0.4)
            sleep(1)
        }
        type("سلام عليكم"); sleep(1)
        steer(12); key("ب").tap()
        expect("one letter to the right", "سلام عليكبم")
        steer(-40); key("ن").tap()
        expect("to the end and no further", "سلام عليكبمن")
        steer(200, 900); key("و").tap()
        expect("quickly to the beginning", "وسلام عليكبمن")
        steer(-200, 900); clearField()
        type("قل "); scriptButton.tap(); sleep(1); for c in "ok" { latinKey(String(c)).tap() }
        scriptButton.tap(); sleep(1); type(" من")
        expect("two alphabets", "قل ok من")
        steer(200, 40); key("و").tap()
        expect("through Latin letters without being caught in them", "وقل ok من")
        steer(-200, 40); key("ه").tap()
        expect("and all the way back", "وقل ok منه")
        clearField()
        type("سلام"); enter.tap(); type("من"); sleep(1)
        steer(75, 60); key("ب").tap(); sleep(1)
        let lines = text.split(separator: "\n").map(String.init)
        note("\(lines.first?.contains("ب") == true && lines.count == 2 ? "ok  " : "FAIL") into the line above: «\(text)»")
        XCTAssertTrue(lines.first?.contains("ب") == true && lines.count == 2, "into the line above")
        steer(-200, 900); steer(-200, 900); clearField()
        // A longer one on three rows: up a row, and another finger that shows the place.
        type("نجي بعد ساعة نشوفك في القهوة"); sleep(1)
        at(190, row(3)).press(forDuration: 1.6, thenDragTo: at(190, row(3) - 34), withVelocity: 60, thenHoldForDuration: 0.8); sleep(1)
        key("ب").tap(); sleep(1)
        let up = text
        note("\(up.hasSuffix("في القهوة") && up.count == 29 ? "ok  " : "FAIL") up a row: «\(up)»")
        XCTAssertTrue(up.hasSuffix("في القهوة") && up.count == 29, "up a row")
        _ = HoldAndTap(at(190, row(3)).screenPoint, at(425, row(0)).screenPoint); sleep(1)
        key("ب").tap(); sleep(1)
        note("\(text.prefix(2).contains("ب") ? "ok  " : "FAIL") another finger shows the place: «\(text)»")
        XCTAssertTrue(text.prefix(2).contains("ب"), "another finger shows the place")
        for _ in 0..<3 { steer(-200, 900) }
        clearField()
        // For the film: letters that fall to sand, one by one and in a row.
        type("نحبكم"); sleep(1)
        for _ in 0..<2 { delete.tap(); sleep(1) }
        delete.press(forDuration: 1.5); sleep(1)
        live.tap()
    }

    /// Whole sentences at the pace of quick thumbs, and quicker. Every letter has to arrive, in order.
    func testFast() {
        open()
        reachOurs()
        let text = "نحب نكتب بسرعة كبيرة وما يضيع حتى حرف من الكلام هذا"
        // The last is quicker than anyone types.
        for (gap, hold) in [(0.14, 0.07), (0.1, 0.06), (0.08, 0.05), (0.06, 0.04)] {
            clearField()
            let points = text.map { NSValue(cgPoint: key(String($0)).screenPoint) }
            let sent = TapFast(points, gap, hold)
            sleep(3)
            let got = field.value as? String ?? ""
            shot("v-\(Int(gap * 1000))")
            note("\(got.trimmingCharacters(in: .whitespaces) == text ? "ok  " : "FAIL") every \(Int(gap * 1000)) ms, sent \(sent): «\(got)»")
        }
        // Two thumbs, the next one down before the last is up. XCTest renumbers the fingers when one lifts, so this is only looked at.
        clearField()
        note("two thumbs: \(TapFast("نحب نكتب".map { NSValue(cgPoint: key(String($0)).screenPoint) }, 0.1, 0.11))")
        sleep(3)
        note("     «\(field.value as? String ?? "")»")
        sleep(2)
    }

    /// The strip while someone types without a pause, with the translation on and off. The keyboard notes every change an eye would see.
    func testSteady() {
        open()
        reachOurs()
        let text = "غدوة نمشي للبحر مع صحابي ونرجعو في الليل"
        for part in ["on", "off"] {
            clearField()
            if part == "off" { live.tap(); sleep(3) }
            note("steady \(part) begins")
            _ = TapFast(text.map { NSValue(cgPoint: key(String($0)).screenPoint) }, 0.24, 0.07)
            shot("w-\(part)-last")
            sleep(4); shot("w-\(part)-rest")
            note("steady \(part) ends: «\(self.text)»")
            sleep(2)
        }
        live.tap(); sleep(1)
    }

    /// Into every page and out again, at rest and in the middle of a message. The keyboard notes how long each takes.
    func testPages() {
        open()
        reachOurs()
        clearField(); sleep(2); shot("p-rest")
        more.tap(); sleep(1); allowPaste()
        for (i, n) in ["wallet", "style", "fonts", "looks", "moves", "sounds", "touch"].enumerated() { tab(i).tap(); usleep(700_000); shot("p-\(n)") }
        // As fast as a thumb goes.
        _ = TapFast((0..<18).map { NSValue(cgPoint: tab([0, 3, 5, 2, 4, 1][$0 % 6]).screenPoint) }, 0.16, 0.05); sleep(1); shot("p-quick")
        more.tap(); sleep(1); shot("p-back")
        _ = TapFast((0..<12).map { _ in NSValue(cgPoint: more.screenPoint) }, 0.18, 0.05); sleep(1); shot("p-in-out")
        type("سلام"); expect("the letters are back at once", "سلام")
        sleep(3); shot("p-typed")
        more.tap(); sleep(1); shot("p-typed-pages")
        scriptButton.tap(); sleep(1); shot("p-typed-script"); more.tap(); sleep(1); scriptButton.tap(); sleep(1)
        clearField()
    }

    /// The alphabet stays as it was left, whatever happens in between.
    func testKeeps() {
        open()
        reachOurs()
        let place = latinKey("q")   // another letter in Arabic
        func check(_ what: String, latin: Bool) {
            clearField()
            place.tap(); sleep(2)
            // iOS keeps a tap for itself when it closes the menu of the field.
            if text.isEmpty { place.tap(); sleep(2) }
            let ok = text.count == 1 && text.first!.isASCII == latin
            shot("w-\(what.replacingOccurrences(of: " ", with: "-"))")
            note("\(ok ? "ok  " : "FAIL") \(what), \(latin ? "English" : "Arabic") as it was left: «\(text)»")
            clearField()
        }
        func away() { XCUIDevice.shared.press(.home); sleep(4); app.activate(); sleep(4); if !app.keyboards.firstMatch.exists { field.tap(); sleep(3) } }
        let old = XCUIApplication(bundleIdentifier: "com.dh4hr1.oldhost")
        clearField()
        scriptButton.tap(); sleep(2)
        check("right after the switch", latin: true)
        away()
        check("home and back", latin: true)
        old.launch(); sleep(4); old.textViews["old"].tap(); sleep(5)
        app.activate(); sleep(4)
        if !app.keyboards.firstMatch.exists { field.tap(); sleep(3) }
        check("through another app", latin: true)
        // Changed in another app while the keyboard of this one waits behind it.
        old.activate(); sleep(3)
        if !old.keyboards.firstMatch.exists { old.textViews["old"].tap(); sleep(4) }
        // A tap goes to the app in front, and asking another one brings that one up.
        front = old
        let there = old.textViews["old"].value as? String ?? ""
        if !there.isEmpty { more.tap(); sleep(1); scriptButton.tap() } else { scriptButton.tap() }
        sleep(2); shot("w-changed-elsewhere")
        front = app
        app.activate(); sleep(4)
        if !app.keyboards.firstMatch.exists { field.tap(); sleep(3) }
        check("changed in another app", latin: false)
        scriptButton.tap(); sleep(2)
        check("and to English again", latin: true)
        scriptButton.tap(); sleep(2)
        check("switched back", latin: false)
        away()
        check("home and back again", latin: false)
        scriptButton.tap(); sleep(2)
        app.terminate(); sleep(2)
        open()
        check("app closed and opened", latin: true)
        scriptButton.tap(); sleep(2)
        check("at the end", latin: false)
    }

    /// Something that only the machine around the simulator can do, see mock.py.
    @discardableResult private func machine(_ what: String) -> String {
        (try? String(contentsOf: URL(string: "http://127.0.0.1:8099/\(what)")!, encoding: .utf8)) ?? "no answer"
    }

    /// How much there is to see where the keys should be, in percent. Nothing but one colour is an empty keyboard.
    private var seen: Int {
        guard let whole = XCUIScreen.main.screenshot().image.cgImage else { return -1 }
        let k = CGFloat(whole.width) / 440
        guard let part = whole.cropping(to: CGRect(x: 0, y: 620 * k, width: 440 * k, height: 250 * k)) else { return -1 }
        let w = 220, h = 125
        var px = [UInt8](repeating: 0, count: w * h)
        guard let c = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return -1 }
        c.draw(part, in: CGRect(x: 0, y: 0, width: w, height: h))
        var count = [Int](repeating: 0, count: 256)
        for p in px { count[Int(p)] += 1 }
        let most = count.indices.max { count[$0] < count[$1] }!
        return px.filter { abs(Int($0) - most) > 6 }.count * 100 / px.count
    }

    /// The app is left in the middle of something and is back at once, as on a real phone: a glance at another app, a screenshot.
    /// Apps are changed from outside and keys are pressed without XCUITest looking: it waits for things that do not come.
    func testLeave() {
        open()
        reachOurs()
        let full = seen, began = Date()
        note("keys to be seen: \(full) percent, \(machine("ps"))")
        var turn = 0
        func press(_ c: XCUICoordinate, _ n: Int = 1) { _ = TapFast(Array(repeating: NSValue(cgPoint: c.screenPoint), count: n), 0.15, 0.06) }
        func back(_ what: String, _ leave: () -> Void) {
            turn += 1
            leave()
            var line = ""
            for (i, wait) in [0.1, 0.6, 2].enumerated() {
                usleep(UInt32(wait * 1_000_000))
                let s = seen
                line += " \(s)"
                if s * 2 < full { shot("v-\(turn)-\(i)") }
            }
            press(key("م")); sleep(2)
            let first = text
            press(key("ن")); sleep(2)
            let now = seen, second = text
            shot("v-\(turn)")
            let ok = now * 2 > full && first == "م" && second == "من"
            note("\(ok ? "ok  " : "FAIL") \(turn) \(what):\(line) \(now), typed «\(first.prefix(9))» «\(second.prefix(9))», \(machine("ps")), at \(Int(Date().timeIntervalSince(began))) s")
            if !ok {
                _ = TapFast([NSValue(cgPoint: CGPoint(x: 220, y: 400))], 0.1, 0.05); sleep(3)
                press(key("م")); sleep(2)
                note("     after a tap in the field: \(seen), «\(text)»"); shot("v-\(turn)-again")
            }
            press(delete, 5); sleep(1)
            if !text.isEmpty { press(delete, 9); sleep(1) }
        }
        // Right after its start an app is left most awkwardly: this is where a keyboard was left behind.
        for i in 1...3 {
            app.terminate(); sleep(1)
            open(); reachOurs()
            back("an app that has to start, at once back \(i)") { machine("away/0/cold") }
        }
        back("back after a moment") { machine("away/0.3/cold") }
        for i in 1...2 { back("another app, at once back \(i)") { machine("away/0.2") } }
        back("home, at once back") { XCUIDevice.shared.press(.home); machine("front") }
    }

    /// Left while it writes what was said, and back three seconds later: is the keyboard that stands there still connected to the field?
    func testLeftWriting() {
        for i in 1...6 {
            app.terminate(); open(); reachOurs(); clearField(); sleep(1)
            for writes in [true, false] {
                if writes { mic.press(forDuration: 0.9); sleep(1); at(269, 803).tap(); sleep(6); more.tap() }
                sleep(1)
                XCUIDevice.shared.press(.home); sleep(3); app.activate(); sleep(4); shot("x-\(i)-\(writes)")
                key("م").tap(); sleep(2)
                let now = text
                note("\(now.hasSuffix("م") ? "ok  " : "FAIL") \(writes ? "left while it writes" : "simply left") \(i): «\(now)»")
                if !now.hasSuffix("م") { break }
                clearField()
            }
        }
    }

    /// Copied pictures can be put out of sight, and come back.
    func testPictures() {
        open()
        reachOurs()
        clearField()
        func copy(_ c: UIColor) {
            UIPasteboard.general.image = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 200)).image { x in c.setFill(); x.fill(CGRect(x: 0, y: 0, width: 300, height: 200)) }
            sleep(5)
        }
        copy(.systemOrange); shot("u-offered")
        pages(0); allowPaste(); sleep(2); shot("u-wallet")
        editing.tap(); sleep(1); shot("u-edit"); editing.tap(); sleep(1)
        hiding.tap(); sleep(1); shot("u-hidden")
        more.tap(); sleep(1)
        copy(.systemTeal); shot("u-not-offered")
        more.tap(); sleep(3); shot("u-still-hidden")
        hiding.tap(); sleep(2); shot("u-shown")
        more.tap(); sleep(1)
        // Whoever comes next is not asked about it.
        UIPasteboard.general.items = []
    }

    /// The page with the ways the microphone writes, and what goes with Tunisian in Latin letters. Then words typed on the edges of the keys.
    func testHands() {
        open()
        reachOurs()
        clearField()
        sleep(1); shot("h-tools")
        /// Holds the microphone, chooses on the page, waits while it listens, and stops it.
        func say(_ x: CGFloat, _ y: CGFloat, _ name: String) {
            mic.press(forDuration: 0.9); sleep(1)
            if name == "latin" { shot("h-ways") }
            at(x, y).tap(); sleep(6)
            if name == "latin" { shot("h-latin-listening") }
            more.tap()
        }
        say(193, 636, "latin")
        expect("Tunisian in Latin letters, bare", "N7eb na7ki m3ak 8odwa 3andi soal", seconds: 20)
        sleep(5); shot("h-latin")
        clearField()
        sleep(1); shot("h-tools-latin")
        mic.tap(); sleep(6); more.tap()
        expect("the choice stays for a tap", "N7eb na7ki m3ak 8odwa 3andi soal", seconds: 20)
        clearField()
        say(344, 692, "standard")
        expect("Standard Arabic, bare", "اريد ان اتحدث معك غدا هل تسمعني", seconds: 20)
        clearField()
        say(41, 692, "quraysh")
        expect("Quraysh, bare", "يا صاح ان لي اليك حديثا فهل لك في ذلك", seconds: 20)
        sleep(1); shot("h-quraysh")
        clearField()
        say(193, 803, "poem")
        expect("a poem keeps its lines", "غدا يا صديقي يطيب الكلام\nويحلو اذا ما التقينا السلام", seconds: 20)
        clearField()
        say(344, 803, "match")
        expect("no answer in his way: what was said is kept", "نحب نحكي معاك", seconds: 20)
        clearField()
        say(269, 803, "tale")
        expect("one model says nothing, another one answers", "كان يا ما كان يا سادة يا كرام", seconds: 14)
        clearField()
        say(117, 692, "orator")
        sleep(5); shot("h-refused")
        middle.tap()
        expect("nobody answers, a tap asks again", "ايها الناس غدا نلتقي", seconds: 14)
        clearField()
        // Left while it writes: what was said waits for a tap.
        mic.press(forDuration: 0.9); sleep(1); at(269, 803).tap(); sleep(6); more.tap(); sleep(1)
        XCUIDevice.shared.press(.home); sleep(3); app.activate(); sleep(4); shot("h-left")
        middle.tap()
        expect("left while it writes, a tap finishes it", "كان يا ما كان يا سادة يا كرام", seconds: 16)
        clearField()
        // Slid to in one go, without lifting the finger.
        mic.press(forDuration: 0.9, thenDragTo: at(350, 747), withVelocity: .slow, thenHoldForDuration: 0.4)
        sleep(6); shot("h-egyptian-listening"); more.tap()
        expect("Egyptian with one slide", "عايز اتكلم معاك بكره", seconds: 20)
        clearField()
        // Thrown away while he speaks: nothing is written.
        mic.tap(); sleep(6); shot("h-wave"); cancel.tap(); sleep(3)
        expect("a recording is thrown away", "", seconds: 2); shot("h-thrown")
        // Let go on the microphone, the page stays; the way back leaves everything as it was.
        mic.press(forDuration: 0.9); sleep(1); shot("h-ways-egyptian")
        at(30, row(3)).tap(); sleep(1); shot("h-ways-closed")
        say(319, 636, "spoken")
        expect("back to Arabic, bare", "ابعثلي voice note توا", seconds: 20)
        clearField()

        scriptButton.tap(); sleep(2); shot("h-sounds")
        latinKey("n").tap(); digitKey(7).tap(); for c in "eb" { latinKey(String(c)).tap() }
        latinKey(" ").tap()
        for c in "mouch" { latinKey(String(c)).tap() }
        latinKey(" ").tap()
        for c in "howa" { latinKey(String(c)).tap() }
        latinKey(" ").tap()
        sleep(2)
        expect("Tunisian in Latin letters is left alone", "N7eb mouch howa ")
        shot("h-tunisian")
        clearField()
        scriptButton.tap(); sleep(2)

        // Two letters of each word touched beyond the edge, on the neighbour.
        func edge(_ word: String, _ off: [Int: CGFloat]) {
            for (i, c) in word.enumerated() { key(String(c)).withOffset(CGVector(dx: off[i] ?? 0, dy: 0)).tap() }
            key(" ").tap()
            expect("touched beside the keys: \(off.keys.sorted())", word + " ", seconds: 4)
            clearField()
        }
        edge("المفتاح", [3: 23, 6: -22])
        edge("السلام", [2: 23, 4: -22])
        edge("العائلة".replacingOccurrences(of: "ئ", with: "ي"), [2: 23])
        edge("المطبخ", [2: 23, 4: -23])
    }

    func testReal() {
        open()
        reachOurs()
        expect("settings line swallowed", "", seconds: 20)
        sleep(4); shot("1-letters")
        guard text.isEmpty else { return }

        // Between two keys there is no dead ground.
        at(20 / 3 + 39.333 + 16.7, row(1) - 26).tap()
        for _ in 0..<10 { if !text.isEmpty { break }; usleep(300_000) }
        note("a touch in the gap types «\(text)»")
        delete.tap()
        expect("one delete", "")

        type("نمشي للبحرر ")
        expect("a plain slip is put right by the space", "نمشي للبحر ")
        usleep(300_000); shot("2-mended"); sleep(1)
        beside.tap()
        expect("the strip takes the correction back", "نمشي للبحرر ")
        delete.tap()
        expect("delete deletes", "نمشي للبحرر")
        for _ in 0..<5 { delete.tap() }
        type("كتيبة ")
        expect("a word that exists is left alone", "نمشي لكتيبة ", seconds: 2)
        clearField()
        type("شوف الكتيبة")
        sleep(4); shot("2-live")
        beside.tap()
        expect("correction beside the live translation", "شوف الكتابة")
        sleep(1); shot("3-fixed")
        clearField()
        // While an answer is on its way the strip says so, and the last translation stays.
        type("نمشي للبحر"); usleep(700_000); shot("2-asking"); sleep(3)
        type(" غدوة"); usleep(300_000); shot("2-growing"); sleep(4)
        middle.tap()
        expect("a tap takes the live translation", "Ich gehe morgen ans Meer")
        sleep(1); shot("4-german")
        middle.tap()
        expect("undo", "نمشي للبحر غدوة")
        enter.tap()
        expect("Enter translates", "Ich gehe morgen ans Meer")
        middle.tap()
        expect("undo again", "نمشي للبحر غدوة")

        clearField()
        type("عطل كبير"); sleep(5); shot("4-failed")
        middle.tap(); sleep(4); shot("4-again")
        middle.tap()
        expect("a tap asks again after a failure", "Ich gehe morgen ans Meer")
        middle.tap()
        expect("undo after a failure", "عطل كبير")

        more.tap(); sleep(1); lang.tap(); sleep(1); shot("5-tongues")
        tongue(1).tap(); sleep(4); shot("5-italian")
        enter.tap()
        expect("second language", "Domani vado al mare")
        enter.tap()
        expect("Enter on a translated line is Enter", "Domani vado al mare\n")

        mic.tap(); sleep(1); shot("6-opening"); sleep(5); shot("6-listening")
        mic.tap()
        expect("dictation", "Domani vado al mare\nابعثلي voice note توا", seconds: 20)
        sleep(1); shot("7-dictated")
    }

    /// Every look with pictures, chosen on the keyboard itself, in both alphabets and with a key held; and the sounds.
    func testSkins() {
        open(["-lawha.theme", "mech", "-lawha.sound", ""])
        reachOurs()
        guard text.isEmpty else { return XCTFail("not our keyboard") }
        sleep(3)
        var asked = false
        func page() {
            more.tap(); sleep(1)
            if !asked { allowPaste(); asked = true }
            tab(3).tap(); sleep(1)
        }
        func back() { more.tap(); sleep(1) }
        // Two rows, the chosen look in the middle: the way leads from the mechanical one through the new ones.
        for (i, n) in ["night", "glass", "tw-mint", "tw-copper", "tw-wood", "tw-pearl", "tw-gold", "tw-red"].enumerated() {
            page()
            if i == 0 { shot("s-page") }
            at(i % 2 == 0 ? 324 : 220, i % 2 == 0 ? 765 : 656).tap(); sleep(1)
            if i % 3 == 1 { shot("s-\(n)-page") }
            back(); shot("s-\(n)")
            hold(key("م"), "s-\(n)-held")
            hold(key(" "), "s-\(n)-space")
            clearField()
            for c in "الس" { key(String(c)).tap() }
            sleep(3); shot("s-\(n)-words")
            clearField()
            scriptButton.tap(); sleep(3); shot("s-\(n)-english")
            scriptButton.tap(); sleep(1)
            if i % 3 == 1 {
                at(85, row(3)).tap(); sleep(2); shot("s-\(n)-emoji"); back()
                pages(0); shot("s-\(n)-wallet"); back()
                lang.tap(); sleep(2); shot("s-\(n)-tongues"); back()
                mic.press(forDuration: 0.9); sleep(1); shot("s-\(n)-ways"); back()
                mic.tap(); sleep(5); shot("s-\(n)-wave"); cancel.tap(); sleep(1)
            }
        }
        page()
        tab(4).tap(); sleep(1); shot("s-moves")
        // One of them, then another each time.
        at(112, 665).tap(); usleep(250_000); shot("s-move-chosen")
        sleep(3)
        at(320, 629).tap(); sleep(1); shot("s-move-any")
        for i in 0..<3 {
            back(); for c in "سلام" { key(String(c)).tap() }
            shot("s-any-\(i)"); clearField(); page()
        }
        tab(5).tap(); sleep(1); shot("s-sounds")
        at(274, 637).tap(); sleep(2); shot("s-sound-typer")
        at(80, 801).tap(); sleep(2); shot("s-loud")
        back()
        type("نكتب والصوت معايا "); expect("typed with sound", "نكتب والصوت معايا ")
        delete.press(forDuration: 3)
        // The app takes over what was chosen here.
        app.navigationBars.buttons.firstMatch.tap(); sleep(3); app.swipeUp(); sleep(1); shot("s-app")
    }

    /// Enter held down is a new line, with and without the translation; the letters under a key wear the look, for the film.
    func testHeld() {
        open(["-lawha.theme", "marble"])
        reachOurs()
        guard text.isEmpty else { return XCTFail("not our keyboard") }
        type("نمشي للبحر غدوة"); sleep(3)
        enter.press(forDuration: 1); type("سلام")
        expect("held Enter translates and goes on below", "Ich gehe morgen ans Meer\nسلام")
        clearField(); clearField(); live.tap(); sleep(1)
        type("سلام"); enter.press(forDuration: 1); type("من")
        expect("held Enter is one new line", "سلام\nمن")
        enter.tap(); expect("and a tap is Enter", "سلام\nمن\n")
        clearField(); clearField()
        func show() {
            key("ا").press(forDuration: 1.3); sleep(1)
            digitKey(3).press(forDuration: 1.3); sleep(1)
            at(301, row(3)).press(forDuration: 1.3); sleep(1)
        }
        show()
        for (i, n) in ["night", "glass", "tw-mint", "tw-copper"].enumerated() {
            more.tap(); sleep(1); if i == 0 { allowPaste() }; tab(3).tap(); sleep(1); shot("h-page\(i)")
            at(i % 2 == 0 ? 324 : 220, i % 2 == 0 ? 765 : 656).tap(); sleep(1)
            more.tap(); sleep(1); shot("h-\(n)"); show()
        }
        clearField(); live.tap()
    }

    /// How the keys are felt: nothing can be felt here, but the log says what was asked of the motor.
    func testFeel() {
        open(["-lawha.theme", "tw-marble"])
        reachOurs()
        guard text.isEmpty else { return XCTFail("not our keyboard") }
        type("سلام ")
        more.tap(); sleep(1); allowPaste(); tab(6).tap(); sleep(1); shot("v-page")
        for t in ["typer", "switch", "rubber", "metal"] {
            app.buttons["touch.\(t)"].firstMatch.tap(); sleep(1); shot("v-\(t)")
            more.tap(); sleep(1); type("نمشي "); delete.tap(); key("ا").press(forDuration: 1); enter.tap(); sleep(1)
            more.tap(); sleep(1); tab(6).tap(); sleep(1)
        }
        app.segmentedControls["force"].buttons.element(boundBy: 2).tap(); sleep(1); shot("v-strong")
        app.buttons["touch.none"].firstMatch.tap(); sleep(1); shot("v-none")
        more.tap(); sleep(1); type("بلا"); at(230, row(3)).press(forDuration: 1.2); sleep(1)
        more.tap(); sleep(1); tab(6).tap(); sleep(1); app.buttons["touch.own"].firstMatch.tap(); sleep(1); more.tap(); sleep(1)
        at(230, row(3)).press(forDuration: 1.2); sleep(1); delete.press(forDuration: 4)
        app.navigationBars.buttons.firstMatch.tap(); sleep(3); app.swipeUp(); sleep(1); shot("v-app")
    }

    /// The key that springs out of its place, the letters hidden under it, and the light that writes what was said: for the film.
    func testPop() {
        let list = look == "dark" ? [("tw-marble", "2"), ("tw-royal", "1"), ("marble", "1")] : [("door", "1"), ("glass", "2"), ("apple", "1"), ("tw-pearl", "1")]
        for (i, (t, shade)) in list.enumerated() {
            if i == 0 { open(["-lawha.theme", t, "-lawha.shade", shade]) } else {
                app.launchArguments = ["-lawha.key", "test-key", "-lawha.theme", t, "-lawha.shade", shade]
                app.launch()
                app.buttons["تركيب المفتاح والتجربة"].firstMatch.tap()
                _ = field.waitForExistence(timeout: 20)
            }
            reachOurs(); sleep(1); clearField()
            let n = "o-\(t)"
            for c in "سلام" { key(String(c)).press(forDuration: 0.16) }
            expect("typed in \(t)", "سلام"); clearField()
            key("ا").press(forDuration: 0.9, thenDragTo: at(250, 700), withVelocity: 90, thenHoldForDuration: 0.5); shot("\(n)-taken")
            digitKey(3).press(forDuration: 1); key("ض").press(forDuration: 0.4); key("ج").press(forDuration: 0.4)
            clearField()
            mic.tap(); sleep(3); mic.tap(); usleep(700_000); shot("\(n)-writes"); sleep(1); shot("\(n)-written"); sleep(6); clearField()
            if i == 0 { scriptButton.tap(); sleep(1); at(111.8, row(0)).press(forDuration: 1.4); sleep(1); scriptButton.tap(); sleep(1) }
        }
    }

    /// On a phone of another size, just set up: goes round the keyboards and looks at each.
    func testElsewhere() {
        open()
        field.tap()
        let s = app.frame.size
        note("screen \(s)")
        for i in 0..<5 {
            sleep(4); dismissTips(); shot("e-\(i)")
            note("round \(i): field «\(text.prefix(30))», Apple's keys: \(app.keyboards.keys.count)")
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 42, dy: s.height - 40)).tap()
        }
    }

    /// The silk that shows the voice, in the colours of each look.
    func testSilk() {
        for t in ["apple", "royal", "gilt", "emerald", "wine", "sea", "sand", "kairouan", "arches", "door", "leaf", "marble", "tw-royal", "tw-black", "tw-green", "tw-marble", "tw-mint", "tw-copper", "tw-gold", "mech"] {
            app.launchArguments = ["-lawha.key", "test-key", "-lawha.theme", t]
            app.launch()
            app.buttons["تركيب المفتاح والتجربة"].firstMatch.tap()
            _ = field.waitForExistence(timeout: 20)
            reachOurs(); sleep(2)
            mic.tap(); sleep(5); shot("y-\(t)"); usleep(400_000); shot("y-\(t)-2")
            cancel.tap(); sleep(1)
        }
    }

    /// Every look in its other version, on the keyboard inside the app.
    func testShade() {
        for (i, theme) in ["glass", "night", "mech", "kairouan", "arches", "door", "leaf", "marble", "tw-black", "tw-green", "tw-royal", "tw-marble", "tw-red", "tw-gold", "tw-pearl", "tw-wood", "tw-copper", "tw-mint",
                           "royal", "gilt", "coal", "emerald", "wine", "sea", "sand", "apple"].enumerated() {
            let light = ["tw-marble", "tw-gold", "tw-mint", "leaf", "marble", "gilt", "sand"].contains(theme)
            app.launchArguments = ["-lawha.key", "test-key", "-lawha.theme", theme, "-lawha.shade", light || theme == "apple" ? "2" : "1", "-lawha.sound", ""]
            app.launch(); app.swipeUp(); sleep(1)
            app.buttons.matching(NSPredicate(format: "label CONTAINS 'الشكل والحركة'")).firstMatch.tap()
            _ = app.otherElements["preview"].waitForExistence(timeout: 20)
            sleep(1); shot("d-\(theme)")
            guard i % 6 == 0 else { continue }
            for l in ["س", "ل"] { key(l).tap() }
            shot("d-\(theme)-typed")
        }
    }

    /// Light and dark on the keyboard itself, and another look each time it opens.
    func testEach() {
        open(["-lawha.theme", "tw-royal", "-lawha.sound", ""])
        reachOurs()
        clearField(); sleep(2); shot("e-start")
        more.tap(); sleep(1); allowPaste()
        tab(3).tap(); sleep(1); shot("e-page")
        for (x, n) in [(73, "dark"), (220, "light"), (366, "phone")] { at(CGFloat(x), 629).tap(); sleep(2); shot("e-\(n)") }
        for _ in 0..<4 { at(330, 740).press(forDuration: 0.02, thenDragTo: at(60, 740)); usleep(400_000) }
        sleep(1); shot("e-first-cards")
        at(385, 690).tap(); sleep(1); shot("e-any")
        at(385, 690).tap(); sleep(1); shot("e-any-again")
        more.tap(); sleep(1); shot("e-0")
        // From here on the app has the same wish: it hands its settings over each time.
        open(["-lawha.theme", "any", "-lawha.sound", "", "-lawha.motion", ""]); reachOurs()
        for i in 1...6 {
            app.navigationBars.buttons.firstMatch.tap(); sleep(2)
            app.buttons["تركيب المفتاح والتجربة"].firstMatch.tap(); sleep(3)
            if !app.keyboards.firstMatch.exists { field.tap(); sleep(3) }
            type("سلام"); shot("e-\(i)"); clearField()
        }
    }

    /// The moves at moments that stand still, on the keyboard inside the app.
    func testMoves() {
        for (theme, moves) in [("tw-royal", ["colours", "galaxy", "thread", "star", "fly"]), ("night", ["keys", "light", "fire", "sparks", "neon"]), ("tw-black", ["aurora", "bolt", "arm", "ink", "wave"]),
                               ("glass", ["prism", "bubbles", "jelly"]), ("tw-green", ["jasmine", "foil", "smoke"]), ("apple", ["colours", "fly", "arm", "silk", "butterfly", "water", "flame", "frost", "ink", "smoke", "foil", "star", "thread", "sparks", "jelly"])] {
            app.launchArguments = ["-lawha.key", "test-key", "-lawha.theme", theme, "-lawha.sound", "", "-lawha.still", "45"]
            app.launch(); app.swipeUp(); sleep(1)
            app.buttons.matching(NSPredicate(format: "label CONTAINS 'الشكل والحركة'")).firstMatch.tap()
            _ = app.otherElements["preview"].waitForExistence(timeout: 20)
            sleep(2)
            for m in moves {
                let chip = app.buttons["move.\(m)"]
                for _ in 0..<3 where !chip.exists || !chip.isHittable { at(220, 500).press(forDuration: 0.03, thenDragTo: at(220, 330)); usleep(600_000) }
                chip.tap(); usleep(2_200_000)
                for t in [45, 110, 330, 640, 1050] { shot("m-\(theme)-\(m)-\(t)"); app.buttons["moment"].tap(); usleep(150_000) }
            }
        }
    }

    /// Another move each time the keyboard comes up.
    func testAnother() {
        open(["-lawha.theme", "glass", "-lawha.motion", "any"])
        reachOurs()
        guard text.isEmpty else { return XCTFail("not our keyboard") }
        for i in 0..<5 {
            sleep(3)
            for c in "سلا" { key(String(c)).tap() }
            shot("n-\(i)")
            clearField()
            app.navigationBars.buttons.firstMatch.tap(); sleep(2)
            app.buttons["تركيب المفتاح والتجربة"].firstMatch.tap()
            _ = field.waitForExistence(timeout: 20)
            sleep(2)
        }
        more.tap(); sleep(2); allowPaste()
        tab(4).tap(); sleep(1); shot("n-moves")
    }

    /// Writing with a move on, fast, on the real keyboard: nothing may be lost, and nothing may pile up.
    func testLively() {
        for (theme, m) in [("tw-royal", "colours"), ("night", "keys"), ("glass", "aurora"), ("tw-black", "fly")] {
            app.launchArguments = ["-lawha.key", "test-key", "-lawha.theme", theme, "-lawha.motion", m]
            app.launch()
            app.buttons["تركيب المفتاح والتجربة"].firstMatch.tap()
            _ = field.waitForExistence(timeout: 20)
            reachOurs()
            guard text.isEmpty else { return XCTFail("not our keyboard") }
            sleep(3)
            for c in "السلام" { key(String(c)).tap() }
            shot("l-\(m)-1"); usleep(300_000); shot("l-\(m)-2")
            type(" عليكم ورحمة الله وبركاته "); shot("l-\(m)-3")
            expect("lively \(m)", "السلام عليكم ورحمة الله وبركاته ")
            sleep(4); shot("l-\(m)-rest")
            clearField()
        }
    }

    /// A keyboard that starts with a look on, as it does every day: how soon it is there, and how much memory it takes.
    func testDressed() {
        app.launchArguments = ["-lawha.key", "test-key", "-lawha.theme", "tw-royal", "-lawha.sound", "typer"]
        app.launch()
        app.buttons["تركيب المفتاح والتجربة"].firstMatch.tap()
        _ = field.waitForExistence(timeout: 20)
        reachOurs()
        guard text.isEmpty else { return XCTFail("not our keyboard") }
        sleep(3); shot("w-start")
        type("نحب نكتب بالآلة الكاتبة هذي ".replacingOccurrences(of: "آ", with: "ا")); sleep(1); shot("w-typed")
        expect("typed on the typewriter", "نحب نكتب بالالة الكاتبة هذي ")
        sleep(5)
    }

    /// The lists on the pages are covered with buttons: they must move when they are dragged by one.
    func testDrag() {
        open(["-lawha.theme", "door", "-lawha.sound", "office"])
        reachOurs()
        guard text.isEmpty else { return XCTFail("not our keyboard") }
        sleep(3)
        more.tap(); sleep(2); allowPaste()
        tab(3).tap(); sleep(1); shot("d-start")
        func drag(_ a: XCUICoordinate, _ b: XCUICoordinate) { a.press(forDuration: 0.03, thenDragTo: b, withVelocity: 900, thenHoldForDuration: 0.05); sleep(1) }
        drag(at(100, 690), at(400, 690)); shot("d-looks-left")
        for _ in 0..<4 { drag(at(380, 690), at(60, 690)) }
        shot("d-looks-right")
        at(385, 656).tap(); sleep(2); shot("d-looks-first")
        more.tap(); sleep(1)
        type("سلام")
        pages(2); sleep(1); shot("d-fonts")
        drag(at(220, 800), at(220, 640)); shot("d-fonts-moved")
    }

    func testPlanes() {
        open()
        reachOurs()
        guard text.isEmpty else { return XCTFail("not our keyboard") }
        sleep(4); shot("a-letters")
        at(30, row(3)).tap(); sleep(1); shot("b-digits")
        at(30, row(2)).tap(); sleep(1); shot("c-symbols")
        at(30, row(3)).tap(); sleep(1)
        at(85, row(3)).tap(); sleep(2); shot("d-emoji")
        at(80, 700).tap(); sleep(1)
        at(30, row(3)).tap(); sleep(1); shot("e-back")
        for (n, k) in [("seen", key("س")), ("dad", key("ض")), ("ta", key("ة"))] { hold(k, "f-\(n)") }
        for (n, k) in [("alef", key("ا")), ("jim", key("ج")), ("hamza", key("ء")), ("marks", at(300, row(3)))] { hold(k, "g-\(n)") }
        hold(key(" "), "h-cursor")
        note("typed by holding: «\(text)»")
        delete.press(forDuration: 5)
        note("after a long delete: «\(text)»")
    }

    // MARK: English, swiping, pasting and the wallet

    private let latin = ["qwertyuiop", "asdfghjkl", "zxcvbnm"].map { $0.map(String.init) }
    private func latinKey(_ s: String) -> XCUICoordinate {
        if s == " " { return at(220, row(3)) }
        let first: [CGFloat] = [20 / 3, 28.3, 71.3]
        for (r, list) in latin.enumerated() { if let c = list.firstIndex(of: s) { return at(first[r] + CGFloat(c) * 43.333 + 18.7, row(r)) } }
        fatalError("no key \(s)")
    }
    /// A finger that crosses the keys in one straight line, which is all a test can draw.
    private func swipe(_ a: XCUICoordinate, _ b: XCUICoordinate) { a.press(forDuration: 0.02, thenDragTo: b, withVelocity: 500, thenHoldForDuration: 0.05) }

    /// iOS asks before a keyboard reads what another app copied.
    private func allowPaste(_ yes: Bool = true) {
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        // On a slow machine the question takes its time.
        for host in [home, app, home, home, home] {
            let all = host.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Paste' OR label CONTAINS 'اللصق' OR label CONTAINS 'باللصق'")).allElementsBoundByIndex
            guard all.count > 1 else { usleep(800_000); continue }
            let no = all.first { $0.label.contains("Don") || $0.label.contains("عدم") || $0.label.contains("لا ") }
            let b = yes ? all.first { $0.label != no?.label } : no
            shot("n-question")
            note("iOS asks: \(all.map(\.label)), answer «\(b?.label ?? "?")»")
            b?.tap(); sleep(2)
            return
        }
    }

    /// Taps the offer on the strip and answers iOS.
    private func pasteFromStrip(_ yes: Bool = true) { sleep(3); middle.tap(); sleep(2); allowPaste(yes); sleep(1) }

    private func clearField() {
        for _ in 0..<6 where !text.isEmpty { delete.press(forDuration: 4) }
    }

    func testMore() {
        open()
        reachOurs()
        guard text.isEmpty else { return XCTFail("not our keyboard") }
        sleep(3)

        // Swiping in Arabic: ف to ي, then م to ن.
        swipe(key("ف"), key("ي"))
        expect("swipe", "في")
        sleep(1); shot("j-swipe")
        swipe(key("م"), key("ن"))
        expect("second swipe brings its own space", "في من")
        delete.tap()
        expect("one delete takes the swiped word back", "في")
        clearField()

        // The digits on top, in the letters page of both alphabets.
        for i in [1, 5, 0] { digitKey(i).tap() }
        let east = text.contains("١")
        expect("digits above the Arabic letters", east ? "١٥٠" : "150")
        hold(digitKey(5), "j-digit")
        clearField()

        // English
        scriptButton.tap(); sleep(2); shot("k-english")
        for c in "hello" { latinKey(String(c)).tap() }
        expect("a sentence starts with a capital", "Hello")
        latinKey(" ").tap()
        swipe(latinKey("t"), latinKey("e"))
        expect("English swipe", "Hello tree")
        shot("k-swipe")
        digitKey(7).tap()
        expect("a digit after a swiped word brings its space", "Hello tree 7")
        delete.tap(); delete.tap()
        at(31, row(2)).tap(); sleep(1); shot("k-shift")
        at(31, row(2)).doubleTap(); sleep(1); shot("k-caps")
        at(31, row(2)).tap(); sleep(1)
        at(30, row(3)).tap(); sleep(1); shot("k-digits")
        at(30, row(2)).tap(); sleep(1); shot("k-symbols")
        at(30, row(3)).tap(); sleep(1)
        hold(latinKey("e"), "k-hold")
        clearField()
        scriptButton.tap(); sleep(2)

        // Copied in another app
        UIPasteboard.general.string = "السحب يكون أنعم"
        sleep(3); shot("n-paste")
        pasteFromStrip(false)
        expect("refused, nothing is typed", "", seconds: 2)
        sleep(3)
        pasteFromStrip()
        expect("a second tap pastes after a refusal", "السحب يكون أنعم")
        clearField()
        let r = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 400))
        UIPasteboard.general.image = r.image { c in
            UIColor.systemTeal.setFill(); c.fill(CGRect(x: 0, y: 0, width: 600, height: 400))
            UIColor.systemOrange.setFill(); c.cgContext.fillEllipse(in: CGRect(x: 180, y: 80, width: 240, height: 240))
        }
        sleep(3); shot("n-picture")
        pasteFromStrip(); shot("n-picture-tapped")
        UIPasteboard.general.string = "https://dh4hr1.com"
        sleep(3)
        // Opening the wallet takes in what was just copied.
        pages(0); sleep(1); allowPaste(); sleep(1); shot("o-wallet")
        at(365, 686).tap()
        expect("a card types its text", "https://dh4hr1.com")
        // The second card is the picture: held, then carried up into the field.
        at(220, 686).press(forDuration: 1.2, thenDragTo: at(220, 330), withVelocity: .slow, thenHoldForDuration: 1.5)
        sleep(3); shot("o-dragged")
        note("after dragging the picture: \(text.contains("\u{FFFC}") ? "ok   it landed" : "it did not land") «\(text)»")
        editing.tap(); sleep(1); shot("o-edit")
        editing.tap(); sleep(1)
        more.tap(); sleep(1); shot("o-back")
        clearField()

        // A line longer than what the app shows the keyboard at once.
        let long = (1...40).map { "جملة رقم \($0) في رسالة طويلة" }.joined(separator: " ")
        UIPasteboard.general.string = long
        pasteFromStrip()
        expect("a long text is pasted", long)
        enter.tap()
        // The language is whichever the last test left.
        let answers = ["Domani vado al mare", "Ich gehe morgen ans Meer", "I am going to the sea tomorrow"]
        for _ in 0..<120 { if answers.contains(text) { break }; usleep(500_000) }
        note("\(answers.contains(text) ? "ok  " : "FAIL") a long line is translated whole: «\(text.prefix(60))»")
        XCTAssertTrue(answers.contains(text), "a long line is translated whole")
        shot("q-translated")
        sleep(1); middle.tap()
        expect("and comes back whole", long, seconds: 60)
        delete.press(forDuration: 3); shot("q-long")
        app.terminate(); app.launch()
        app.buttons["تركيب المفتاح والتجربة"].firstMatch.tap()
        _ = field.waitForExistence(timeout: 20)
        reachOurs(); sleep(2)

        // A sentence in another hand
        for c in ["س", "ل", "ا", "م"] { key(c).tap() }
        sleep(3); pages(0); sleep(1); allowPaste()
        tab(2).tap(); sleep(2); shot("r-fonts")
        hiding.tap(); sleep(1); hiding.tap(); sleep(2); shot("r-fonts-gold")
        at(330, 679).tap(); sleep(3); shot("r-picked")
        expect("the line makes room for its picture", "")
        field.press(forDuration: 1.2); sleep(1); shot("r-menu")
        for n in ["Paste", "لصق"] where app.menuItems[n].exists { app.menuItems[n].tap(); break }
        sleep(3); shot("r-pasted")
        note("the picture in the field: \(text.contains("\u{FFFC}") ? "ok   it landed" : "it did not land") «\(text)»")
        middle.tap(); sleep(2); shot("r-undo")
        app.terminate(); app.launch()
        app.buttons["تركيب المفتاح والتجربة"].firstMatch.tap()
        _ = field.waitForExistence(timeout: 20)
        reachOurs(); sleep(2)
        // A real sentence, and the fonts further down
        UIPasteboard.general.string = "نحبّك برشة، ونشوفك غدوة إن شاء الله"
        pasteFromStrip()
        sleep(3); pages(0); sleep(1); allowPaste()
        tab(2).tap(); sleep(2); shot("r-sentence")
        at(330, 760).press(forDuration: 0.05, thenDragTo: at(330, 590), withVelocity: .slow, thenHoldForDuration: 0.3); sleep(1); shot("r-sentence-more")
        at(110, 690).tap(); sleep(3)
        field.press(forDuration: 1.2); sleep(1)
        for n in ["Paste", "لصق"] where app.menuItems[n].exists { app.menuItems[n].tap(); break }
        sleep(3); shot("r-sentence-pasted")
        clearField()

        // Every emoji page, end to end: this is where a keyboard could run out of memory.
        at(85, row(3)).tap(); sleep(1)
        for i in 1...8 {
            at(66 + CGFloat(i) * 37, row(3)).tap(); usleep(400_000)
            for _ in 0..<6 { at(400, 740).press(forDuration: 0.01, thenDragTo: at(20, 740), withVelocity: 3000, thenHoldForDuration: 0) }
        }
        sleep(1); shot("p-emoji-end")
        at(30, row(3)).tap(); sleep(1); shot("p-back")
        key("س").tap()
        expect("alive after all the emoji", "س")
    }

    // MARK: The switch of the alphabets beside the words

    func testLanguage() {
        open()
        reachOurs()
        guard text.isEmpty else { return XCTFail("not our keyboard") }
        sleep(3); shot("l-tools")
        // With the translation on.
        type("سلام "); sleep(3); shot("l-live")
        scriptButton.tap(); sleep(1); shot("l-live-latin")
        for c in "hi" { latinKey(String(c)).tap() }
        expect("one tap to Latin letters beside a translation", "سلام hi")
        scriptButton.tap(); sleep(1); type("من")
        expect("and one back", "سلام hiمن")
        clearField()
        // And off, as someone types.
        live.tap(); sleep(1)
        type("وين الاي"); usleep(700_000); shot("l-words")
        scriptButton.tap(); usleep(700_000); shot("l-words-latin")
        for c in "ok" { latinKey(String(c)).tap() }
        usleep(700_000); shot("l-latin-words")
        expect("one tap to Latin letters beside the words", "وين الايok")
        // Quickly to and fro: an even number of taps changes nothing.
        for _ in 0..<6 { scriptButton.tap() }
        latinKey("a").tap()
        expect("six quick taps", "وين الايoka")
        scriptButton.tap(); sleep(1); clearField()
        type("نم"); usleep(700_000)
        at(210, 585).tap(); sleep(1); shot("l-second")
        let word = text
        note("\(word.hasPrefix("نم") && word.count > 2 ? "ok  " : "FAIL") the second word is taken: «\(word)»")
        XCTAssertTrue(word.hasPrefix("نم") && word.count > 2, "the second word is taken")
        clearField()
        swipe(key("ف"), key("ي")); sleep(1); shot("l-swipe")
        live.tap()
    }

    // MARK: Finishing words, sums, shortcuts, messages, manners, speech and colours

    func testNew() {
        let mine = #"[{"id":"8A2C5B0E-5B1D-4C0B-9A55-0D2C1F6E7A10","short":"عن","long":"شارع الورد ٥"}]"#
        app.launchArguments = ["-lawha.key", "test-key", "-lawha.theme", "royal", "-lawha.shortcuts", "<" + mine.utf8.map { String(format: "%02x", $0) }.joined() + ">"]
        app.launch()
        app.buttons["تركيب المفتاح والتجربة"].firstMatch.tap()
        _ = field.waitForExistence(timeout: 20)
        sleep(4)
        reachOurs()
        guard text.isEmpty else { return XCTFail("not our keyboard") }
        sleep(4); shot("t-royal")
        hold(key("س"), "t-royal-hold")
        clearField()

        digitKey(2).tap(); digitKey(5).tap()
        at(30, row(3)).tap(); sleep(1)
        at(20 / 3 + 8 * 43.267 + 18.6, row(0)).tap()
        digitKey(8).tap()
        at(20 / 3 + 9 * 43.267 + 18.6, row(0)).tap(); usleep(500_000); shot("t-sum")
        middle.tap(); sleep(1)
        note("a sum: «\(text)»")
        XCTAssertTrue(["25+8=33", "٢٥+٨=٣٣"].contains(text), "a sum: \(text)")
        at(30, row(3)).tap(); sleep(1)
        clearField()

        type("عن"); usleep(400_000); shot("t-shortcut")
        key(" ").tap()
        expect("a shortcut is written out", "شارع الورد ٥ ")
        clearField()

        UIPasteboard.general.string = "Kannst du morgen ab 6 für Marco arbeiten? Er ist krank."
        sleep(3); shot("t-copied")
        side.tap(); sleep(2); allowPaste(); sleep(4); shot("t-letter")
        expect("translating a copy types nothing", "", seconds: 1)
        at(30, row(3)).tap(); sleep(1)

        type("سلام"); sleep(3)
        more.tap(); sleep(1); shot("t-tools"); tab(0).tap(); sleep(2); allowPaste(); shot("t-wallet")
        tab(1).tap(); sleep(1); shot("t-style")
        at(329, 645).tap()
        expect("another manner", "تحية طيبة وبعد")
        sleep(1); shot("t-restyled")
        middle.tap()
        expect("and back", "سلام")
        clearField()

        voice.tap(); sleep(5); shot("t-interpreting"); more.tap()
        expect("speech comes out in the other language, bare", "Ich komme in einer Stunde okay", seconds: 20)
        sleep(1); shot("t-interpreted")
        second.tap(); sleep(3)
        side.tap()
        expect("undo gives what was said", "نجي بعد ساعة")
        clearField()

        lang.tap(); sleep(1); shot("t-tongues")
        at(30, row(3)).tap(); sleep(1)
        // Held, the language offers the last ones: a slide and a lift choose, without a second tap.
        lang.press(forDuration: 0.8, thenDragTo: at(263, 585), withVelocity: .slow, thenHoldForDuration: 0.3)
        sleep(1); shot("t-quick-slid")
        type("سلام"); sleep(1); enter.tap()
        expect("a slide on the language chooses Italian", "Domani vado al mare")
        clearField()
        lang.press(forDuration: 0.8); sleep(1); shot("t-quick")
        at(349, 585).tap(); sleep(1)
        type("سلام"); sleep(1); enter.tap()
        expect("held and let go, they stay for a tap", "Ich gehe morgen ans Meer")
        clearField()
        // A swipe along the strip brings the tools and takes them away.
        type("سلام"); sleep(3)
        at(330, 585).press(forDuration: 0.02, thenDragTo: at(170, 585), withVelocity: .fast, thenHoldForDuration: 0)
        sleep(1); shot("t-swiped")
        clearField()
        live.tap(); sleep(1); shot("t-off")
        type("نم"); usleep(600_000); shot("t-off-words")
        middle.tap(); sleep(1)
        let word = text
        note("\(word.hasPrefix("نم") && word.hasSuffix(" ") && word.count > 3 ? "ok  " : "FAIL") a word is finished: «\(word)»")
        XCTAssertTrue(word.hasPrefix("نم") && word.hasSuffix(" ") && word.count > 3, "a word is finished")
        clearField()
        type("سلام"); sleep(3); shot("t-off-typed"); enter.tap()
        expect("with the translation off Enter is Enter", "سلام\n")
        clearField()
        live.tap(); sleep(1)

        // Quick typing: the next key goes down while the last finger still slides away from its own.
        for _ in 0..<3 { type("من"); key(" ").tap() }
        expect("every space counts", "من من من ")
        clearField()
        at(30, row(3)).tap(); sleep(1); shot("t-royal-digits"); at(30, row(3)).tap()
        at(85, row(3)).tap(); sleep(2); shot("t-royal-emoji")
    }

    private func hold(_ c: XCUICoordinate, _ n: String) {
        let done = expectation(description: n)
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.3) { self.shot(n); done.fulfill() }
        c.press(forDuration: 2)
        wait(for: [done], timeout: 15)
    }
}
