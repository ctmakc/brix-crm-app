import Foundation
import Capacitor

/// Bridge between the native tab bar (MainViewController) and the web app (web/src/native.js).
/// Web -> native: setState({ visible, active, badges, has, labels, dark }). Native -> web: event "tab" { tab }.
@objc(BrixTabsPlugin)
public class BrixTabsPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "BrixTabsPlugin"
    public let jsName = "BrixTabs"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "setState", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "info", returnType: CAPPluginReturnPromise),
    ]

    @objc func setState(_ call: CAPPluginCall) {
        let data = call.options as? [String: Any] ?? [:]
        DispatchQueue.main.async {
            (self.bridge?.viewController as? MainViewController)?.apply(data)
            call.resolve()
        }
    }

    @objc func info(_ call: CAPPluginCall) {
        call.resolve(["platform": "ios", "tabs": true])
    }

    func emit(tab: String) {
        notifyListeners("tab", data: ["tab": tab], retainUntilConsumed: true)
    }
}
