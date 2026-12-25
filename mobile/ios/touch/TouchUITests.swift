import XCTest

// Real touches in the installed app on the iOS simulator: steps 1-4 of the recording for App Review.
// A browser on Linux cannot show whether iOS itself opens the message menu under a held finger.
// One snapshot of the screen per look and touches by coordinates: a query per element took minutes on the web page.
// Pictures and notes go straight to /tmp/touch on the Mac, so a run cut short still leaves them.
final class TouchUITests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "biz.mmix.brix")
    let dir = URL(fileURLWithPath: "/tmp/touch")
    let t0 = Date()
    var n = 0
    var bad = 0

    func note(_ s: String) {
        let line = String(format: "TOUCH %4.0fs %@\n", Date().timeIntervalSince(t0), s); print(line, terminator: "")
        let f = dir.appendingPathComponent("notes.txt")
        if let h = try? FileHandle(forWritingTo: f) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); h.closeFile() }
        else { try? line.write(to: f, atomically: true, encoding: .utf8) }
    }
    var blind = false
    /// A slow simulator may refuse a picture for minutes (24.12.2026): the walk goes on, the notes tell every step; DONE decides, not the picture.
    func shot(_ name: String) {
        n += 1; if blind { return }
        let was = continueAfterFailure; continueAfterFailure = true; let t = Date()
        let png = XCUIScreen.main.screenshot().pngRepresentation; continueAfterFailure = was
        try? png.write(to: dir.appendingPathComponent(String(format: "%02d-%@.png", n, name)))
        if Date().timeIntervalSince(t) > 40 { blind = true; note("no more pictures: the simulator is too slow") }
    }
    typealias Rule = (String) -> Bool
    func leaves(_ s: XCUIElementSnapshot, _ out: inout [(String, CGRect)]) {
        if s.elementType != .webView, s.elementType != .application, s.elementType != .window, !s.label.isEmpty { out.append((s.label, s.frame)) }
        for c in s.children { leaves(c, &out) }
    }
    /// The last element with this text whose middle is on the screen.
    func look(_ rule: Rule) -> CGRect? {
        guard let s = try? app.snapshot() else { note("no snapshot"); return nil }
        var all: [(String, CGRect)] = []; leaves(s, &all)
        let screen = s.frame.insetBy(dx: 0, dy: 18)
        return all.last { rule($0.0) && $0.1.width > 1 && $0.1.height > 1 && screen.contains(CGPoint(x: $0.1.midX, y: $0.1.midY)) }?.1
    }
    func find(_ step: String, wait: TimeInterval = 25, _ rule: Rule) -> CGRect? {
        let end = Date().addingTimeInterval(wait)
        repeat { if let r = look(rule) { note("ok: \(step)"); return r }; Thread.sleep(forTimeInterval: 0.6) } while Date() < end
        return nil
    }
    func need(_ step: String, wait: TimeInterval = 25, _ rule: Rule) throws -> CGRect {
        if let r = find(step, wait: wait, rule) { return r }
        note("FAIL: \(step)"); shot("FAIL")
        if let s = try? app.snapshot() { var all: [(String, CGRect)] = []; leaves(s, &all); for (l, f) in all.suffix(90) { note("  \(l.prefix(70)) \(f)") } }
        throw NSError(domain: "touch", code: 1, userInfo: [NSLocalizedDescriptionKey: "not on the screen: \(step)"])
    }
    func at(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
    }
    func tap(_ r: CGRect) { at(r.midX, r.midY).tap(); Thread.sleep(forTimeInterval: 0.8) }
    func hold(_ r: CGRect, tremble: Bool = false) {
        // a live finger is never still: the second hold moves by a few points
        if tremble { at(r.midX, r.midY).press(forDuration: 0.2, thenDragTo: at(r.midX + 3, r.midY + 5), withVelocity: .slow, thenHoldForDuration: 1.0) }
        else { at(r.midX, r.midY).press(forDuration: 1.0) }
        Thread.sleep(forTimeInterval: 1.5) // the menu has to stay after the finger goes up
        for x in ["Look Up", "Translate", "Select All"] where app.menuItems[x].exists || app.buttons[x].exists { note("BAD: the system's «\(x)» lies over the menu"); bad += 1 }
    }
    /// The app's own bar at the bottom of a phone.
    func tab(_ name: String) throws {
        // by place: the spoken names keep the shell's Russian fallback titles (docs/DEBT.md), the written ones are right
        let b = app.tabBars.buttons.element(boundBy: ["Feed", "CRM", "Tasks", "Chats", "More"].firstIndex(of: name)!)
        guard b.waitForExistence(timeout: 20) else { shot("FAIL"); note("FAIL: tab \(name): " + app.tabBars.buttons.allElementsBoundByIndex.map { $0.label }.joined(separator: "|")); throw NSError(domain: "touch", code: 2) }
        b.tap(); note("ok: tab \(name)"); Thread.sleep(forTimeInterval: 3); shot("tab-" + name)
    }
    /// A menu line: moves the menu with a finger when the line is below its edge.
    func line(_ step: String, _ rule: Rule) throws -> CGRect {
        for _ in 0..<3 {
            if let r = find(step, wait: 3, rule) { return r }
            let f = app.frame
            at(f.midX, f.height * 0.85).press(forDuration: 0.05, thenDragTo: at(f.midX, f.height * 0.5))
        }
        return try need(step, wait: 3, rule)
    }

    func testReportAndBlock() throws {
        app.launch() // a cold simulator sometimes needs a second try
        if app.state != .runningForeground { note("second launch"); Thread.sleep(forTimeInterval: 15); app.launch() }
        continueAfterFailure = false; note("launched")
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        tap(try need("language EN", wait: 90) { $0 == "EN" }); shot("login")
        tap(try need("Open the demo") { $0.contains("Open the demo") })
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 20) { shot("notifications"); allow.tap(); note("ok: notifications allowed") } else { note("no question about notifications") }
        Thread.sleep(forTimeInterval: 2); shot("feed")
        // the tab bar on a phone, the left menu on a wide iPad
        if pad { tap(try need("Messenger") { $0.hasPrefix("Messenger") }) } else { try tab("CRM"); try tab("Tasks"); try tab("Chats") }
        tap(try need("General chat") { $0.contains("General chat") })
        // two devices run at once as the same demo guest: another person's message on the iPad
        let words = pad ? "кондиционер в спальню" : "планёрка по сделкам"
        Thread.sleep(forTimeInterval: 2)
        // a run cut short leaves its block behind for an hour
        if !pad, let left = look({ $0.contains("Message hidden") }) { note("a block left by an earlier run"); hold(left); tap(try line("Unblock first") { $0.hasPrefix("Unblock:") }); Thread.sleep(forTimeInterval: 2) }
        let message = try need("message") { $0.contains(words) }; shot("chat")
        // every hold opens the menu, a still finger and a trembling one by turns; a touch beside the menu closes it
        for i in 1...6 {
            hold(message, tremble: i % 2 == 0)
            _ = try need("hold \(i) of 6\(i % 2 == 0 ? ", trembling" : "")", wait: 6) { $0 == "Reply" }
            if i == 2 { shot("menu-trembling") }
            at(app.frame.midX, 120).tap(); Thread.sleep(forTimeInterval: 1)
            if look({ $0 == "Reply" }) != nil { note("BAD: the menu did not close"); bad += 1 }
        }
        hold(message); shot("menu")
        tap(try line("the menu stays open: Report") { $0 == "Report" })
        let reason = try need("Insults or threats") { $0 == "Insults or threats" }; shot("reasons")
        tap(reason); shot("reported")
        Thread.sleep(forTimeInterval: 2)
        hold(try need("message again") { $0.contains(words) }, tremble: true)
        tap(try line("Block in the menu") { $0.hasPrefix("Block:") })
        _ = try need("Block this person?") { $0.contains("Block this person?") }; shot("question")
        if pad { tap(try need("Cancel") { $0 == "Cancel" }) } else {
            tap(try need("red Block") { $0 == "Block" })
            let hidden = try need("message hidden") { $0.contains("Message hidden") }; shot("hidden")
            hold(hidden); shot("menu-hidden")
            tap(try line("Unblock") { $0.hasPrefix("Unblock:") })
            _ = try need("message back") { $0.contains(words) }; shot("unblocked")
            tap(try need("the cross of the chat") { $0 == "Close" }); shot("closed")
            let me = app.webViews.descendants(matching: .any)["Гость демо"].firstMatch
            guard me.waitForExistence(timeout: 15) else { shot("FAIL"); note("FAIL: the circle with letters"); throw NSError(domain: "touch", code: 3) }
            me.tap(); note("ok: the circle with letters"); Thread.sleep(forTimeInterval: 1); shot("card")
            tap(try need("Sign out") { $0 == "Sign out" })
            _ = try need("the sign-in screen again") { $0.contains("Open the demo") }; shot("signed-out")
        }
        if bad == 0 { note("DONE") }
        XCTAssertEqual(bad, 0)
    }
}
