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

    func note(_ s: String) {
        let line = String(format: "TOUCH %4.0fs %@\n", Date().timeIntervalSince(t0), s); print(line, terminator: "")
        let f = dir.appendingPathComponent("notes.txt")
        if let h = try? FileHandle(forWritingTo: f) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); h.closeFile() }
        else { try? line.write(to: f, atomically: true, encoding: .utf8) }
    }
    func shot(_ name: String) {
        n += 1
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: dir.appendingPathComponent(String(format: "%02d-%@.png", n, name)))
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
    func hold(_ r: CGRect) {
        at(r.midX, r.midY).press(forDuration: 1.0)
        Thread.sleep(forTimeInterval: 1.5) // the menu has to stay after the finger goes up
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
        continueAfterFailure = false
        app.launch(); note("launched")
        tap(try need("language EN", wait: 90) { $0 == "EN" }); shot("login")
        tap(try need("Open the demo") { $0.contains("Open the demo") })
        Thread.sleep(forTimeInterval: 5); shot("feed")
        // the tab bar on a phone, the left menu on a wide iPad
        if let r = find("Chats", wait: 15, { $0 == "Chats" || $0.hasPrefix("Chats") }) { tap(r) } else { tap(try need("Messenger") { $0.hasPrefix("Messenger") }) }
        tap(try need("General chat") { $0.contains("General chat") })
        // two devices run at once as the same demo guest: another person's message on the iPad
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        let words = pad ? "кондиционер в спальню" : "планёрка по сделкам"
        Thread.sleep(forTimeInterval: 2)
        let message = try need("message") { $0.contains(words) }; shot("chat")
        hold(message); shot("menu")
        tap(try line("the menu stays open: Report") { $0 == "Report" })
        let reason = try need("Insults or threats") { $0 == "Insults or threats" }; shot("reasons")
        tap(reason); shot("reported")
        Thread.sleep(forTimeInterval: 2)
        hold(try need("message again") { $0.contains(words) })
        tap(try line("Block in the menu") { $0.hasPrefix("Block:") })
        _ = try need("Block this person?") { $0.contains("Block this person?") }; shot("question")
        if pad { tap(try need("Cancel") { $0 == "Cancel" }); note("DONE"); return }
        tap(try need("red Block") { $0 == "Block" })
        let hidden = try need("message hidden") { $0.contains("Message hidden") }; shot("hidden")
        hold(hidden); shot("menu-hidden")
        tap(try line("Unblock") { $0.hasPrefix("Unblock:") })
        _ = try need("message back") { $0.contains(words) }; shot("unblocked"); note("DONE")
    }
}
