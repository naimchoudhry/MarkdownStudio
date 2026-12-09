// clear-implements: markdown-conversion#1.1
// clear-implements: markdown-conversion#14.1
import Foundation
import WebKit
import MarkdownFormatContract

/// The Markdown converter: `markdown.js`, and a host that runs it in an offscreen web view.
public enum MarkdownFormatUnit: MarkdownFormatEntryPoint {
    public static var converterScriptSource: String {
        resource("markdown", "js")
    }

    /// The harness page (`harness.html`) with `markdown.js` inlined.
    public static var harnessPageHTML: String {
        resource("harness", "html").replacingOccurrences(
            of: "/* MARKDOWN_STUDIO_CONVERTER_SCRIPT */",
            with: converterScriptSource.replacingOccurrences(of: "</script", with: "<\\/script")
        )
    }

    public static func makeConverter() async throws(MarkdownConversionError) -> any MarkdownConverting {
        let converter = WebViewMarkdownConverter()
        try await converter.load(harnessPageHTML)
        return converter
    }

    private static func resource(_ name: String, _ ext: String) -> String {
        guard let url = Bundle.module.url(forResource: name, withExtension: ext),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return text
    }
}

/// Runs the harness page's functions in an offscreen web view.
final class WebViewMarkdownConverter: NSObject, MarkdownConverting, WKNavigationDelegate {
    /// Laid out at a window's size, so rendered text is measured as in the app.
    private let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600), configuration: WKWebViewConfiguration())
    private var loading: CheckedContinuation<Bool, Never>?

    func load(_ page: String) async throws(MarkdownConversionError) {
        webView.navigationDelegate = self
        let loaded = await withCheckedContinuation { continuation in
            loading = continuation
            webView.loadHTMLString(page, baseURL: nil)
        }
        guard loaded else { throw .pageFailedToLoad }
    }

    func html(for markdown: String) async throws(MarkdownConversionError) -> String {
        try await call("return harnessToHTML(text)", markdown)
    }

    func markdown(fromHTML html: String) async throws(MarkdownConversionError) -> String {
        try await call("return harnessFromHTML(text)", html)
    }

    func roundTrip(_ markdown: String) async throws(MarkdownConversionError) -> String {
        try await call("return harnessRoundTrip(text)", markdown)
    }

    private func call(_ body: String, _ text: String) async throws(MarkdownConversionError) -> String {
        let result: Any?
        do {
            result = try await webView.callAsyncJavaScript(body, arguments: ["text": text], contentWorld: .page)
        } catch {
            let message = (error as NSError).userInfo["WKJavaScriptExceptionMessage"] as? String
            throw .scriptFailed(message ?? error.localizedDescription)
        }
        return result as? String ?? ""
    }

    private func finishLoading(_ loaded: Bool) {
        loading?.resume(returning: loaded)
        loading = nil
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finishLoading(true)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        finishLoading(false)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        finishLoading(false)
    }
}
