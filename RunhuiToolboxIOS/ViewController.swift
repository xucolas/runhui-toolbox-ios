import UIKit
import WebKit

class ViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {

    private var webView: WKWebView!
    private var progressView: UIProgressView!
    private var offlineURL: URL?

    // 主站点地址
    private let remoteURL = URL(string: "https://tool.quartzpacific.com.cn/")!

    // 应用版本，供 JS 桥接使用
    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        return v ?? "1.0.1"
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupWebView()
        setupProgressView()
        locateOfflineBundle()
        loadInitialContent()
    }

    deinit {
        webView?.removeObserver(self, forKeyPath: "estimatedProgress")
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "RunhuiApp")
    }

    // MARK: - Setup

    private func setupWebView() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.javaScriptEnabled = true
        if #available(iOS 14.0, *) {
            config.defaultWebpagePreferences.allowsContentJavaScript = true
        }

        let userContent = WKUserContentController()
        // JS 桥接：复刻 Android 的 window.RunhuiApp 接口
        let bridgeScript = WKUserScript(
            source: bridgeJavaScript(),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        userContent.addUserScript(bridgeScript)
        userContent.add(self, name: "RunhuiApp")
        config.userContentController = userContent

        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.bounces = true
        view.addSubview(webView)

        webView.addObserver(self, forKeyPath: "estimatedProgress", options: .new, context: nil)
    }

    private func setupProgressView() {
        progressView = UIProgressView(progressViewStyle: .default)
        progressView.translatesAutoresizingMaskIntoConstraints = false
        progressView.progressTintColor = UIColor(red: 0.18, green: 0.55, blue: 0.95, alpha: 1)
        view.addSubview(progressView)
        NSLayoutConstraint.activate([
            progressView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            progressView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func locateOfflineBundle() {
        // 若把 website_check 拷贝为 www 资源放入 bundle，则可用于离线兜底
        if let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "www") {
            offlineURL = url
        }
    }

    private func loadInitialContent() {
        var request = URLRequest(url: remoteURL, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 15)
        webView.load(request)
    }

    private func loadOfflineFallback() {
        guard let offlineURL = offlineURL else {
            showErrorPage()
            return
        }
        let dir = offlineURL.deletingLastPathComponent()
        webView.loadFileURL(offlineURL, allowingReadAccessTo: dir)
    }

    private func showErrorPage() {
        let html = """
        <html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>body{font-family:-apple-system,sans-serif;background:#0F0F0F;color:#eee;display:flex;height:100vh;align-items:center;justify-content:center;flex-direction:column;text-align:center;padding:24px}button{margin-top:20px;padding:10px 24px;border:none;border-radius:8px;background:#2D7CF6;color:#fff;font-size:16px}</style>
        </head><body><h2>无法连接到服务器</h2><p>请检查网络后重试</p>
        <button onclick="location.reload()">重新加载</button></body></html>
        """
        webView.loadHTMLString(html, baseURL: nil)
    }

    // MARK: - JS Bridge

    private func bridgeJavaScript() -> String {
        // 复刻 Android window.RunhuiApp，把调用转发到 WK 的 messageHandlers
        return """
        (function(){
          if (window.RunhuiApp) return;
          var nativeVersion = '\(appVersion)';
          var handler = (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.RunhuiApp) ? window.webkit.messageHandlers.RunhuiApp : null;
          function post(action, params){
            if(!handler) return;
            try { handler.postMessage(JSON.stringify({action:action, params:params||{}})); } catch(e){}
          }
          window.RunhuiApp = {
            platform: 'ios',
            version: nativeVersion,
            getAppVersion: function(){ return nativeVersion; },
            showToast: function(msg){ post('showToast', {message: msg}); },
            openExternal: function(url){ post('openExternal', {url: url}); },
            shareText: function(title, text){ post('shareText', {title: title, text: text}); }
          };
        })();
        """
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "RunhuiApp", let body = message.body as? String,
              let data = body.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        let action = json["action"] as? String ?? ""
        let params = json["params"] as? [String: Any] ?? [:]

        switch action {
        case "showToast":
            if let msg = params["message"] as? String {
                DispatchQueue.main.async { self.showToast(msg) }
            }
        case "openExternal":
            if let url = params["url"] as? String, let u = URL(string: url) {
                DispatchQueue.main.async { UIApplication.shared.open(u, options: [:]) }
            }
        case "shareText":
            let title = params["title"] as? String ?? ""
            let text = params["text"] as? String ?? ""
            DispatchQueue.main.async { self.shareText(title: title, text: text) }
        default:
            break
        }
    }

    private func showToast(_ message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            alert.dismiss(animated: true)
        }
    }

    private func shareText(title: String, text: String) {
        let activity = UIActivityViewController(activityItems: [title, text], applicationActivities: nil)
        if let pop = activity.popoverPresentationController {
            pop.sourceView = view
        }
        present(activity, animated: true)
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        progressView.isHidden = false
        progressView.setProgress(0, animated: false)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        progressView.setProgress(1, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.progressView.isHidden = true
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        // 网络不可达时回退离线资源
        if (error as NSError).code == NSURLErrorNotConnectedToInternet ||
           (error as NSError).code == NSURLErrorTimedOut ||
           (error as NSError).code == NSURLErrorCannotConnectToHost {
            loadOfflineFallback()
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        progressView.isHidden = true
    }

    // 处理下载：非导航的下载响应交给系统浏览器
    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if let mime = navigationResponse.response.mimeType,
           (mime == "application/octet-stream" || mime.contains("application/zip") || mime.contains("application/pdf")) {
            if let url = navigationResponse.response.url {
                UIApplication.shared.open(url, options: [:])
            }
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    // MARK: - WKUIDelegate (权限与弹窗)

    @available(iOS 15.0, *)
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        // iOS 14.3+ 支持 getUserMedia；此处直接授权（实际仍会弹系统权限框）
        decisionHandler(.grant)
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(alert.textFields?.first?.text) })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(nil) })
        present(alert, animated: true)
    }

    // MARK: - KVO

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        if keyPath == "estimatedProgress" {
            let p = Float(webView.estimatedProgress)
            progressView.setProgress(p, animated: true)
        }
    }
}
