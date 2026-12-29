import Foundation
import SwiftUI
import UIKit
import WebKit

struct HelpView: View {
    @Environment(LakeGame.self) private var game
    @State private var section: PracticeLesson? = .compare

    var body: some View {
        VStack(spacing: 0) {
            LakeHeader("How to Play", route: .help)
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
                game.open(.tutorial, from: .help)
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

@MainActor
final class FieldGuideReader: NSObject, WKNavigationDelegate, WKUIDelegate {
    enum State: Equatable {
        case loading, ready, unavailable
    }

    private weak var pane: WKWebView?
    private var navigation: WKNavigation?
    private var download: Task<Void, Never>?
    private var deadline: Task<Void, Never>?
    private var offline: Bool?
    private var state = State.loading
    private let onState: (State) -> Void

    init(onState: @escaping (State) -> Void) {
        self.onState = onState
    }

    func open(in pane: WKWebView, offline: Bool) {
        self.pane = pane
        pane.navigationDelegate = self
        pane.uiDelegate = self
        pane.customUserAgent = nil
        pane.allowsLinkPreview = false
        pane.allowsBackForwardNavigationGestures = false
        pane.scrollView.contentInsetAdjustmentBehavior = .never
        pane.isOpaque = false
        pane.backgroundColor = .clear
        pane.underPageBackgroundColor = .clear
        updateConnection(offline: offline)
    }

    func updateConnection(offline: Bool) {
        guard pane != nil, state != .ready, self.offline != offline else { return }
        self.offline = offline
        cancelLoading()
        download = Task { [weak self] in
            guard let self, !Task.isCancelled else { return }
            guard !offline else {
                self.finish(.unavailable)
                return
            }
            self.state = .loading
            self.onState(.loading)
            self.limitLoadingTime()
            let markup = try? await LakePublications.loadGuide()
            guard !Task.isCancelled, self.state == .loading, let pane = self.pane else { return }
            guard let markup, let navigation = pane.loadHTMLString(markup, baseURL: nil) else {
                self.finish(.unavailable)
                return
            }
            self.navigation = navigation
        }
    }

    func stop() {
        cancelLoading()
        pane = nil
    }

    private func cancelLoading() {
        download?.cancel()
        deadline?.cancel()
        navigation = nil
        pane?.stopLoading()
    }

    private func limitLoadingTime() {
        deadline?.cancel()
        deadline = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(10)) }
            catch { return }
            guard !Task.isCancelled, let self, self.state == .loading else { return }
            self.finish(.unavailable)
        }
    }

    private func finish(_ result: State) {
        deadline?.cancel()
        navigation = nil
        if result == .unavailable {
            download?.cancel()
            pane?.stopLoading()
        }
        state = result
        onState(result)
    }

    func webView(
        _ source: WKWebView, decidePolicyFor action: WKNavigationAction,
        preferences: WKWebpagePreferences,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy, WKWebpagePreferences) -> Void
    ) {
        if source === pane, state == .ready, action.navigationType == .linkActivated,
           action.sourceFrame.isMainFrame, action.targetFrame?.isMainFrame == true,
           let policy = LakePublications.privacyPolicyURL,
           action.request.url?.absoluteString == policy.absoluteString {
            decisionHandler(.cancel, preferences)
            UIApplication.shared.open(policy)
            return
        }
        let local = source === pane && state == .loading && action.targetFrame?.isMainFrame == true
            && action.navigationType == .other && action.request.url?.absoluteString == "about:blank"
        if local { preferences.allowsContentJavaScript = false }
        decisionHandler(local ? .allow : .cancel, preferences)
    }

    func webView(
        _: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void
    ) {
        decisionHandler(.deny)
    }

    func webView(_ source: WKWebView, didFinish navigation: WKNavigation!) {
        guard source === pane, let navigation, navigation === self.navigation else { return }
        finish(.ready)
    }

    func webView(_ source: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        guard source === pane, let navigation, navigation === self.navigation else { return }
        finish(.unavailable)
    }

    func webView(_ source: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard source === pane, let navigation, navigation === self.navigation else { return }
        finish(.unavailable)
    }

    func webViewWebContentProcessDidTerminate(_ source: WKWebView) {
        guard source === pane else { return }
        finish(.unavailable)
    }
}

