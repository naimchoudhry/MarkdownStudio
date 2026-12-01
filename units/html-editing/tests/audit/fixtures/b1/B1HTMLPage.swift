import Foundation
import WebKit
import HTMLEditingContract
import HTMLEditing

/// An HTML document loaded the way the rendered pane loads one, with the editing script installed in its own
/// content world as the contract says, and a `localfile:` scheme handler the evidence controls.
final class B1HTMLPage {
    let webView: WKWebView
    let log = B1MessageLog()
    let scheme = B1LocalFileScheme()
    let world = WKContentWorld.world(name: HTMLEditingScript.contentWorldName)
    private let waiter = B1LoadWaiter()

    init(source: String, baseURL: String, allowsAccess: Bool = true, editable: Bool = true) async throws {
        scheme.allows = allowsAccess
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(scheme, forURLScheme: "localfile")
        for message in HTMLEditorMessage.allCases {
            configuration.userContentController.add(log, contentWorld: world, name: message.rawValue)
        }
        configuration.userContentController.addUserScript(WKUserScript(source: HTMLEditingUnit.editingScriptSource, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world))
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 600), configuration: configuration)
        try await waiter.load(html: source, in: webView, baseURL: URL(string: baseURL))
        try await webView.b1Call("\(HTMLEditorScriptAPI.adoptSource)(s, e)", ["s": source, "e": editable], world: world)
    }

    func reloadImages() async throws {
        try await webView.b1Call("\(HTMLEditorScriptAPI.reloadImages)()", world: world)
    }

    func string(_ body: String, _ arguments: [String: Any] = [:]) async throws -> String {
        (try await webView.b1Call(body, arguments)) as? String ?? ""
    }
}
