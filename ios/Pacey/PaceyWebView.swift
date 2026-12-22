import SwiftUI
import WebKit

/// Full-screen web view that shows the bundled web app at app://pacey/index.html.
struct PaceyWebView: UIViewRepresentable {
    static let startURL = URL(string: "app://pacey/index.html")!

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(AppSchemeHandler(), forURLScheme: AppSchemeHandler.scheme)
        config.websiteDataStore = .default() // keeps localStorage (the app's saved data) between launches
        config.allowsInlineMediaPlayback = true

        // No pinch zoom: the app is drawn for the phone screen.
        let noZoom = """
        (function () {
          var m = document.querySelector('meta[name=viewport]');
          if (!m) { m = document.createElement('meta'); m.name = 'viewport'; document.head.appendChild(m); }
          m.content = 'width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover';
        })();
        """
        config.userContentController.addUserScript(
            WKUserScript(source: noZoom, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        // The night's numbers for the lock screen (see runtime.js).
        config.userContentController.add(WeakMessageHandler(context.coordinator), name: "pacey")

        let webView = WKWebView(frame: .zero, configuration: config)
        let dark = UIColor(red: 0x1A / 255.0, green: 0x1A / 255.0, blue: 0x1C / 255.0, alpha: 1)
        webView.isOpaque = false
        webView.backgroundColor = dark
        webView.scrollView.backgroundColor = dark
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never // let the page handle safe areas
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsLinkPreview = false
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        context.coordinator.webView = webView
        #if DEBUG
        if #available(iOS 16.4, *) { webView.isInspectable = true } // Safari › Develop menu, for testing
        #endif
        webView.load(URLRequest(url: Self.startURL))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    /// Keeps the app inside app://pacey. Phone calls, texts, maps and ride links open in the phone's own apps.
    /// Also passes lock screen taps (saved while the app was in the background) to the page.
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        weak var webView: WKWebView?
        private var loaded = false
        private var replaying = false
        /// Retries left when the page isn't ready for lock screen taps yet.
        private var retriesLeft = 0
        private static let maxRetries = 5

        override init() {
            super.init()
            let center = NotificationCenter.default
            center.addObserver(self, selector: #selector(replayLockTaps), name: UIApplication.didBecomeActiveNotification, object: nil)
            center.addObserver(self, selector: #selector(replayLockTaps), name: .paceyLockQueue, object: nil)
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "pacey", let body = message.body as? [String: Any] else { return }
            LiveActivityController.shared.handle(body)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            loaded = true
            replayLockTaps()
        }

        /// Only while the app is open: in the background the lock screen keeps its "Logged" message and Undo.
        @objc private func replayLockTaps() {
            retriesLeft = Self.maxRetries
            tryReplay()
        }

        private func tryReplay() {
            DispatchQueue.main.async { [weak self] in
                guard let self, let webView = self.webView, self.loaded, !self.replaying,
                      UIApplication.shared.applicationState == .active else { return }
                let list = LockQueue.actions
                guard !list.isEmpty,
                      let data = try? JSONSerialization.data(withJSONObject: list),
                      let json = String(data: data, encoding: .utf8) else { return }
                self.replaying = true
                webView.evaluateJavaScript("window.paceyApplyLockActions ? window.paceyApplyLockActions(\(json)) : false") { result, _ in
                    self.replaying = false
                    guard (result as? Bool) == true else {
                        // Page not ready yet: try again shortly, a few times, while the app is open.
                        guard self.retriesLeft > 0 else { return }
                        self.retriesLeft -= 1
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.tryReplay() }
                        return
                    }
                    LockQueue.remove(first: list.count)
                    LockQueue.lastLogged = nil
                    webView.evaluateJavaScript("window.paceyLockResend && window.paceyLockResend()", completionHandler: nil)
                    if !LockQueue.actions.isEmpty { self.tryReplay() }
                }
            }
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url, let scheme = url.scheme?.lowercased() else {
                decisionHandler(.cancel); return
            }
            if ["app", "about", "blob", "data"].contains(scheme) || action.targetFrame?.isMainFrame == false {
                decisionHandler(.allow); return
            }
            openOutside(url)
            decisionHandler(.cancel)
        }

        // window.open(url, '_blank'): open it outside the app instead of a new window.
        func webView(_ webView: WKWebView,
                     createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url { openOutside(url) }
            return nil
        }

        // If the web content process is ended by iOS (low memory), reload instead of showing a blank screen.
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            loaded = false
            webView.load(URLRequest(url: PaceyWebView.startURL))
        }

        private func openOutside(_ url: URL) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
}

/// WKUserContentController keeps its handlers alive; this stops it keeping the coordinator alive too.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}
