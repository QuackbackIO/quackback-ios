#if canImport(UIKit)
import UIKit

public enum Quackback {
    private static var config: QuackbackConfig?
    private static var wvManager: QuackbackWebView?
    private static var launcher: LauncherButton?
    private static var panel: PanelController?
    private static let emitter = EventEmitter()
    private static var isShowing = false
    private static var serverThemeColor: UIColor?

    // Every public method may be called from any thread: the work runs on the
    // main thread, in call order.

    public static func configure(_ config: QuackbackConfig, identity: Identity? = nil) {
        onMain {
            self.config = config
            fetchTheme(instanceUrl: config.instanceUrl)
            if let identity { applyIdentity(identity) }
        }
    }

    /// Start an anonymous session explicitly.
    public static func identify() { sendIdentify(JSBridge.identifyAnonymousCommand()) }
    /// Identify the current user with a JWT signed by your backend with the
    /// widget secret. Listen for `.identify` to learn whether it succeeded.
    /// The widget loads in the background right away, so the token is used
    /// while it is fresh.
    public static func identify(ssoToken: String) { sendIdentify(JSBridge.identifyCommand(ssoToken: ssoToken)) }
    public static func logout() { sendIdentify(JSBridge.logoutCommand()) }

    /// Attach session metadata to feedback submitted through the widget.
    /// Updates the keys passed and keeps the others; `nil` removes a key.
    /// Call after `configure`.
    public static func metadata(_ patch: [String: String?]) {
        onMain {
            guard let config else { return }
            ensureWV(config)
            wvManager?.updateMetadata(patch)
        }
    }

    private static func sendIdentify(_ command: String) {
        onMain {
            guard let config else { return }
            ensureWV(config)
            wvManager?.loadIfNeeded()
            wvManager?.identify(command)
        }
    }

    private static func onMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }

    private static func applyIdentity(_ identity: Identity) {
        switch identity {
        case .ssoToken(let token): identify(ssoToken: token)
        }
    }

    public static func open(view: OpenView? = nil, title: String? = nil, board: String? = nil) {
        onMain {
            guard let config else { return }
            ensureWV(config)
            wvManager?.open(JSBridge.openCommand(view: view, title: title, board: board))
            presentPanel()
        }
    }
    public static func close() { onMain { dismissPanel() } }

    public static func showLauncher() {
        onMain {
            guard let config, launcher == nil else { return }
            let color = resolveColor(config: config)
            let btn = LauncherButton(position: config.placement, color: color)
            btn.addAction(UIAction { _ in launcherTapped() }, for: .touchUpInside)
            if let w = keyWindow { btn.install(in: w) }; launcher = btn
        }
    }
    public static func hideLauncher() { onMain { launcher?.removeFromSuperview(); launcher = nil } }

    @discardableResult
    public static func on(_ event: QuackbackEvent, handler: @escaping @Sendable ([String: Any]) -> Void) -> EventToken {
        emitter.on(event, handler: handler)
    }
    public static func off(_ token: EventToken) { emitter.off(token) }

    public static func destroy() {
        // Listeners go at once, so `on` calls made after `destroy` are kept.
        emitter.removeAll()
        onMain {
            dismissPanel(); hideLauncher(); wvManager?.tearDown(); wvManager = nil
            config = nil; serverThemeColor = nil
        }
    }

    // MARK: - Private

    private static let defaultColor = UIColor(red: 99/255, green: 102/255, blue: 241/255, alpha: 1)

    private static func resolveColor(config: QuackbackConfig) -> UIColor {
        return serverThemeColor ?? defaultColor
    }

    private static func fetchTheme(instanceUrl: URL) {
        let url = instanceUrl.appendingPathComponent("api/widget/config.json")
        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let theme = json["theme"] as? [String: Any] else { return }

            let hex = theme["lightPrimary"] as? String
            guard let color = parseHex(hex) else { return }
            DispatchQueue.main.async {
                serverThemeColor = color
                launcher?.backgroundColor = color
            }
        }.resume()
    }

    private static func ensureWV(_ config: QuackbackConfig) {
        guard wvManager == nil else { return }
        let m = QuackbackWebView(config: config); m.delegate = Delegate.shared; wvManager = m
    }
    private static func presentPanel() {
        guard !isShowing, let wvManager else { return }
        let pc = PanelController(webViewManager: wvManager)
        let id = ObjectIdentifier(pc)
        pc.onDismiss = {
            // A panel that was replaced (close then open) must not touch the new one's state.
            if let current = panel, ObjectIdentifier(current) != id { return }
            isShowing = false; launcher?.setOpen(false); wvManager.setShown(false)
        }
        guard let top = topVC else { return }
        top.present(pc, animated: true); isShowing = true; launcher?.setOpen(true); panel = pc
        wvManager.setShown(true)
    }
    private static func dismissPanel() {
        panel?.dismiss(animated: true); panel = nil; isShowing = false; launcher?.setOpen(false)
        wvManager?.setShown(false)
    }
    private static func launcherTapped() { isShowing ? close() : open() }

    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first { $0.isKeyWindow }
    }
    private static var topVC: UIViewController? {
        var vc = keyWindow?.rootViewController; while let p = vc?.presentedViewController { vc = p }; return vc
    }
    private static func parseHex(_ hex: String?) -> UIColor? {
        guard let hex, hex.hasPrefix("#"), hex.count == 7 else { return nil }
        var rgb: UInt64 = 0; Scanner(string: String(hex.dropFirst())).scanHexInt64(&rgb)
        return UIColor(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }

    private final class Delegate: QuackbackWebViewDelegate {
        static let shared = Delegate()
        func webViewDidReceiveEvent(_ event: QuackbackEvent, data: [String: Any]) {
            if event == .close { dismissPanel() }
            if event == .navigate, let s = data["url"] as? String, let url = URL(string: s),
               url.scheme == "https" || url.scheme == "http" {
                UIApplication.shared.open(url)
            }
            emitter.emit(event, data: data)
        }
    }
}
#else
import Foundation

public enum Quackback {
    private static var config: QuackbackConfig?
    private static let emitter = EventEmitter()

    public static func configure(_ config: QuackbackConfig, identity: Identity? = nil) { self.config = config }
    public static func identify() {}
    public static func identify(ssoToken: String) {}
    public static func logout() {}
    public static func metadata(_ patch: [String: String?]) {}
    public static func open(view: OpenView? = nil, title: String? = nil, board: String? = nil) {}
    public static func close() {}
    public static func showLauncher() {}
    public static func hideLauncher() {}
    @discardableResult
    public static func on(_ event: QuackbackEvent, handler: @escaping @Sendable ([String: Any]) -> Void) -> EventToken {
        emitter.on(event, handler: handler)
    }
    public static func off(_ token: EventToken) { emitter.off(token) }
    public static func destroy() { emitter.removeAll(); config = nil }
}
#endif
