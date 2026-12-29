import Foundation
import SwiftUI
import UIKit
import WebKit

struct LakeOfferBrowser: UIViewRepresentable {
    let destination: URL
    let onInitialFailure: () -> Void

    static let cacheCleanup = Task { @MainActor in
        let caches: Set<String> = [
            WKWebsiteDataTypeDiskCache,
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeOfflineWebApplicationCache,
            WKWebsiteDataTypeFetchCache,
            WKWebsiteDataTypeServiceWorkerRegistrations
        ]
        await WKWebsiteDataStore.default().removeData(ofTypes: caches, modifiedSince: .distantPast)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onInitialFailure: onInitialFailure)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = WKUserContentController()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.websiteDataStore = CatchAttribution.allowed ? .default() : .nonPersistent()
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let pane = WKWebView(frame: .zero, configuration: configuration)
        pane.allowsLinkPreview = true
        pane.scrollView.bounces = true
        pane.scrollView.isScrollEnabled = true
        pane.allowsBackForwardNavigationGestures = true

        context.coordinator.attach(pane, destination: destination)
        return pane
    }

    func updateUIView(_ pane: WKWebView, context: Context) {}

    static func dismantleUIView(_ pane: WKWebView, coordinator: Coordinator) {
        coordinator.detach()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, UIGestureRecognizerDelegate {
        private weak var pane: WKWebView?
        private var popup: WKWebView?
        private weak var popupCloseButton: UIButton?
        private var destination: URL?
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
            awaitingFirstPage = true
            firstPageTimeout = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(15)) }
                catch { return }
                self?.finishFirstPage(failed: true)
            }
            if pane.load(URLRequest(url: destination)) == nil {
                Task { @MainActor [weak self] in self?.finishFirstPage(failed: true) }
            }
        }

        func detach() {
            finishFirstPage(failed: false)
            removePopup()
            pane?.navigationDelegate = nil
            pane?.uiDelegate = nil
            pane?.stopLoading()
            pane = nil
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard webView === pane else { return }
            finishFirstPage(failed: false)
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
            guard webView === pane else { return }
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

            if handlesExternally(anchor, action: navigationAction) {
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

            if let anchor = navigationAction.request.url,
               handlesExternally(anchor, action: navigationAction) {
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
            handleFailure(webView, error: error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handleFailure(webView, error: error)
        }

        private func handleFailure(_ webView: WKWebView, error: Error) {
            guard (error as NSError).code != NSURLErrorCancelled else { return }
            if webView === popup { closePopup() }
            else if webView === pane { finishFirstPage(failed: true) }
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            if webView === popup { closePopup() }
            else if webView === pane { finishFirstPage(failed: true) }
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

private extension LakeOfferBrowser.Coordinator {
    func handlesExternally(_ url: URL, action: WKNavigationAction) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        let store = Self.bankStoreListing(for: url)
        if scheme == "https" {
            let handoff = store != nil && Self.isBankHandoff(url)
            guard Self.isStoreLink(url) || handoff else { return false }
        } else if ["about", "data", "blob", "javascript"].contains(scheme) {
            return false
        } else if ["http", "file"].contains(scheme) {
            return true
        }
        guard action.navigationType == .linkActivated, action.sourceFrame.isMainFrame else { return true }
        if let store, !Self.isStoreLink(url) {
            let options: [UIApplication.OpenExternalURLOptionsKey: Any] = scheme == "https" ? [.universalLinksOnly: true] : [:]
            UIApplication.shared.open(url, options: options) { success in
                if !success { UIApplication.shared.open(store) }
            }
        } else {
            UIApplication.shared.open(url)
        }
        return true
    }

    private static func isStoreLink(_ anchor: URL) -> Bool {
        let scheme = anchor.scheme?.lowercased() ?? ""
        guard ["http", "https"].contains(scheme),
              let host = anchor.host?.lowercased() else {
            return false
        }

        return host == "apps.apple.com"
            || host.hasSuffix(".apps.apple.com")
            || host == "itunes.apple.com"
            || host.hasSuffix(".itunes.apple.com")
    }

    private static func bankStoreListing(for anchor: URL) -> URL? {
        let value = anchor.absoluteString.lowercased()
        let scheme = anchor.scheme?.lowercased() ?? ""

        if value.contains("koho") || scheme == "koho" {
            return URL(string: "https://apps.apple.com/app/id1091010942")
        }

        let hostParts = (anchor.host?.lowercased() ?? "").split(separator: ".")
        let isNeo = value.contains("neofinancial")
            || value.contains("neo-financial")
            || scheme == "neo"
            || scheme == "neofinancial"
            || hostParts.contains("neo")

        if isNeo {
            return URL(string: "https://apps.apple.com/app/id1495268044")
        }

        return nil
    }

    private static func isBankHandoff(_ anchor: URL) -> Bool {
        let value = anchor.absoluteString.lowercased()
        let host = anchor.host?.lowercased() ?? ""
        let handoverCues = [
            "app.link",
            "onelink.me",
            "mobile",
            "openapp",
            "open-app",
            "deeplink",
            "deep-link",
            "switch-to-app",
            "launch",
            "redirect"
        ]

        if handoverCues.contains(where: value.contains) {
            return true
        }

        return host.hasPrefix("app.")
            || host.hasPrefix("link.")
            || host.hasPrefix("go.")
    }
}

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
