//
//  WebViewMetaFetcher.swift
//  RecipeManager
//
//  Uses a real WKWebView (browser context) to load the URL and extract og: meta via JavaScript.
//  Works better than URLSession for TikTok/Instagram etc. that block or limit non-browser requests.
//

import Foundation
import UIKit
import WebKit

/// Load a URL in WKWebView and extract og:description, og:title, og:image via JavaScript.
/// Call from MainActor only. Uses a real browser context so TikTok/Instagram etc. serve full HTML.
@MainActor
func fetchOGMetaWithWebView(url: URL) async -> (description: String?, title: String?, imageURL: String?) {
    let config = WKWebViewConfiguration()
    let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), configuration: config)
    webView.isInspectable = false
    webView.isHidden = true
    // Some sites only load properly when WebView is in a window hierarchy.
    if let window = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .flatMap(\.windows)
        .first(where: { $0.isKeyWindow }) {
        window.rootViewController?.view.addSubview(webView)
    }

    return await withCheckedContinuation { (continuation: CheckedContinuation<OGMetaResult, Never>) in
        let delegate = MetaFetcherDelegate(continuation: continuation, webView: webView)
        objc_setAssociatedObject(webView, &delegateKey, delegate, .OBJC_ASSOCIATION_RETAIN)
        webView.navigationDelegate = delegate

        let request = URLRequest(url: url)
        webView.load(request)

        // Timeout: if page doesn't finish in 15s, return nil (delegate ensures single resume).
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            delegate.tryResumeWithNil()
        }
    }
}

private var delegateKey: UInt8 = 0

private typealias OGMetaResult = (description: String?, title: String?, imageURL: String?)

private final class MetaFetcherDelegate: NSObject, WKNavigationDelegate {
    var continuation: CheckedContinuation<OGMetaResult, Never>
    weak var webView: WKWebView?
    private var hasResumed = false
    private let lock = NSLock()

    init(continuation: CheckedContinuation<OGMetaResult, Never>, webView: WKWebView) {
        self.continuation = continuation
        self.webView = webView
    }

    private func removeWebView() {
        DispatchQueue.main.async { [weak self] in
            self?.webView?.removeFromSuperview()
        }
    }

    func tryResumeWithNil() {
        lock.lock()
        guard !hasResumed else { lock.unlock(); return }
        hasResumed = true
        lock.unlock()
        removeWebView()
        continuation.resume(returning: (nil, nil, nil))
    }

    private func resume(desc: String?, title: String?, image: String?) {
        lock.lock()
        guard !hasResumed else { lock.unlock(); return }
        hasResumed = true
        lock.unlock()
        removeWebView()
        continuation.resume(returning: (desc, title, image))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let script = """
        (function() {
            function getMeta(property) {
                var el = document.querySelector('meta[property="' + property + '"]') || document.querySelector('meta[name="' + property + '"]');
                return el ? (el.getAttribute('content') || '').trim() : '';
            }
            return JSON.stringify({
                description: getMeta('og:description') || getMeta('twitter:description'),
                title: getMeta('og:title') || getMeta('twitter:title'),
                image: getMeta('og:image') || getMeta('twitter:image')
            });
        })();
        """
        webView.evaluateJavaScript(script) { [weak self] result, _ in
            guard let self else { return }
            var desc: String?, title: String?, image: String?
            if let jsonString = result as? String,
               let data = jsonString.data(using: .utf8),
               let dict = try? JSONSerialization.jsonObject(with: data) as? [String: String] {
                let d = dict["description"]?.trimmingCharacters(in: .whitespacesAndNewlines)
                let t = dict["title"]?.trimmingCharacters(in: .whitespacesAndNewlines)
                let i = dict["image"]?.trimmingCharacters(in: .whitespacesAndNewlines)
                if !(d?.isEmpty ?? true) { desc = d }
                if !(t?.isEmpty ?? true) { title = t }
                if !(i?.isEmpty ?? true) { image = i }
            }
            self.resume(desc: desc, title: title, image: image)
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        resume(desc: nil, title: nil, image: nil)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        resume(desc: nil, title: nil, image: nil)
    }
}
