import SwiftUI
import UIKit
import WebKit

struct WebViewContainer: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let webpagePreferences = WKWebpagePreferences()
        webpagePreferences.allowsContentJavaScript = true
        webpagePreferences.preferredContentMode = .mobile

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.defaultWebpagePreferences = webpagePreferences
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []

        // 在文档开始阶段注入轻量 CSS，只优化触摸反馈，不修改站点业务逻辑。
        let styleScript = WKUserScript(
            source: CustomWebStyle.injectionJavaScript,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        configuration.userContentController.addUserScript(styleScript)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.keyboardDismissMode = .interactive
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic

        // UIScrollView 默认会短暂延迟 touch-down，以判断用户是点击还是滚动。
        // 对按钮很多的网页，关闭延迟通常会让点击反馈更直接。
        webView.scrollView.delaysContentTouches = false
        webView.scrollView.canCancelContentTouches = true
        webView.scrollView.decelerationRate = .normal
        webView.allowsLinkPreview = false

        if #available(iOS 16.4, *) {
            // 仅用于排查问题；需要时可配合 Mac Safari 的 Web Inspector。
            webView.isInspectable = AppConfig.enableWebInspector
        }

        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        webView.scrollView.backgroundColor = .systemBackground

        context.coordinator.webView = webView

        let request = URLRequest(
            url: AppConfig.startURL,
            cachePolicy: .useProtocolCachePolicy,
            timeoutInterval: 60
        )
        webView.load(request)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        weak var webView: WKWebView?
        private var downloadHandlers: [ObjectIdentifier: AnyObject] = [:]

        // MARK: Navigation

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            let scheme = url.scheme?.lowercased() ?? ""

            if scheme == "http" || scheme == "https" || scheme == "about" || scheme == "blob" || scheme == "data" {
                if AppConfig.openExternalHTTPLinksInSafari,
                   (scheme == "http" || scheme == "https"),
                   !AppConfig.isInternal(url) {
                    UIApplication.shared.open(url)
                    decisionHandler(.cancel)
                    return
                }

                if #available(iOS 14.5, *), navigationAction.shouldPerformDownload {
                    decisionHandler(.download)
                } else {
                    decisionHandler(.allow)
                }
                return
            }

            // tel:、mailto:、App 回跳等自定义 scheme 交给系统处理。
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
            }
            decisionHandler(.cancel)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
        ) {
            if #available(iOS 14.5, *) {
                let disposition = (navigationResponse.response as? HTTPURLResponse)?
                    .value(forHTTPHeaderField: "Content-Disposition")?
                    .lowercased() ?? ""

                if !navigationResponse.canShowMIMEType || disposition.contains("attachment") {
                    decisionHandler(.download)
                    return
                }
            }
            decisionHandler(.allow)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            webView.reload()
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            let nsError = error as NSError
            if nsError.code == NSURLErrorCancelled { return }
            presentError(message: error.localizedDescription)
        }

        // MARK: New windows / target=_blank

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard navigationAction.targetFrame == nil,
                  let url = navigationAction.request.url else {
                return nil
            }
            webView.load(URLRequest(url: url))
            return nil
        }

        // MARK: JavaScript dialogs

        func webView(
            _ webView: WKWebView,
            runJavaScriptAlertPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping () -> Void
        ) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler() })
            present(alert)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptConfirmPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (Bool) -> Void
        ) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
            present(alert)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptTextInputPanelWithPrompt prompt: String,
            defaultText: String?,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (String?) -> Void
        ) {
            let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
            alert.addTextField { $0.text = defaultText }
            alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(nil) })
            alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
                completionHandler(alert.textFields?.first?.text)
            })
            present(alert)
        }

        // MARK: Camera / microphone

        @available(iOS 15.0, *)
        func webView(
            _ webView: WKWebView,
            requestMediaCapturePermissionFor origin: WKSecurityOrigin,
            initiatedByFrame frame: WKFrameInfo,
            type: WKMediaCaptureType,
            decisionHandler: @escaping (WKPermissionDecision) -> Void
        ) {
            // 每个来源仍由系统向用户询问，不静默授权。
            decisionHandler(.prompt)
        }

        // MARK: Downloads (iOS 14.5+)

        @available(iOS 14.5, *)
        func webView(
            _ webView: WKWebView,
            navigationAction: WKNavigationAction,
            didBecome download: WKDownload
        ) {
            attachDownloadHandler(to: download)
        }

        @available(iOS 14.5, *)
        func webView(
            _ webView: WKWebView,
            navigationResponse: WKNavigationResponse,
            didBecome download: WKDownload
        ) {
            attachDownloadHandler(to: download)
        }

        @available(iOS 14.5, *)
        private func attachDownloadHandler(to download: WKDownload) {
            let identifier = ObjectIdentifier(download)
            let handler = DownloadHandler { [weak self] result in
                guard let self else { return }
                self.downloadHandlers.removeValue(forKey: identifier)

                switch result {
                case .success(let url):
                    self.presentShareSheet(for: url)
                case .failure(let error):
                    self.presentError(message: "下载失败：\(error.localizedDescription)")
                }
            }
            downloadHandlers[identifier] = handler
            download.delegate = handler
        }

        // MARK: Presentation helpers

        private func presentError(message: String) {
            let alert = UIAlertController(title: "网页加载失败", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "取消", style: .cancel))
            alert.addAction(UIAlertAction(title: "重试", style: .default) { [weak self] _ in
                self?.webView?.reload()
            })
            present(alert)
        }

        private func presentShareSheet(for url: URL) {
            let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            guard let presenter = topViewController() else { return }

            if let popover = activity.popoverPresentationController {
                popover.sourceView = presenter.view
                popover.sourceRect = CGRect(
                    x: presenter.view.bounds.midX,
                    y: presenter.view.bounds.midY,
                    width: 1,
                    height: 1
                )
            }
            presenter.present(activity, animated: true)
        }

        private func present(_ controller: UIViewController) {
            topViewController()?.present(controller, animated: true)
        }

        private func topViewController() -> UIViewController? {
            guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }),
                  let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
                return nil
            }

            var current = root
            while let presented = current.presentedViewController {
                current = presented
            }
            if let navigation = current as? UINavigationController {
                return navigation.visibleViewController ?? navigation
            }
            if let tab = current as? UITabBarController {
                return tab.selectedViewController ?? tab
            }
            return current
        }
    }
}

@available(iOS 14.5, *)
private final class DownloadHandler: NSObject, WKDownloadDelegate {
    private var destinationURL: URL?
    private let completion: (Result<URL, Error>) -> Void

    init(completion: @escaping (Result<URL, Error>) -> Void) {
        self.completion = completion
    }

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        do {
            let folder = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

            let safeFilename = URL(fileURLWithPath: suggestedFilename).lastPathComponent
            let filename = safeFilename.isEmpty ? "download" : safeFilename
            let destination = folder.appendingPathComponent(filename)
            destinationURL = destination
            completionHandler(destination)
        } catch {
            completionHandler(nil)
            completion(.failure(error))
        }
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let destinationURL else {
            completion(.failure(DownloadError.missingDestination))
            return
        }
        completion(.success(destinationURL))
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        completion(.failure(error))
    }

    private enum DownloadError: LocalizedError {
        case missingDestination

        var errorDescription: String? {
            "没有找到下载文件。"
        }
    }
}