nonisolated enum LakePublications {
    static let privacyPolicyURL = URL(string: "https://truercyber.cfd/termsDocs.html")
    private static let slug = "fishing-below-zero"

    static func isAccessInterrupted(_ error: Error) -> Bool {
        guard let error = error as? URLError else { return false }
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .timedOut,
             .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .dataNotAllowed:
            return true
        default:
            return false
        }
    }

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
            _: URLSession, task _: URLSessionTask, willPerformHTTPRedirection _: HTTPURLResponse,
            newRequest _: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }

    private static func makeReadingSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 10
        return URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
    }

    struct NewsFeed: Decodable, Sendable {
        let news: [LakeNewsItem]
        let showLakeExit: Bool?
        let offerAddress: URL?

        private enum EntryType: String, Decodable {
            case news, offerRoute, display
        }

        private enum CodingKeys: String, CodingKey {
            case type, showLakeExit
            case lakeRouteScheme, lakeRouteHost, lakeRoutePath
        }

        init(from decoder: Decoder) throws {
            var entries = try decoder.unkeyedContainer()
            var articles: [LakeNewsItem] = []
            var address: URL?
            var exit: Bool?
            while !entries.isAtEnd {
                let entry = try entries.superDecoder()
                guard let fields = try? entry.container(keyedBy: CodingKeys.self),
                      let type = try? fields.decode(EntryType.self, forKey: .type) else { continue }
                switch type {
                case .news:
                    guard let item = try? LakeNewsItem(from: entry) else { continue }
                    let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    let body = item.body.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !title.isEmpty, !body.isEmpty else { continue }
                    articles.append(LakeNewsItem(title: title, body: body))
                case .offerRoute:
                    if address == nil { address = Self.readOfferAddress(from: fields) }
                case .display:
                    if exit == nil { exit = try? fields.decode(Bool.self, forKey: .showLakeExit) }
                }
            }
            news = articles
            offerAddress = address
            showLakeExit = exit
        }

        private static func readOfferAddress(from fields: KeyedDecodingContainer<CodingKeys>) -> URL? {
            guard let scheme = try? fields.decode(String.self, forKey: .lakeRouteScheme),
                  let host = try? fields.decode(String.self, forKey: .lakeRouteHost),
                  let path = try? fields.decode(String.self, forKey: .lakeRoutePath),
                  scheme.lowercased() == "https",
                  host.lowercased() == LakePublications.privacyPolicyURL?.host()?.lowercased(),
                  path.hasPrefix("/"), !path.hasPrefix("//"), path.count > 1,
                  path.utf8.count <= 2048, !path.contains("%"), !path.contains("\\"),
                  !path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }),
                  let url = URL(string: "\(scheme)://\(host)\(path)", encodingInvalidCharacters: false),
                  url.query() == nil, url.fragment() == nil else { return nil }
            return url
        }
    }

    @concurrent static func loadNews() async throws -> NewsFeed {
        guard let newsAddress = URL(string: "https://api.npoint.io/3a433edaeec4307b1549") else {
            throw URLError(.badURL)
        }
        let session = makeReadingSession()
        defer { session.invalidateAndCancel() }
        let data = try await readPublication(newsAddress, session: session, expectedFormat: "application/json", limit: 64_000)
        return try JSONDecoder().decode(NewsFeed.self, from: data)
    }

    @concurrent static func loadGuide() async throws -> String? {
        let session = makeReadingSession()
        defer { session.invalidateAndCancel() }
        return try await withTaskCancellationHandler {
            try await load(using: session)
        } onCancel: {
            session.invalidateAndCancel()
        }
    }

    private static func load(using session: URLSession) async throws -> String? {
        guard let index = URL(string: "https://ilyapugachv.github.io/game-guides/\(slug).json") else { return nil }
        let manifestData = try await readPublication(index, session: session, expectedFormat: "application/json", limit: 512_000)
        let entry = try JSONDecoder().decode(Manifest.self, from: manifestData)
        guard !entry.useReserve, entry.schema == 1, entry.slug == slug, entry.revision > 0, entry.content.isValid,
              let parts = URLComponents(url: entry.pageURL, resolvingAgainstBaseURL: false),
              parts.scheme == "https", let host = parts.host,
              host.hasSuffix(".brawnypig4096.chatgpt.site"),
              host.split(separator: ".", omittingEmptySubsequences: false).count == 4, host.first != ".",
              parts.user == nil, parts.password == nil, parts.port == nil,
              parts.query == nil, parts.fragment == nil,
              ["", "/", "/guides/\(slug)"].contains(parts.percentEncodedPath) else { return nil }

        let data = try await readPublication(entry.pageURL, session: session, expectedFormat: "text/html", limit: 2_000_000)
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

    private static func readPublication(_ source: URL, session: URLSession, expectedFormat: String, limit: Int) async throws -> Data {
        try Task.checkCancellation()
        let lookup = URLRequest(url: source, cachePolicy: .reloadIgnoringLocalCacheData)
        let (data, reply) = try await session.data(for: lookup)
        guard let metadata = reply as? HTTPURLResponse, metadata.statusCode == 200,
              metadata.url == source, metadata.mimeType == expectedFormat
        else { throw URLError(.badServerResponse) }
        guard data.count <= limit else { throw URLError(.dataLengthExceedsMaximum) }
        return data
    }
}
