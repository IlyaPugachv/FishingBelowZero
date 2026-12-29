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

extension LakeOfferPage {
    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, UIGestureRecognizerDelegate {
        private weak var pane: WKWebView?
        private var popup: WKWebView?
        private weak var popupCloseButton: UIButton?
        private var destination: URL?
        private var lastDestination: URL?
        private var preparation: WKNavigation?
        private var isUserAgentReady = false
        private var awaitingFirstPage = false
        private var firstPageTimeout: Task<Void, Never>?
        private let game: LakeGame
        private let onInterruption: (PageInterruption?) -> Void
        private let onInitialFailure: () -> Void

        private final class PageLoad {
            var navigation: WKNavigation?
            var nextRetryLink: URL?
            var currentRetryLink: URL?
            var generation = 0
            var interruption: PageInterruption?
        }

        private let mainLoad = PageLoad()
        private var popupLoad = PageLoad()

        init(game: LakeGame, onInterruption: @escaping (PageInterruption?) -> Void,
             onInitialFailure: @escaping () -> Void) {
            self.game = game
            self.onInterruption = onInterruption
            self.onInitialFailure = onInitialFailure
        }

        func attach(_ pane: WKWebView, destination: URL) {
            self.pane = pane
            self.destination = destination
            pane.navigationDelegate = self
            pane.uiDelegate = self
            awaitingFirstPage = true
            firstPageTimeout = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(8)) }
                catch { return }
                guard !Task.isCancelled else { return }
                self?.finishFirstPage(failed: true)
            }
            preparation = URL(string: "about:blank").flatMap { pane.load(URLRequest(url: $0)) }
            if preparation == nil { finishUserAgentPreparation(base: nil) }
        }

        func detach() {
            firstPageTimeout?.cancel()
            awaitingFirstPage = false
            preparation = nil
            removePopup()
            pane?.navigationDelegate = nil
            pane?.uiDelegate = nil
            pane?.stopLoading()
            pane = nil
        }

        func updateDestination(_ destination: URL) {
            self.destination = destination
            loadDestinationIfReady()
        }

        func webView(_ sourcePage: WKWebView, didCommit navigation: WKNavigation!) {
            acceptFirstPage(sourcePage, navigation: navigation)
        }

        private func acceptFirstPage(_ sourcePage: WKWebView, navigation: WKNavigation?) {
            guard awaitingFirstPage, sourcePage === pane, isUserAgentReady,
                  let navigation, navigation !== preparation, navigation === mainLoad.navigation,
                  let scheme = sourcePage.url?.scheme?.lowercased(), scheme == "https" || scheme == "http" else { return }
            finishFirstPage(failed: false)
        }

        func webView(_ sourcePage: WKWebView, didFinish navigation: WKNavigation!) {
            guard sourcePage === pane else { return }
            guard let preparation, navigation === preparation else {
                acceptFirstPage(sourcePage, navigation: navigation)
                return
            }
            guard awaitingFirstPage, !isUserAgentReady else { return }
            sourcePage.evaluateJavaScript("navigator.userAgent") { [weak self] result, error in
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
            guard isUserAgentReady, let pane, let destination, destination != lastDestination else { return }
            guard awaitingFirstPage, game.arrival == .offer(destination) else { return }
            guard !game.signalLost else {
                finishFirstPage(failed: true)
                return
            }
            lastDestination = destination
            mainLoad.navigation = pane.load(URLRequest(url: destination))
            if mainLoad.navigation == nil { finishFirstPage(failed: true) }
        }

        private func finishFirstPage(failed: Bool) {
            guard awaitingFirstPage else { return }
            awaitingFirstPage = false
            firstPageTimeout?.cancel()
            firstPageTimeout = nil
            if failed { onInitialFailure() }
        }

        func webView(_ sourcePage: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            guard sourcePage === pane || sourcePage === popup else { return }
            let load = sourcePage === pane ? mainLoad : popupLoad
            load.navigation = navigation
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
            guard awaitingFirstPage, sourcePage === pane, pageReply.isForMainFrame,
                  let metadata = pageReply.response as? HTTPURLResponse,
                  metadata.statusCode >= 400 || [204, 205].contains(metadata.statusCode) else {
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
            finishFirstPage(failed: true)
        }

        func webView(
            _ sourcePage: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
        ) {
            guard let anchor = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            guard sourcePage === pane || sourcePage === popup else {
                decisionHandler(.cancel)
                return
            }
            if handlesExternally(anchor) {
                decisionHandler(.cancel)
                return
            }

            if navigationAction.targetFrame?.isMainFrame == true {
                let load = sourcePage === pane ? mainLoad : popupLoad
                let type = navigationAction.navigationType
                let pageAction = navigationAction.request
                let safeToRetry = pageAction.httpMethod == "GET" && pageAction.httpBody == nil && pageAction.httpBodyStream == nil
                    && type != .formSubmitted && type != .formResubmitted
                    && anchor.scheme?.lowercased() == "https" && anchor.user == nil && anchor.password == nil
                load.nextRetryLink = safeToRetry ? anchor : nil
            }
            decisionHandler(.allow)
        }

        func webView(
            _ sourcePage: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard navigationAction.targetFrame == nil, let pane,
                  sourcePage === pane || sourcePage === popup else { return nil }

            if let anchor = navigationAction.request.url, handlesExternally(anchor) {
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
            pane.addSubview(popup)
            self.popup = popup
            installCloseButton(on: pane)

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
            let camera = type == .camera && frame.isMainFrame && origin.protocol == "https"
            decisionHandler(camera ? .prompt : .deny)
        }

        func webView(_ sourcePage: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handleFailure(sourcePage, navigation: navigation, error: error)
        }

        func webView(_ sourcePage: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handleFailure(sourcePage, navigation: navigation, error: error)
        }

        private func handleFailure(_ sourcePage: WKWebView, navigation: WKNavigation?, error: Error) {
            guard sourcePage === pane || sourcePage === popup else { return }
            if let preparation, navigation === preparation {
                finishUserAgentPreparation(base: nil)
                return
            }
            let load = sourcePage === pane ? mainLoad : popupLoad
            guard let navigation, navigation === load.navigation,
                  (error as NSError).code != NSURLErrorCancelled else { return }
            if sourcePage === pane, awaitingFirstPage {
                finishFirstPage(failed: true)
                return
            }
            guard load.interruption == nil, LakePublications.isAccessInterrupted(error) else { return }

            var retry: (() -> Bool)?
            if let retryLink = load.currentRetryLink, (error as? URLError)?.failingURL == retryLink {
                retry = { [weak self, weak sourcePage, weak load] in
                    guard let self, let sourcePage, let load, sourcePage === (self.popup ?? self.pane),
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
            guard sourcePage === pane else { return }
            if isUserAgentReady {
                finishFirstPage(failed: true)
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
            if mainLoad.interruption == nil { recoverMainIfBlank() }
        }

        private func removePopup() {
            popupCloseButton?.removeFromSuperview()
            popupCloseButton = nil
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

        @objc private func closePopupTapped() {
            closePopup()
        }

        private func installCloseButton(on host: UIView) {
            let button = UIButton(type: .system)
            button.setTitle("✕", for: .normal)
            button.accessibilityLabel = "Close window"
            button.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
            button.tintColor = .white
            button.backgroundColor = UIColor.black.withAlphaComponent(0.55)
            button.layer.cornerRadius = 18
            button.translatesAutoresizingMaskIntoConstraints = false
            button.addTarget(self, action: #selector(closePopupTapped), for: .touchUpInside)
            host.addSubview(button)
            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: 36),
                button.heightAnchor.constraint(equalToConstant: 36),
                button.topAnchor.constraint(equalTo: host.safeAreaLayoutGuide.topAnchor, constant: 10),
                button.trailingAnchor.constraint(equalTo: host.safeAreaLayoutGuide.trailingAnchor, constant: -14)
            ])
            popupCloseButton = button
        }
    }
}

extension LakeOfferPage.Coordinator {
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
        guard let controller = Self.topController(from: sourcePage) else {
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
        guard let controller = Self.topController(from: sourcePage) else {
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
        guard let controller = Self.topController(from: sourcePage) else {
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
