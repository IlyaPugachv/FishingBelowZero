import Foundation
import SwiftUI
import UIKit
import WebKit

nonisolated struct ArrivalPayload: Sendable {
    let archive: LakeArchive

    static func prepare(resetInvalid: Bool) throws -> ArrivalPayload {
        let archive = try LakeArchive.prepare(resetInvalid: resetInvalid)
        try LakeArtwork.checkFiles(in: archive.catalog)
        return ArrivalPayload(archive: archive)
    }

    @MainActor static func read(resetInvalid: Bool = false) async -> Result<ArrivalPayload, LakeFailure> {
        let operation = Task.detached(priority: .userInitiated) {
            try ArrivalPayload.prepare(resetInvalid: resetInvalid)
        }
        do {
            let payload = try await withTaskCancellationHandler {
                try await operation.value
            } onCancel: {
                operation.cancel()
            }
            let catalog = payload.archive.catalog
            for key in catalog.interfaceArt + catalog.buttonArt {
                guard UIImage(named: key) != nil else { return .failure(.noScenes) }
            }
            return .success(payload)
        } catch let failure as LakeFailure {
            return .failure(failure)
        } catch {
            return .failure(.noScenes)
        }
    }

    @MainActor func present(in game: LakeGame) {
        LakeImageCache.install(archive.catalog.atlasOrder)
        game.enter(archive)
    }
}

struct ArrivalView: View {
    @Environment(LakeGame.self) private var game
    @State private var preparationResult: Result<ArrivalPayload, LakeFailure>?
    @State private var elapsed: TimeInterval = 0
    @State private var exitTime: TimeInterval = 3.8

    var body: some View {
        LoadingArt(elapsed: elapsed, gentle: game.gentle, ready: preparationResult != nil)
            .ignoresSafeArea()
            .task {
                game.prepareArrival()
                let next = await ArrivalPayload.read()
                if !Task.isCancelled && preparationResult == nil {
                    exitTime = min(5.99, max(3.8, elapsed + 0.45))
                    preparationResult = next
                }
            }
            .task(id: game.active) {
                guard game.active else { return }
                let offset = elapsed
                let zero = ProcessInfo.processInfo.systemUptime
                while !Task.isCancelled && game.active {
                    let seconds = offset + ProcessInfo.processInfo.systemUptime - zero
                    elapsed = min(seconds, 5.99)
                    if preparationResult == nil && seconds >= 5.99 {
                        preparationResult = .failure(.late)
                    }
                    if let preparationResult {
                        let minimum: TimeInterval
                        switch preparationResult {
                        case .success: minimum = exitTime
                        case .failure: minimum = 2.51
                        }
                        let expired = game.launchDeadline.map { ContinuousClock().now >= $0 } ?? false
                        if seconds >= minimum || expired, game.finishArrivalIfReady(preparationResult) { return }
                    }
                    do {
                        try await Task.sleep(for: .milliseconds(game.gentle ? 30 : 16))
                    } catch { return }
                }
            }
    }
}

struct ArrivalRecovery: View {
    @Environment(LakeGame.self) private var game
    let problem: LakeFailure
    @State private var reading = false
    @State private var attempts = 0
    @State private var confirmingReset = false
    @State private var resetInvalid = false

