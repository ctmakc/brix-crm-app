import XCTest

// Real touches in the installed app on the iOS simulator: steps 1-4 of the recording for App Review.
// A browser on Linux cannot show whether iOS itself opens the message menu under a held finger.
final class TouchUITests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "biz.mmix.brix")
    var n = 0

    func shot(_ name: String) {
        n += 1
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = String(format: "%02d-%@", n, name); a.lifetime = .keepAlways; add(a)
    }
    func all(_ format: String, _ text: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: format, text))
    }
    /// The last element on the screen that answers a touch.
    func hit(_ format: String, _ text: String, wait: TimeInterval = 20) -> XCUIElement? {
        let end = Date().addingTimeInterval(wait)
        repeat {
            let q = all(format, text)
            for i in stride(from: q.count - 1, through: 0, by: -1) {
                let e = q.element(boundBy: i)
                if e.exists, e.isHittable, e.elementType != .webView, e.elementType != .application { return e }
            }
            Thread.sleep(forTimeInterval: 0.7)
        } while Date() < end
        return nil
    }
    func need(_ format: String, _ text: String, _ step: String, wait: TimeInterval = 20) throws -> XCUIElement {
        if let e = hit(format, text, wait: wait) { print("TOUCH ok: \(step)"); return e }
        shot("FAIL-" + step)
        print("TOUCH FAIL: \(step)\n" + String(app.debugDescription.prefix(9000)))
        throw NSError(domain: "touch", code: 1, userInfo: [NSLocalizedDescriptionKey: "not on the screen: \(step)"])
    }
    func hold(_ e: XCUIElement) {
        e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 1.0)
        Thread.sleep(forTimeInterval: 1.5) // the menu has to stay after the finger goes up
    }
    /// A menu line: scrolls the menu with a finger when the line is below its edge.
    func line(_ format: String, _ text: String, _ step: String) throws -> XCUIElement {
        for _ in 0..<3 {
            if let e = hit(format, text, wait: 2) { print("TOUCH ok: \(step)"); return e }
            let c = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
            c.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        }
        return try need(format, text, step, wait: 3)
    }

    func testReportAndBlock() throws {
        continueAfterFailure = false
        app.launch()
        try need("label == %@", "EN", "language", wait: 60).tap()
        shot("login")
        try need("label CONTAINS %@", "Open the demo", "open demo").tap()
        Thread.sleep(forTimeInterval: 6); shot("feed")
        // the tab bar on a phone, the left menu on a wide iPad
        if let chats = hit("label CONTAINS %@", "Chats", wait: 6) { chats.tap() } else { try need("label CONTAINS %@", "Messenger", "chats").tap() }
        try need("label CONTAINS %@", "General chat", "general chat").tap()
        // two devices run at once as the same demo guest: another person's message on the iPad
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        let words = pad ? "кондиционер в спальню" : "планёрка по сделкам"
        let message = try need("label CONTAINS %@", words, "message")
        shot("chat")
        hold(message); shot("menu")
        try line("label == %@", "Report", "menu stays open, Report").tap()
        let reason = try need("label == %@", "Insults or threats", "reason"); shot("reasons")
        reason.tap(); Thread.sleep(forTimeInterval: 1); shot("reported")
        hold(try need("label CONTAINS %@", words, "message again"))
        try line("label BEGINSWITH %@", "Block:", "Block in the menu").tap()
        _ = try need("label CONTAINS %@", "Block this person?", "question"); shot("question")
        if pad { try need("label == %@", "Cancel", "Cancel").tap(); return }
        try need("label == %@", "Block", "red Block").tap()
        let hidden = try need("label CONTAINS %@", "Message hidden", "message hidden"); shot("hidden")
        hold(hidden); shot("menu-hidden")
        try line("label BEGINSWITH %@", "Unblock:", "Unblock").tap()
        _ = try need("label CONTAINS %@", words, "message back"); shot("unblocked")
    }
}
