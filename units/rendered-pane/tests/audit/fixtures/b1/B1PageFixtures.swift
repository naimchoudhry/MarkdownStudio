import Foundation
import Testing
import WebKit

/// A 1 by 1 pixel PNG.
let b1PNG = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")!

/// Serves `localfile:` requests for a page under test: answers every request with a PNG (or a stylesheet or script
/// for those extensions) while `allows` is true, else fails it as the app's file server fails a blocked file.
final class B1LocalFileScheme: NSObject, WKURLSchemeHandler {
    var allows = true
    var requests: [String] = []

    func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else { return }
        requests.append(url.absoluteString)
        guard allows else {
            urlSchemeTask.didFailWithError(URLError(.noPermissionsToReadFile))
            return
        }
        let ext = url.pathExtension.lowercased()
        let (mime, body): (String, Data) = switch ext {
        case "css": ("text/css", Data("body { color: rgb(1, 2, 3); }".utf8))
        case "js": ("text/javascript", Data("window.__b1scriptFile = 1;".utf8))
        default: ("image/png", b1PNG)
        }
        urlSchemeTask.didReceive(URLResponse(url: url, mimeType: mime, expectedContentLength: body.count, textEncodingName: nil))
        urlSchemeTask.didReceive(body)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {}
}

/// Records the messages a page posts.
final class B1MessageLog: NSObject, WKScriptMessageHandler {
    var messages: [(name: String, body: Any)] = []

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        messages.append((message.name, message.body))
    }

    func count(_ name: String) -> Int { messages.filter { $0.name == name }.count }
}

final class B1LoadWaiter: NSObject, WKNavigationDelegate {
    private var continuation: CheckedContinuation<Void, Error>?

    func load(html: String, in webView: WKWebView, baseURL: URL?) async throws {
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            continuation = c
            webView.navigationDelegate = self
            webView.loadHTMLString(html, baseURL: baseURL)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { continuation?.resume(); continuation = nil }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) { continuation?.resume(throwing: error); continuation = nil }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) { continuation?.resume(throwing: error); continuation = nil }
}

struct B1PageError: Error, CustomStringConvertible {
    let description: String
}

/// Runs `check` every few milliseconds until it holds or `seconds` pass.
func b1WaitUntil(seconds: Double = 5, _ check: () async -> Bool) async -> Bool {
    let deadline = Date().addingTimeInterval(seconds)
    while Date() < deadline {
        if await check() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return await check()
}

extension WKWebView {
    /// Calls a function body in the page world (or `world`) with arguments, returning its result.
    @discardableResult
    func b1Call(_ body: String, _ arguments: [String: Any] = [:], world: WKContentWorld = .page) async throws -> Any? {
        do {
            return try await callAsyncJavaScript(body, arguments: arguments, contentWorld: world)
        } catch {
            let ns = error as NSError
            throw B1PageError(description: (ns.userInfo["WKJavaScriptExceptionMessage"] as? String) ?? ns.localizedDescription)
        }
    }
}