    var body: some View {
        ZStack {
            PolarBackdrop()
            GeometryReader { area in
                ScrollView {
                    VStack(spacing: 18) {
                        Image("iceMark")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 84)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                            .accessibilityHidden(true)
                        Text(problem.message)
                            .multilineTextAlignment(.center)
                            .lakeHeading(.title2)
                            .accessibilityAddTraits(.isHeader)
                        if problem == .badProgress {
                            Text("Your journal has not been changed.")
                                .foregroundStyle(Color.frost)
                                .font(.body)
                        }
                        Button {
                            guard !reading, !confirmingReset, game.arrival == .recovery(problem) else { return }
                            game.cue(.tap)
                            resetInvalid = false
                            reading = true
                            attempts += 1
                        } label: {
                            HStack(spacing: 10) {
                                if reading {
                                    ProgressView()
                                        .tint(Color.deepIce)
                                }
                                Text(reading ? "Opening…" : "Try Again")
                                    .font(.lake(.headline, weight: .heavy))
                            }
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(LinearGradient.catchGold, in: RoundedRectangle(cornerRadius: 16))
                            .foregroundStyle(Color.deepIce)
                        }
                        .buttonStyle(LakePressStyle())
                        .disabled(reading)
                        .padding(.top, 8)
                        if problem == .badProgress {
                            Button("Reset Progress", role: .destructive) {
                                guard !reading, !confirmingReset, game.arrival == .recovery(problem) else { return }
                                game.cue(.warning)
                                confirmingReset = true
                            }
                            .font(.lake(.body))
                            .foregroundStyle(Color.salmon)
                            .frame(minHeight: 44)
                            .disabled(reading)
                            .buttonStyle(LakePressStyle())
                        }
                    }
                    .padding(28)
                    .frame(minHeight: area.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .alert("Reset progress?", isPresented: $confirmingReset) {
            Button("Cancel", role: .cancel) { game.cue(.tap) }
            Button("Reset Progress", role: .destructive) {
                guard !reading, game.arrival == .recovery(problem) else { return }
                game.cue(.tap)
                resetInvalid = true
                reading = true
                attempts += 1
            }
        } message: {
            Text("This replaces the unreadable journal and clears all attempts, records, postcards and badges. This cannot be undone.")
        }
        .task(id: attempts) {
            guard attempts > 0, reading, game.arrival == .recovery(problem) else { return }
            let preparationResult = await ArrivalPayload.read(resetInvalid: resetInvalid)
            guard !Task.isCancelled, game.arrival == .recovery(problem) else { return }
            reading = false
            game.finishRecovery(preparationResult)
        }
        .animation(.easeInOut(duration: 0.18), value: reading)
    }
}

extension LakePageSurface {
    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, UIGestureRecognizerDelegate {
        private weak var pane: WKWebView?
        private var popup: WKWebView?
        private var destination: URL?
        private var guide: FieldGuideReader?
        private var preparation: WKNavigation?
        private var isUserAgentReady = false
        private var awaitingFirstPage = false
        private let game: LakeGame
        private let onInterruption: (PageInterruption?) -> Void
        private let onOfferFailure: (Bool) -> Void
        private let onGuideState: (FieldGuideReader.State) -> Void

        private final class PageLoad {
            var navigation: WKNavigation?
            var nextRetryLink: URL?
            var currentRetryLink: URL?
            var generation = 0
            var interruption: PageInterruption?
            var hasError = false
            var failedCurrentNavigation = false
        }

        private var mainLoad = PageLoad()
        private var popupLoad = PageLoad()

        init(game: LakeGame, onInterruption: @escaping (PageInterruption?) -> Void,
             onOfferFailure: @escaping (Bool) -> Void,
             onGuideState: @escaping (FieldGuideReader.State) -> Void) {
            self.game = game
            self.onInterruption = onInterruption
            self.onOfferFailure = onOfferFailure
            self.onGuideState = onGuideState
        }

        func attach(_ pane: WKWebView, page: LakePage, offline: Bool) {
            self.pane = pane
            update(page: page, offline: offline)
        }

        private func openOffer(_ link: URL, in pane: WKWebView) {
            if let guide {
                guide.stop()
                self.guide = nil
                pane.scrollView.contentInsetAdjustmentBehavior = .automatic
                pane.isOpaque = true
                pane.backgroundColor = nil
                pane.underPageBackgroundColor = nil
            }
            destination = link
            pane.navigationDelegate = self
            pane.uiDelegate = self
            pane.allowsLinkPreview = true
            pane.allowsBackForwardNavigationGestures = true
            awaitingFirstPage = true
            preparation = URL(string: "about:blank").flatMap { pane.load(URLRequest(url: $0)) }
            if preparation == nil {
                Task { [weak self] in self?.finishUserAgentPreparation(base: nil) }
            }
        }

        func update(page: LakePage, offline: Bool) {
            switch page {
            case .fieldGuide:
                if guide == nil {
                    openGuide(offline: offline)
                } else {
                    guide?.updateConnection(offline: offline)
                }
            case .offer(let link):
                if destination != link, let pane {
                    openOffer(link, in: pane)
                }
                if offline && awaitingFirstPage {
                    Task { [weak self] in
                        guard let self, self.game.signalLost else { return }
                        self.failInitialLoad()
                    }
                }
            }
        }

        private func openGuide(offline: Bool) {
            guard let pane else { return }
            stopOffer()
            let reader = FieldGuideReader(onState: onGuideState)
            guide = reader
            reader.open(in: pane, offline: offline)
        }

        private func stopOffer() {
            awaitingFirstPage = false
            isUserAgentReady = false
            destination = nil
            preparation = nil
            mainLoad = PageLoad()
            removePopup()
            pane?.navigationDelegate = nil
            pane?.uiDelegate = nil
            pane?.stopLoading()
        }

        func detach() {
            guide?.stop()
            guide = nil
            stopOffer()
            pane = nil
        }

        func isOfferPage(_ source: WKWebView) -> Bool {
            guard let destination, game.arrival == .page(.offer(destination)) else { return false }
            return source === pane || source === popup
        }

        func webView(_ sourcePage: WKWebView, didCommit navigation: WKNavigation!) {
            acceptFirstPage(sourcePage, navigation: navigation)
        }

        private func acceptFirstPage(_ sourcePage: WKWebView, navigation: WKNavigation?) {
            guard awaitingFirstPage, sourcePage === pane, isUserAgentReady,
                  let navigation, navigation !== preparation, navigation === mainLoad.navigation,
                  let scheme = sourcePage.url?.scheme?.lowercased(), scheme == "https" || scheme == "http" else { return }
            awaitingFirstPage = false
        }

        func webView(_ sourcePage: WKWebView, didFinish navigation: WKNavigation!) {
            guard isOfferPage(sourcePage) else { return }
            let load = sourcePage === pane ? mainLoad : popupLoad
            if load.hasError, !load.failedCurrentNavigation, let navigation, navigation === load.navigation,
               let scheme = sourcePage.url?.scheme?.lowercased(), scheme == "https" || scheme == "http" {
                load.hasError = false
                if sourcePage === (popup ?? pane) { onOfferFailure(false) }
            }
            guard sourcePage === pane else { return }
            guard let preparation, navigation === preparation else {
                acceptFirstPage(sourcePage, navigation: navigation)
                return
            }
            guard awaitingFirstPage, !isUserAgentReady else { return }
            sourcePage.evaluateJavaScript("navigator.userAgent") { [weak self] result, error in
                guard self?.preparation === preparation else { return }
                self?.finishUserAgentPreparation(base: error == nil ? result as? String : nil)
            }
        }

        private func finishUserAgentPreparation(base: String?) {
            guard awaitingFirstPage, !isUserAgentReady, let pane else { return }
            isUserAgentReady = true
            if let base, !base.isEmpty {
                pane.customUserAgent = Self.safariUserAgent(from: base)
            }
            loadDestinationIfReady()
        }

        private static func safariUserAgent(from base: String) -> String {
            guard !base.contains("Version/") else { return base }
            var version = "\(ProcessInfo.processInfo.operatingSystemVersion.majorVersion).0"
            if let match = base.range(of: #"OS (\d+)_(\d+)"#, options: .regularExpression) {
                version = base[match].dropFirst(3).replacingOccurrences(of: "_", with: ".")
            }
            var agent = base
            let insertion = agent.range(of: " Mobile/")?.lowerBound ?? agent.endIndex
            agent.insert(contentsOf: " Version/\(version)", at: insertion)
            if !agent.contains("Safari/") { agent += " Safari/604.1" }
            return agent
        }

        private func loadDestinationIfReady() {
            guard awaitingFirstPage, isUserAgentReady, let pane, let destination, isOfferPage(pane) else { return }
            guard !game.signalLost else {
                failInitialLoad()
                return
            }
            mainLoad.navigation = pane.load(URLRequest(url: destination))
            if mainLoad.navigation == nil { failInitialLoad() }
        }

        private func failInitialLoad() {
            guard awaitingFirstPage, let destination else { return }
            awaitingFirstPage = false
            game.showGuideAfterFailure(of: destination)
        }

        private func markOfferFailure(in sourcePage: WKWebView) {
            let load = sourcePage === pane ? mainLoad : popupLoad
            load.hasError = true
            load.failedCurrentNavigation = true
            if sourcePage === (popup ?? pane) { onOfferFailure(true) }
        }

        func webView(_ sourcePage: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            guard isOfferPage(sourcePage) else { return }
            let load = sourcePage === pane ? mainLoad : popupLoad
            load.navigation = navigation
            load.failedCurrentNavigation = false
            load.currentRetryLink = load.nextRetryLink
            load.nextRetryLink = nil
            load.generation = game.signalRestorations
            load.interruption = nil
            if sourcePage === (popup ?? pane) { onInterruption(nil) }
        }

        func webView(
            _ sourcePage: WKWebView,
            decidePolicyFor pageReply: WKNavigationResponse,
            decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void
        ) {
            guard isOfferPage(sourcePage) else {
                decisionHandler(.cancel)
                return
            }
            guard pageReply.isForMainFrame,
                  let response = pageReply.response as? HTTPURLResponse else {
                decisionHandler(.allow)
                return
            }
            let status = response.statusCode
            if pageReply.canShowMIMEType && status < 400 && status != 204 && status != 205 {
                decisionHandler(.allow)
                return
            }
            guard awaitingFirstPage, sourcePage === pane else {
                markOfferFailure(in: sourcePage)
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
            failInitialLoad()
        }

        func webView(
            _ sourcePage: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            preferences: WKWebpagePreferences,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy, WKWebpagePreferences) -> Void
        ) {
            guard isOfferPage(sourcePage) else {
                decisionHandler(.cancel, preferences)
                return
            }
            guard let anchor = navigationAction.request.url else {
                decisionHandler(.allow, preferences)
                return
            }
            if sourcePage === pane, navigationAction.targetFrame?.isMainFrame == true,
               navigationAction.navigationType == .backForward, anchor.absoluteString == "about:blank" {
                decisionHandler(.cancel, preferences)
                return
            }
            if handlesExternally(anchor, from: sourcePage) {
                decisionHandler(.cancel, preferences)
                if sourcePage === pane, navigationAction.targetFrame?.isMainFrame == true {
                    failInitialLoad()
                }
                return
            }

            if navigationAction.targetFrame?.isMainFrame == true {
                preferences.allowsContentJavaScript = true
                let load = sourcePage === pane ? mainLoad : popupLoad
                let type = navigationAction.navigationType
                let pageAction = navigationAction.request
                let safeToRetry = pageAction.httpMethod == "GET" && pageAction.httpBody == nil && pageAction.httpBodyStream == nil
                    && type != .formSubmitted && type != .formResubmitted
                    && anchor.scheme?.lowercased() == "https" && anchor.user == nil && anchor.password == nil
                load.nextRetryLink = safeToRetry ? anchor : nil
            }
            decisionHandler(.allow, preferences)
        }

        func webView(
            _ sourcePage: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard navigationAction.targetFrame == nil, let pane, isOfferPage(sourcePage) else { return nil }

            if let anchor = navigationAction.request.url, handlesExternally(anchor, from: sourcePage) {
                return nil
            }

            let popup = WKWebView(frame: pane.bounds, configuration: configuration)
            popup.navigationDelegate = self
            popup.uiDelegate = self
            popup.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            popup.backgroundColor = sourcePage.backgroundColor
            popup.isOpaque = sourcePage.isOpaque
            popup.allowsLinkPreview = true
            popup.scrollView.bounces = true
            popup.scrollView.isScrollEnabled = true
            popup.allowsBackForwardNavigationGestures = false
            popup.customUserAgent = nil
            installPopupCloseGesture(on: popup)

            removePopup()
            onInterruption(nil)
            onOfferFailure(false)
            pane.addSubview(popup)
            self.popup = popup

            return popup
        }

        func webViewDidClose(_ sourcePage: WKWebView) {
            guard sourcePage === popup else { return }
            closePopup()
        }

        func webView(
            _ sourcePage: WKWebView,
            requestMediaCapturePermissionFor origin: WKSecurityOrigin,
            initiatedByFrame frame: WKFrameInfo,
            type: WKMediaCaptureType,
            decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void
        ) {
            let camera = isOfferPage(sourcePage) && type == .camera && frame.isMainFrame && origin.protocol == "https"
            decisionHandler(camera ? .prompt : .deny)
        }

        func webView(_ sourcePage: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handleFailure(sourcePage, navigation: navigation, error: error)
        }

        func webView(_ sourcePage: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handleFailure(sourcePage, navigation: navigation, error: error)
        }

        private func handleFailure(_ sourcePage: WKWebView, navigation: WKNavigation?, error: Error) {
            guard isOfferPage(sourcePage) else { return }
            if let preparation, navigation === preparation {
                finishUserAgentPreparation(base: nil)
                return
            }
            let load = sourcePage === pane ? mainLoad : popupLoad
            guard let navigation, navigation === load.navigation else { return }
            if (error as? URLError)?.code == .cancelled {
                guard sourcePage === pane, awaitingFirstPage else { return }
                Task { [weak self, weak sourcePage] in
                    guard let self, let sourcePage, self.isOfferPage(sourcePage),
                          self.mainLoad.navigation === navigation, !sourcePage.isLoading else { return }
                    self.failInitialLoad()
                }
                return
            }
            if sourcePage === pane, awaitingFirstPage {
                failInitialLoad()
                return
            }
            markOfferFailure(in: sourcePage)
            guard load.interruption == nil, LakePublications.isAccessInterrupted(error) else { return }

            var retry: (() -> Bool)?
            if let retryLink = load.currentRetryLink, (error as? URLError)?.failingURL == retryLink {
                retry = { [weak self, weak sourcePage, weak load] in
                    guard let self, let sourcePage, let load, self.isOfferPage(sourcePage),
                          sourcePage === (self.popup ?? self.pane),
                          load.navigation === navigation, load.interruption != nil,
                          !sourcePage.isLoading, let next = sourcePage.load(URLRequest(url: retryLink)) else { return false }
                    load.navigation = next
                    load.interruption = nil
                    return true
                }
            }
            load.interruption = PageInterruption(generation: load.generation, retry: retry)
            if sourcePage === (popup ?? pane) { onInterruption(load.interruption) }
        }

        func webViewWebContentProcessDidTerminate(_ sourcePage: WKWebView) {
            guard isOfferPage(sourcePage) else { return }
            guard sourcePage === pane, awaitingFirstPage else {
                markOfferFailure(in: sourcePage)
                return
            }
            if isUserAgentReady {
                failInitialLoad()
            } else {
                finishUserAgentPreparation(base: nil)
            }
        }

        private func installPopupCloseGesture(on surface: WKWebView) {
            let gesture = UIScreenEdgePanGestureRecognizer(
                target: self,
                action: #selector(handlePopupCloseGesture(_:))
            )
            gesture.edges = .left
            gesture.cancelsTouchesInView = false
            gesture.delegate = self
            surface.addGestureRecognizer(gesture)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let surface = gestureRecognizer.view as? WKWebView else {
                return false
            }

            return surface === popup
        }

        @objc private func handlePopupCloseGesture(_ gesture: UIScreenEdgePanGestureRecognizer) {
            guard let surface = gesture.view as? WKWebView,
                  surface === popup else {
                return
            }

            let translationX = max(0, gesture.translation(in: surface).x)
            let width = max(surface.bounds.width, 1)

            switch gesture.state {
            case .began, .changed:
                let progress = min(translationX / width, 1)
                surface.transform = CGAffineTransform(
                    translationX: min(translationX, width),
                    y: 0
                )
                surface.layer.shadowColor = UIColor.black.cgColor
                surface.layer.shadowOpacity = Float(0.18 * (1 - progress))
                surface.layer.shadowRadius = 10
                surface.layer.shadowOffset = CGSize(width: -4, height: 0)

            case .ended:
                let velocityX = gesture.velocity(in: surface).x
                let shouldTrigger = translationX > width * 0.25 || velocityX > 500

                if shouldTrigger, surface.canGoBack {
                    restorePopupPosition(surface)
                    surface.goBack()
                } else if shouldTrigger {
                    let remaining = max(width - translationX, 0)
                    let duration = min(
                        max(TimeInterval(remaining / max(velocityX, 900)), 0.12),
                        0.28
                    )

                    UIView.animate(
                        withDuration: duration,
                        delay: 0,
                        options: [.curveEaseOut, .allowUserInteraction]
                    ) {
                        surface.transform = CGAffineTransform(translationX: width, y: 0)
                    } completion: { [weak self, weak surface] _ in
                        guard let self,
                              let surface,
                              surface === self.popup else {
                            return
                        }

                        self.closePopup()
                    }
                } else {
                    restorePopupPosition(surface)
                }

            case .cancelled, .failed:
                restorePopupPosition(surface)

            default:
                break
            }
        }

        private func restorePopupPosition(_ surface: WKWebView) {
            UIView.animate(
                withDuration: 0.2,
                delay: 0,
                options: [.curveEaseOut, .allowUserInteraction]
            ) {
                surface.transform = .identity
            } completion: { _ in
                surface.layer.shadowOpacity = 0
            }
        }

        private func closePopup() {
            guard popup != nil else { return }
            removePopup()
            onInterruption(mainLoad.interruption)
            onOfferFailure(mainLoad.hasError)
            if mainLoad.interruption == nil { recoverMainIfBlank() }
        }

        private func removePopup() {
            popup?.navigationDelegate = nil
            popup?.uiDelegate = nil
            popup?.stopLoading()
            popup?.removeFromSuperview()
            popup = nil
            popupLoad = PageLoad()
        }

        private func recoverMainIfBlank() {
            guard let pane, !pane.isLoading, !awaitingFirstPage else { return }
            let current = pane.url?.absoluteString ?? ""
            let isBlank = current.isEmpty || current == "about:blank"
            guard isBlank, let destination else { return }
            pane.load(URLRequest(url: destination))
        }
    }
}

extension LakePageSurface.Coordinator {
    private static func topController(from pane: WKWebView) -> UIViewController? {
        var root = pane.window?.rootViewController
        if root == nil {
            root = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }
                .first { $0.isKeyWindow }?
                .rootViewController
        }
        var top = root
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    @objc func webView(
        _ sourcePage: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame _: WKFrameInfo,
        completionHandler: @escaping @MainActor () -> Void
    ) {
        guard isOfferPage(sourcePage), let controller = Self.topController(from: sourcePage) else {
            completionHandler()
            return
        }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        controller.present(alert, animated: true)
    }

    @objc func webView(
        _ sourcePage: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame _: WKFrameInfo,
        completionHandler: @escaping @MainActor (Bool) -> Void
    ) {
        guard isOfferPage(sourcePage), let controller = Self.topController(from: sourcePage) else {
            completionHandler(false)
            return
        }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        controller.present(alert, animated: true)
    }

    @objc func webView(
        _ sourcePage: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame _: WKFrameInfo,
        completionHandler: @escaping @MainActor (String?) -> Void
    ) {
        guard isOfferPage(sourcePage), let controller = Self.topController(from: sourcePage) else {
            completionHandler(nil)
            return
        }
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak alert] _ in
            completionHandler(alert?.textFields?.first?.text)
        })
        controller.present(alert, animated: true)
    }
}
