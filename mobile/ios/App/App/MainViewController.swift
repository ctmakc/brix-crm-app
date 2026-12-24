import UIKit
import WebKit
import Capacitor

/// Brix CRM shell: the web app (brix.apps.mmix.biz/app) in a WKWebView with a native UITabBar
/// (Feed, CRM, Tasks, Chats, More) as in the Bitrix24 mobile app. The web app hides its own phone tab bar
/// when the BrixTabs plugin is present and keeps this bar in step (web/src/native.js).
class MainViewController: CAPBridgeViewController, UITabBarDelegate {

    static let tabs = ["feed", "crm", "tasks", "chats", "more"]
    static let symbols = ["newspaper", "target", "checkmark.square", "bubble.left.and.bubble.right", "ellipsis"]
    static let fallbackTitles = ["Лента", "CRM", "Задачи", "Чаты", "Ещё"]

    let tabBar = UITabBar()
    private var items: [UITabBarItem] = []
    private var bottomToTabs: NSLayoutConstraint!
    private var bottomToSafe: NSLayoutConstraint!
    private var tabsVisible = false
    private var hasTasks = true
    weak var tabsPlugin: BrixTabsPlugin?
    private let container = UIView()

    /// Called by Capacitor at the end of its loadView, right after `view = webView`: the web view goes into a container
    /// with the tab bar under it.
    override func capacitorDidLoad() {
        let plugin = BrixTabsPlugin()
        tabsPlugin = plugin
        bridge?.registerPluginInstance(plugin)
        // the page already sits below the status bar and above the tab bar
        webView?.scrollView.contentInsetAdjustmentBehavior = .never
        guard let web = view else { return }
        container.backgroundColor = UIColor(red: 0xF7 / 255, green: 0xF7 / 255, blue: 0xF5 / 255, alpha: 1)
        web.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(web)

        for (i, name) in Self.tabs.enumerated() {
            let item = UITabBarItem(title: Self.fallbackTitles[i], image: UIImage(systemName: Self.symbols[i]), tag: i)
            item.accessibilityIdentifier = "tab-\(name)"
            items.append(item)
        }
        tabBar.items = items
        tabBar.delegate = self
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        tabBar.isHidden = true
        applyAppearance(dark: false)
        container.addSubview(tabBar)

        bottomToTabs = web.bottomAnchor.constraint(equalTo: tabBar.topAnchor)
        bottomToSafe = web.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: container.safeAreaLayoutGuide.topAnchor),
            web.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            bottomToSafe,
            tabBar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            tabBar.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        view = container
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .default }

    /// Store screenshots on the simulator (.github/workflows/ios-build.yml): `SIMCTL_CHILD_BRIX_SHOT_JS=… xcrun simctl launch`
    /// runs one step of the walk (open the demo, a tab) a few seconds after start. Nothing sets it on a phone.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if let js = ProcessInfo.processInfo.environment["BRIX_SHOT_JS"], !js.isEmpty {
            let delay = Double(ProcessInfo.processInfo.environment["BRIX_SHOT_DELAY"] ?? "") ?? 8
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.webView?.evaluateJavaScript(js, completionHandler: nil)
            }
        }
    }

    private func applyAppearance(dark: Bool) {
        let sheet = dark ? UIColor(red: 0x19 / 255, green: 0x19 / 255, blue: 0x19 / 255, alpha: 1) : UIColor(red: 0xFE / 255, green: 0xFE / 255, blue: 0xFD / 255, alpha: 1)
        let line = dark ? UIColor(red: 0x2F / 255, green: 0x2F / 255, blue: 0x2F / 255, alpha: 1) : UIColor(red: 0xE9 / 255, green: 0xE9 / 255, blue: 0xE7 / 255, alpha: 1)
        let muted = dark ? UIColor(red: 0xA6 / 255, green: 0xA6 / 255, blue: 0xA3 / 255, alpha: 1) : UIColor(red: 0x6E / 255, green: 0x6D / 255, blue: 0x69 / 255, alpha: 1)
        let blue = dark ? UIColor(red: 0x5A / 255, green: 0xA5 / 255, blue: 0xF0 / 255, alpha: 1) : UIColor(red: 0x18 / 255, green: 0x6A / 255, blue: 0xC4 / 255, alpha: 1)
        let rail = dark ? UIColor(red: 0x20 / 255, green: 0x20 / 255, blue: 0x20 / 255, alpha: 1) : UIColor(red: 0xF7 / 255, green: 0xF7 / 255, blue: 0xF5 / 255, alpha: 1)
        let a = UITabBarAppearance()
        a.configureWithOpaqueBackground()
        a.backgroundColor = sheet
        a.shadowColor = line
        for layout in [a.stackedLayoutAppearance, a.inlineLayoutAppearance, a.compactInlineLayoutAppearance] {
            layout.normal.iconColor = muted
            layout.normal.titleTextAttributes = [.foregroundColor: muted]
            layout.selected.iconColor = blue
            layout.selected.titleTextAttributes = [.foregroundColor: blue]
            layout.normal.badgeBackgroundColor = UIColor(red: 0xC2 / 255, green: 0x36 / 255, blue: 0x2F / 255, alpha: 1)
        }
        tabBar.standardAppearance = a
        tabBar.scrollEdgeAppearance = a
        container.backgroundColor = rail
        overrideUserInterfaceStyle = dark ? .dark : .light
        setNeedsStatusBarAppearanceUpdate()
    }

    /// State from the web app: visible, active, badges, has, labels, dark.
    func apply(_ s: [String: Any]) {
        applyAppearance(dark: (s["dark"] as? Bool) ?? false)
        if let labels = s["labels"] as? [String: Any] {
            for (i, name) in Self.tabs.enumerated() {
                if let l = labels[name] as? String, !l.isEmpty, items[i].title != l { items[i].title = l }
            }
        }
        let has = s["has"] as? [String: Any]
        let tasks = (has?["tasks"] as? Bool) ?? true
        if tasks != hasTasks {
            hasTasks = tasks
            tabBar.setItems(tasks ? items : items.enumerated().filter { $0.offset != 2 }.map { $0.element }, animated: false)
        }
        let active = s["active"] as? String ?? ""
        if let i = Self.tabs.firstIndex(of: active), i < 4 { tabBar.selectedItem = items[i] } else { tabBar.selectedItem = nil }
        let badges = s["badges"] as? [String: Any] ?? [:]
        for (i, name) in Self.tabs.prefix(4).enumerated() {
            let n = (badges[name] as? NSNumber)?.intValue ?? 0
            items[i].badgeValue = n > 0 ? (n > 99 ? "99+" : String(n)) : nil
        }
        setTabs(visible: (s["visible"] as? Bool) ?? true)
    }

    private func setTabs(visible: Bool) {
        guard visible != tabsVisible else { return }
        tabsVisible = visible
        tabBar.isHidden = !visible
        bottomToSafe.isActive = !visible
        bottomToTabs.isActive = visible
        view.layoutIfNeeded()
    }

    func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
        let name = Self.tabs[item.tag]
        UISelectionFeedbackGenerator().selectionChanged()
        tabsPlugin?.emit(tab: name)
    }
}
