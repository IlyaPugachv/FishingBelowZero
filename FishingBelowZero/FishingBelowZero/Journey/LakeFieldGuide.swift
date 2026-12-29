import Foundation
import SwiftUI
import UIKit
import WebKit

struct LakeFieldGuide: View {
    @Environment(LakeGame.self) private var game
    @State private var document: String?
    @State private var deadline: ContinuousClock.Instant?
    @State private var ready = false
    @State private var closed = false

    let onExit: () -> Void

    var body: some View {
        ZStack {
            Color.deepIce.ignoresSafeArea()
            if let document, !closed {
                FieldGuidePage(html: document, onReady: reveal, onFailure: finish)
                    .ignoresSafeArea(.container)
                    .allowsHitTesting(ready)
                    .accessibilityHidden(!ready)
            }
            if !ready {
                PolarBackdrop()
                ProgressView("Loading field guide…")
                    .font(.lake(.headline))
                    .foregroundStyle(Color.snow)
                    .tint(Color.catchGold)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.lake(.headline))
                    .foregroundStyle(Color.snow)
                    .frame(width: 44, height: 44)
                    .lakeTool()
            }
            .buttonStyle(LakePressStyle())
            .accessibilityLabel("Close field guide")
            .padding(.top, 4)
            .padding(.trailing, 12)
        }
        .accessibilityAction(.escape) { close() }
        .task(id: closed) {
            guard !closed, document == nil else { return }
            let limit = ContinuousClock().now.advanced(by: .seconds(10))
            deadline = limit
            let html = try? await FieldGuidePublication.load()
            guard !Task.isCancelled, !closed else { return }
            guard let html, ContinuousClock().now < limit else {
                finish()
                return
            }
            document = html
        }
        .task(id: deadline) { [deadline] in
            guard let deadline else { return }
            do { try await ContinuousClock().sleep(until: deadline) }
            catch { return }
            if !Task.isCancelled, !ready { finish() }
        }
        .onDisappear { closed = true }
    }

    private func reveal() {
        guard !closed, !ready, let deadline else { return }
        guard ContinuousClock().now < deadline else {
            finish()
            return
        }
        self.deadline = nil
        ready = true
    }

    private func close() {
        guard !closed else { return }
        game.cue(.tap)
        finish()
    }

    private func finish() {
        guard !closed else { return }
        closed = true
        deadline = nil
        onExit()
    }
}

private nonisolated enum FieldGuidePublication {
    private static let slug = "fishing-below-zero"

    private struct Manifest: Decodable {
        let schema, revision: Int
        let slug, updatedAt, pageURL: String
        let useReserve: Bool
        let content: Copy
    }

    private struct Copy: Decodable {
        struct Example: Decodable { let label, question, answer: String }
        struct Section: Decodable { let heading, body: String }
        struct Question: Decodable { let question, answer: String }

        let title, heading, intro: String
        let example: Example
        let sections: [Section]
        let faq: [Question]

        var isValid: Bool {
            func accepts(_ value: String, _ limit: Int) -> Bool {
                value.utf16.count <= limit && !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            let empty = example.label.isEmpty && example.question.isEmpty && example.answer.isEmpty
            return accepts(title, 100) && accepts(heading, 160) && accepts(intro, 2400)
                && (empty || (accepts(example.label, 160) && accepts(example.question, 300) && accepts(example.answer, 2400)))
                && sections.count <= 12 && sections.allSatisfy { accepts($0.heading, 160) && accepts($0.body, 2400) }
                && faq.count <= 12 && faq.allSatisfy { accepts($0.question, 300) && accepts($0.answer, 2400) }
        }
    }

    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }

    @concurrent static func load() async throws -> String? {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 10
        let session = URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        return try await withTaskCancellationHandler {
            try await load(using: session)
        } onCancel: {
            session.invalidateAndCancel()
        }
    }

    private static func load(using session: URLSession) async throws -> String? {
        guard let index = URL(string: "https://ilyapugachv.github.io/game-guides/\(slug).json") else { return nil }
        let json = try await fetch(index, session: session, mime: "application/json", limit: 512_000)
        let entry = try JSONDecoder().decode(Manifest.self, from: json)
        guard !entry.useReserve, entry.schema == 1, entry.slug == slug, entry.revision > 0,
              !entry.updatedAt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, entry.content.isValid,
              entry.pageURL == "https://daily-punchline-guide.brawnypig4096.chatgpt.site/guides/\(slug)",
              let url = URL(string: entry.pageURL) else { return nil }

        let data = try await fetch(url, session: session, mime: "text/html", limit: 2_000_000)
        guard var page = String(data: data, encoding: .utf8),
              let start = page.range(of: "<head>")?.upperBound,
              let end = page[start...].range(of: "</head>")?.lowerBound else { return nil }
        let head = page[start..<end]
        guard head.contains(#"name="game-guide" content="\#(slug)""#),
              let number = head.range(of: #"name="guide-revision" content=""#)?.upperBound,
              let quote = head[number...].firstIndex(of: "\""),
              let revision = Int(head[number..<quote]), revision >= entry.revision,
              let first = page.range(of: #"<script type="application/json" id="guide-data">"#)?.upperBound,
              let last = page[first...].range(of: "</script>")?.lowerBound else { return nil }
        let content = try JSONDecoder().decode(Copy.self, from: Data(page[first..<last].utf8))
        guard content.isValid else { return nil }
        let policy = #"<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">"#
        page.insert(contentsOf: policy, at: start)
        return page
    }

    private static func fetch(_ url: URL, session: URLSession, mime: String, limit: Int) async throws -> Data {
        try Task.checkCancellation()
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              http.url == url, http.mimeType == mime, http.expectedContentLength <= Int64(limit)
        else { throw URLError(.badServerResponse) }
        var data = Data(capacity: limit)
        for try await byte in bytes {
            guard data.count < limit else { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        return data
    }
}

private struct FieldGuidePage: UIViewRepresentable {
    let html: String
    let onReady: () -> Void
    let onFailure: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onReady: onReady, onFailure: onFailure)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let page = WKWebView(frame: .zero, configuration: configuration)
        page.navigationDelegate = context.coordinator
        page.scrollView.contentInsetAdjustmentBehavior = .never
        page.isOpaque = false
        page.backgroundColor = .clear
        page.underPageBackgroundColor = .clear
        if page.loadHTMLString(html, baseURL: nil) == nil {
            Task { @MainActor in onFailure() }
        }
        return page
    }

    func updateUIView(_ page: WKWebView, context: Context) {}

    static func dismantleUIView(_ page: WKWebView, coordinator: Coordinator) {
        page.navigationDelegate = nil
        page.stopLoading()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        private let onReady: () -> Void
        private let onFailure: () -> Void
        private var loaded = false

        init(onReady: @escaping () -> Void, onFailure: @escaping () -> Void) {
            self.onReady = onReady
            self.onFailure = onFailure
        }

        func webView(
            _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
        ) {
            let local = !loaded && action.targetFrame?.isMainFrame == true
                && action.navigationType == .other && action.request.url?.absoluteString == "about:blank"
            decisionHandler(local ? .allow : .cancel)
            if !local && !loaded { onFailure() }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            loaded = true
            onReady()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            onFailure()
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            onFailure()
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            onFailure()
        }
    }
}
