import Foundation
import SwiftUI
import UIKit
import WebKit

struct HelpView: View {
    @Environment(LakeGame.self) private var game
    @State private var section: PracticeLesson? = .compare

    var body: some View {
        VStack(spacing: 0) {
            LakeHeader("How to Play")
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        introduction
                        ForEach(PracticeLesson.allCases, id: \.self) { lesson in
                            lessonRow(lesson, reader: reader)
                                .id(lesson)
                        }
                        FieldSeparator()
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 12)
                }
                .dismissGuideOnScroll(game)
                .scrollBounceBehavior(.basedOnSize)
            }
            LakeAction("Replay Tutorial", primary: false) {
                game.open(.tutorial)
            }
            .miraTarget("lesson")
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Find six differences")
                .lakeHeading(.title2, gold: true)
                .accessibilityAddTraits(.isHeader)
            Text("Compare each pair by day or by night. Find all six changes to finish your visit.")
            Text("No timer. Missed taps won’t end your attempt.")
                .foregroundStyle(Color.frost)
            Text("Your best result is the fewest hints you used.")
                .foregroundStyle(Color.frost)
        }
        .font(.body)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 12)
        .padding(.bottom, 22)
    }

    private func lessonRow(_ lesson: PracticeLesson, reader: ScrollViewProxy) -> some View {
        let open = section == lesson
        return VStack(alignment: .leading, spacing: 0) {
            FieldSeparator()
            Button {
                game.cue(.select)
                game.dismissMira()
                let transition: Animation = game.gentle ? .easeOut(duration: 0.13) : .snappy(duration: 0.22)
                withAnimation(transition) {
                    section = open ? nil : lesson
                } completion: {
                    if section == lesson {
                        withAnimation(game.gentle ? nil : .smooth(duration: 0.22)) {
                            reader.scrollTo(lesson, anchor: .top)
                        }
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    lesson.helpSymbol
                        .frame(width: 26)
                        .accessibilityHidden(true)
                    Text(lesson.helpTitle)
                        .font(.lake(.headline))
                        .foregroundStyle(open ? Color.catchGold : Color.snow)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .foregroundStyle(Color.frost)
                        .font(.subheadline.weight(.medium))
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 14)
                .frame(minHeight: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(LakePressStyle())
            .accessibilityValue(open ? "Expanded" : "Collapsed")
            VStack(alignment: .leading, spacing: 0) {
                if open {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(lesson.helpInstruction)
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Practice here. This won’t change your progress.")
                            .font(.subheadline)
                            .foregroundStyle(Color.frost)
                            .fixedSize(horizontal: false, vertical: true)
                        PracticeBoard(page: lesson.rawValue)
                            .frame(height: lesson == .memory ? 324 : 370)
                            .id(lesson.rawValue)
                    }
                    .padding(.bottom, 14)
                    .transition(.opacity)
                }
            }
            .clipped()
        }
    }
}

private extension PracticeLesson {
    var helpTitle: String {
        switch self {
        case .compare: "Compare"
        case .zoom: "Zoom and move"
        case .hint: "Hints"
        case .lantern: "Lantern Hunt"
        case .memory: "Frozen Memory"
        }
    }

    var helpInstruction: String {
        switch self {
        case .compare:
            "Tap a changed object in either picture. If it’s missing, the empty spot works too. Each find is marked in both pictures."
        case .zoom:
            "Pinch or use − and + to zoom up to 3×. Drag to move both pictures together. Tap the scale to reset the view."
        case .hint:
            "Hint points to a change. Tap the spot yourself to mark it. Until you find it, Hint takes you back to the same place at no extra cost."
        case .lantern:
            "Finish Night to unlock both challenges. Move the beam over the two pictures and find three changes. Tap inside the bright circle. When zoomed in, use Light to aim or Pan to move the pictures."
        case .memory:
            "Study the scene, then switch to Search to find three changes. Only Search accepts answers. Switch back to Study whenever you like."
        }
    }

    @ViewBuilder var helpSymbol: some View {
        switch self {
        case .compare:
            Image(systemName: "rectangle.on.rectangle")
                .foregroundStyle(Color.catchGold)
        case .zoom:
            Image(systemName: "plus.magnifyingglass")
                .foregroundStyle(Color.catchGold)
        case .hint:
            LakeSymbol("btnHint")
        case .lantern:
            LakeSymbol("btnLantern")
        case .memory:
            LakeSymbol("btnMemory")
        }
    }
}

// MARK: - Field guide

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
                ProgressView("Loading guide…")
                    .font(.lake(.headline))
                    .foregroundStyle(Color.snow)
                    .tint(Color.catchGold)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background { PolarBackdrop() }
                    .transition(.opacity)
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
            .accessibilityLabel("Close guide")
            .accessibilityIdentifier("daily.guide.close")
            .padding(.top, 4)
            .padding(.trailing, 12)
        }
        .accessibilityAction(.escape) { close() }
        .task(id: closed) {
            guard !closed, document == nil else { return }
            let limit = ContinuousClock().now.advanced(by: .seconds(10))
            deadline = limit
            game.refreshNews()
            let html = try? await LakePublications.loadGuide()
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
        withAnimation(.easeOut(duration: 0.2)) { ready = true }
    }

    private func close() {
        guard !closed else { return }
        game.cue(.tap)
        FishingAppDelegate.setOrientations(.portrait)
        finish()
    }

    private func finish() {
        guard !closed else { return }
        closed = true
        deadline = nil
        onExit()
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
            let local = action.targetFrame?.isMainFrame == true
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

// MARK: - Field guide and lake news

nonisolated enum LakePublications {
    private static let slug = "fishing-below-zero"

    private struct Manifest: Decodable {
        let schema, revision: Int
        let slug: String
        let pageURL: URL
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

    private static func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 10
        return URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
    }

    private struct NewsFeed: Decodable {
        let news: [LakeNewsItem]
    }

    @concurrent static func loadNews() async throws -> [LakeNewsItem] {
        guard let url = URL(string: "https://api.npoint.io/3a433edaeec4307b1549") else {
            throw URLError(.badURL)
        }
        let session = makeSession()
        defer { session.invalidateAndCancel() }
        let data = try await fetch(url, session: session, mime: "application/json", limit: 64_000)
        let feed = try JSONDecoder().decode(NewsFeed.self, from: data)
        return feed.news.compactMap { item in
            let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let body = item.body.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty, !body.isEmpty else { return nil }
            return LakeNewsItem(title: title, body: body)
        }
    }

    @concurrent static func loadGuide() async throws -> String? {
        let session = makeSession()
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
        guard !entry.useReserve, entry.schema == 1, entry.slug == slug, entry.revision > 0, entry.content.isValid,
              let parts = URLComponents(url: entry.pageURL, resolvingAgainstBaseURL: false),
              parts.scheme == "https", let host = parts.host,
              host.hasSuffix(".brawnypig4096.chatgpt.site"),
              host.split(separator: ".", omittingEmptySubsequences: false).count == 4, host.first != ".",
              parts.user == nil, parts.password == nil, parts.port == nil,
              parts.query == nil, parts.fragment == nil,
              ["", "/", "/guides/\(slug)"].contains(parts.percentEncodedPath) else { return nil }

        let data = try await fetch(entry.pageURL, session: session, mime: "text/html", limit: 2_000_000)
        guard var page = String(data: data, encoding: .utf8),
              let start = page.range(of: "<head>")?.upperBound,
              page.contains(#"name="game-guide" content="\#(slug)""#),
              let number = page.range(of: #"name="guide-revision" content=""#)?.upperBound,
              let quote = page[number...].firstIndex(of: "\""),
              let revision = Int(page[number..<quote]), revision >= entry.revision,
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
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              http.url == url, http.mimeType == mime
        else { throw URLError(.badServerResponse) }
        guard data.count <= limit else { throw URLError(.dataLengthExceedsMaximum) }
        return data
    }
}
