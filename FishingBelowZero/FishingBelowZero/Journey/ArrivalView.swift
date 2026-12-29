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
    @State private var response: Result<ArrivalPayload, LakeFailure>?
    @State private var elapsed: TimeInterval = 0
    @State private var exitTime: TimeInterval = 3.8

    var body: some View {
        LoadingArt(elapsed: elapsed, gentle: game.gentle, ready: response != nil)
            .ignoresSafeArea()
            .task {
                _ = game.prepareArrival()
                let next = await ArrivalPayload.read()
                if !Task.isCancelled && response == nil {
                    exitTime = min(5.99, max(3.8, elapsed + 0.45))
                    response = next
                }
            }
            .task(id: game.active) {
                guard game.active else { return }
                let offset = elapsed
                let zero = ProcessInfo.processInfo.systemUptime
                while !Task.isCancelled && game.active {
                    let seconds = offset + ProcessInfo.processInfo.systemUptime - zero
                    elapsed = min(seconds, 5.99)
                    if response == nil && seconds >= 5.99 {
                        response = .failure(.late)
                    }
                    if let response {
                        let minimum: TimeInterval
                        switch response {
                        case .success: minimum = exitTime
                        case .failure: minimum = 2.51
                        }
                        if seconds >= minimum {
                            let destination = await game.prepareArrival().value
                            guard !Task.isCancelled, game.active else { return }
                            game.finishArrival(response, offer: destination)
                            return
                        }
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
                            guard !reading else { return }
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
                game.cue(.tap)
                resetInvalid = true
                reading = true
                attempts += 1
            }
        } message: {
            Text("This replaces the unreadable journal and clears all attempts, records, postcards and badges. This cannot be undone.")
        }
        .task(id: attempts) {
            guard attempts > 0 else { return }
            let response = await ArrivalPayload.read(resetInvalid: resetInvalid)
            guard !Task.isCancelled else { return }
            reading = false
            switch response {
            case .success(let payload):
                game.retrySucceeded(payload)
            case .failure(let reason):
                game.launchFailure(reason)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: reading)
    }
}

// MARK: - Offer browser lifecycle

extension LakeOfferBrowser {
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
        private let onInitialFailure: () -> Void

        init(onInitialFailure: @escaping () -> Void) {
            self.onInitialFailure = onInitialFailure
        }

        func attach(_ pane: WKWebView, destination: URL) {
            self.pane = pane
            self.destination = destination
            pane.navigationDelegate = self
            pane.uiDelegate = self
            preparation = URL(string: "about:blank").flatMap { pane.load(URLRequest(url: $0)) }
            if preparation == nil { finishUserAgentPreparation(base: nil) }
        }

        func detach() {
            finishFirstPage(failed: false)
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

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard webView === pane else { return }
            guard let preparation, navigation === preparation else {
                finishFirstPage(failed: false)
                return
            }
            guard !isUserAgentReady else { return }
            webView.evaluateJavaScript("navigator.userAgent") { [weak self] result, error in
                self?.finishUserAgentPreparation(base: error == nil ? result as? String : nil)
            }
        }

        private func finishUserAgentPreparation(base: String?) {
            guard !isUserAgentReady, let pane else { return }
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
            lastDestination = destination
            firstPageTimeout?.cancel()
            awaitingFirstPage = true
            firstPageTimeout = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(15)) }
                catch { return }
                self?.finishFirstPage(failed: true)
            }
            if pane.load(URLRequest(url: destination)) == nil {
                finishFirstPage(failed: true)
            }
        }

        private func finishFirstPage(failed: Bool) {
            guard awaitingFirstPage else { return }
            awaitingFirstPage = false
            firstPageTimeout?.cancel()
            firstPageTimeout = nil
            if failed { onInitialFailure() }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            guard webView === pane, awaitingFirstPage, firstPageTimeout == nil else { return }
            finishFirstPage(failed: false)
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            guard webView === pane, navigation !== preparation else { return }
            firstPageTimeout?.cancel()
            firstPageTimeout = nil
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void
        ) {
            guard awaitingFirstPage, webView === pane, navigationResponse.isForMainFrame,
                  let response = navigationResponse.response as? HTTPURLResponse,
                  response.statusCode >= 400 || [204, 205].contains(response.statusCode) else {
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
            finishFirstPage(failed: true)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
        ) {
            guard let anchor = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            if handlesExternally(anchor) {
                decisionHandler(.cancel)
                return
            }

            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard navigationAction.targetFrame == nil, let pane else { return nil }

            if let anchor = navigationAction.request.url, handlesExternally(anchor) {
                return nil
            }

            let popup = WKWebView(frame: pane.bounds, configuration: configuration)
            popup.navigationDelegate = self
            popup.uiDelegate = self
            popup.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            popup.backgroundColor = webView.backgroundColor
            popup.isOpaque = webView.isOpaque
            popup.allowsLinkPreview = true
            popup.scrollView.bounces = true
            popup.scrollView.isScrollEnabled = true
            popup.allowsBackForwardNavigationGestures = false
            popup.customUserAgent = nil
            installPopupCloseGesture(on: popup)

            removePopup()
            pane.addSubview(popup)
            self.popup = popup
            installCloseButton(on: pane)

            return popup
        }

        func webViewDidClose(_ webView: WKWebView) {
            guard webView === popup else { return }
            closePopup()
        }

        func webView(
            _ webView: WKWebView,
            requestMediaCapturePermissionFor origin: WKSecurityOrigin,
            initiatedByFrame frame: WKFrameInfo,
            type: WKMediaCaptureType,
            decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void
        ) {
            let camera = type == .camera && frame.isMainFrame && origin.protocol == "https"
            decisionHandler(camera ? .prompt : .deny)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handleFailure(webView, navigation: navigation, error: error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handleFailure(webView, navigation: navigation, error: error)
        }

        private func handleFailure(_ webView: WKWebView, navigation: WKNavigation?, error: Error) {
            guard webView === pane else { return }
            if let preparation, navigation === preparation {
                finishUserAgentPreparation(base: nil)
                return
            }
            guard (error as NSError).code != NSURLErrorCancelled else { return }
            finishFirstPage(failed: true)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            guard webView === pane else { return }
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
            removePopup()
            recoverMainIfBlank()
        }

        private func removePopup() {
            popupCloseButton?.removeFromSuperview()
            popupCloseButton = nil
            popup?.navigationDelegate = nil
            popup?.uiDelegate = nil
            popup?.stopLoading()
            popup?.removeFromSuperview()
            popup = nil
        }

        private func recoverMainIfBlank() {
            guard let pane else { return }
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

// MARK: - JavaScript dialogs

extension LakeOfferBrowser.Coordinator {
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
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame _: WKFrameInfo,
        completionHandler: @escaping @MainActor () -> Void
    ) {
        guard let controller = Self.topController(from: webView) else {
            completionHandler()
            return
        }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        controller.present(alert, animated: true)
    }

    @objc func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame _: WKFrameInfo,
        completionHandler: @escaping @MainActor (Bool) -> Void
    ) {
        guard let controller = Self.topController(from: webView) else {
            completionHandler(false)
            return
        }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        controller.present(alert, animated: true)
    }

    @objc func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame _: WKFrameInfo,
        completionHandler: @escaping @MainActor (String?) -> Void
    ) {
        guard let controller = Self.topController(from: webView) else {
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
