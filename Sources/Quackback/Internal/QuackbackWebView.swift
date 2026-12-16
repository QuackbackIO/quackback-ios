#if canImport(UIKit)
import UIKit
import WebKit

protocol QuackbackWebViewDelegate: AnyObject {
    func webViewDidReceiveEvent(_ event: QuackbackEvent, data: [String: Any])
}

/// Owns the widget WebView. Main thread only.
final class QuackbackWebView: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    private(set) var webView: WKWebView?
    private let config: QuackbackConfig
    weak var delegate: QuackbackWebViewDelegate?
    private var session: WidgetSession

    init(config: QuackbackConfig) {
        self.config = config
        self.session = WidgetSession(locale: config.locale)
        super.init()
    }

    func loadIfNeeded() {
        guard webView == nil else { return }
        let wkConfig = WKWebViewConfiguration()
        let ucc = WKUserContentController()
        ucc.addUserScript(WKUserScript(source: JSBridge.bridgeScript, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        ucc.add(self, name: "quackback")
        wkConfig.userContentController = ucc
        let wv = WKWebView(frame: .zero, configuration: wkConfig)
        wv.navigationDelegate = self; wv.isOpaque = false; wv.backgroundColor = .clear
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        wv.load(URLRequest(url: config.widgetURL)); webView = wv
    }

    func identify(_ command: String) { run(session.identify(command)) }
    func updateMetadata(_ patch: [String: String?]) { run(session.updateMetadata(patch)) }
    func open(_ command: String) { run(session.open(command)) }
    func setShown(_ shown: Bool) { run(session.setShown(shown)) }

    private func run(_ commands: [String]) {
        for js in commands { webView?.evaluateJavaScript(js) }
    }

    func tearDown() {
        discardWebView()
        session = WidgetSession(locale: config.locale)
    }

    /// Drop the WebView but keep what is waiting to be sent: the next
    /// `loadIfNeeded` starts a fresh load.
    private func discardWebView() {
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "quackback")
        webView?.stopLoading(); webView?.removeFromSuperview(); webView = nil
    }

    private func loadFailed() {
        if let commands = session.loadFailed() { run(commands) } else { discardWebView() }
    }

    func userContentController(_ uc: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "quackback", message.frameInfo.isMainFrame,
              let body = message.body as? String,
              let parsed = JSBridge.parseEvent(body) else { return }
        if parsed.event == .ready { run(session.ready()) }
        delegate?.webViewDidReceiveEvent(parsed.event, data: parsed.data)
    }

    // Fires before the new page exists, so its `ready` always comes after.
    func webView(_ wv: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        session.pageWillLoad()
    }

    // A load that never committed leaves the previous page, if any, in place.
    func webView(_ wv: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        loadFailed()
    }

    // The web content process died (for example under memory pressure): load again.
    func webViewWebContentProcessDidTerminate(_ wv: WKWebView) {
        session.pageWillLoad()
        wv.reload()
    }

    func webView(_ wv: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if action.navigationType == .linkActivated, let url = action.request.url, url.host != config.instanceUrl.host {
            UIApplication.shared.open(url); decisionHandler(.cancel); return
        }
        decisionHandler(.allow)
    }
}
#endif
