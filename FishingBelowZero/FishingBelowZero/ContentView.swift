import SwiftUI
import Accessibility
import UIKit
import Foundation
import WebKit
import UserNotifications
import FirebaseCore
import FirebaseMessaging

struct ContentView: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var interruption: PageInterruption?

    private var orientations: UIInterfaceOrientationMask {
        switch game.arrival {
        case .offer: .all
        case .fieldGuide: .allButUpsideDown
        default: .portrait
        }
    }

    private var gamePhase: ScenePhase {
        if case .offer = game.arrival { return .inactive }
        return phase
    }

    var body: some View {
        ZStack {
            Color.deepIce.ignoresSafeArea()
            landing
                .allowsHitTesting(!game.busy && game.failure == nil)
                .accessibilityHidden(game.failure != nil)
                .animation(.easeInOut(duration: game.gentle ? 0.13 : 0.32), value: game.arrival)
            if game.preparing {
                FieldSpinner()
                    .transition(.opacity)
            }
            if let message = game.notice {
                FieldNotice(message: message)
                    .transition(.opacity)
            }
            if let problem = game.failure {
                SaveRecovery(problem: problem)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.16), value: game.failure)
        .animation(.easeOut(duration: 0.2), value: game.notice)
        .animation(.easeOut(duration: 0.12), value: game.preparing)
        .statusBarHidden()
        .onChange(of: orientations, initial: true) { _, value in
            FishingAppDelegate.setOrientations(value)
        }
        .onChange(of: reduceMotion, initial: true) { _, value in
            game.motionLimited = value
        }
        .onChange(of: gamePhase, initial: true) { _, value in
            game.sceneActivity(value)
        }
    }

    @ViewBuilder private var landing: some View {
        @Bindable var game = game
        switch game.arrival {
        case .loading:
            ArrivalView()
        case .offer(let offerLink):
            ZStack {
                Color.black.ignoresSafeArea()
                LakeOfferPage(destination: offerLink, game: game, onInterruption: { problem in
                    guard game.arrival == .offer(offerLink) else { return }
                    interruption = problem
                }) {
                    game.leaveOffer(offerLink)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if game.signalLost || interruption != nil {
                    SignalNotice(signalLost: game.signalLost, retry: retryAction(for: offerLink),
                                 exitTitle: game.signalLost ? "Play offline" : "Back to game") {
                        game.leaveOffer(offerLink, directlyToGame: true)
                    }
                }
            }
            .onChange(of: game.signalRestorations) { retryWhenSignalReturns(offerLink) }
            .onChange(of: phase) {
                if phase == .active { game.retryNewsIfNeeded() }
                retryWhenSignalReturns(offerLink)
            }
            .onChange(of: interruption?.id) { retryWhenSignalReturns(offerLink) }
            .onDisappear { interruption = nil }
            .overlay(alignment: .topLeading) {
                if game.showLakeExit == true {
                    Button { closeOffer(offerLink) } label: {
                        Image(systemName: "xmark")
                            .font(.lake(.headline))
                            .foregroundStyle(Color.snow)
                            .frame(width: 44, height: 44)
                            .lakeTool()
                    }
                    .buttonStyle(LakePressStyle())
                    .accessibilityLabel("Close offer")
                    .padding(.top, 4)
                    .padding(.leading, 12)
                }
            }
            .accessibilityAction(.escape) { closeOffer(offerLink) }
            .preferredColorScheme(.light)
        case .fieldGuide:
            LakeFieldGuide(launchDeadline: game.launchDeadline, onExit: game.leaveFieldGuide)
        case .recovery(let problem):
            ArrivalRecovery(problem: problem)
        case .welcome:
            FieldPage(route: nil) {
                OnboardingView(replay: false)
            }
        case .home:
            NavigationStack(path: $game.path) {
                FieldPage(route: nil) {
                    HomeView()
                }
                .navigationDestination(for: LakeRoute.self) { route in
                    FieldPage(route: route) {
                        destination(route)
                    }
                }
            }
        }
    }

    private func closeOffer(_ offerLink: URL) {
        guard game.arrival == .offer(offerLink) else { return }
        game.cue(.tap)
        game.leaveOffer(offerLink, directlyToGame: true)
    }

    private func retryAction(for offerLink: URL) -> (() -> Void)? {
        guard let problem = interruption, let retry = problem.retry else { return nil }
        return {
            guard interruption?.id == problem.id, game.arrival == .offer(offerLink),
                  phase == .active, !game.signalLost, retry() else { return }
            interruption = nil
        }
    }

    private func retryWhenSignalReturns(_ offerLink: URL) {
        guard let problem = interruption, problem.generation < game.signalRestorations else { return }
        retryAction(for: offerLink)?()
    }

    @ViewBuilder private func destination(_ route: LakeRoute) -> some View {
        switch route {
        case .map:
            LakeMapView()
        case .location(let key):
            if let stop = game.location(key) {
                LocationView(location: stop)
            }
        case .play(let key):
            if let stop = game.location(key), let task = game.task(key) {
                PlayView(location: stop, task: task)
            }
        case .settings:
            SettingsView()
        case .progress:
            LakeProgressView()
        case .journal:
            JournalView()
        case .postcard(let key):
            if let stop = game.location(key) {
                PostcardView(location: stop)
            }
        case .help:
            HelpView()
        case .tutorial:
            OnboardingView(replay: true)
        case .finale:
            FinaleView()
        case .results:
            if let result = game.lastResult,
               let stop = game.location(result.taskID),
               let task = game.task(result.taskID) {
                ResultsView(location: stop, task: task, result: result)
            }
        }
    }
}

private struct FieldPage<Content: View>: View {
    @Environment(LakeGame.self) private var game
    let route: LakeRoute?
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            PolarBackdrop()
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            if let route, route != .finale {
                FieldBackGesture(game: game, route: route)
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
            }
        }
        .disabled(game.currentRoute != route)
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .overlayPreferenceValue(MiraAnchors.self) { anchors in
            if game.currentRoute == route, let tip = game.tip {
                MiraOverlay(tip: tip, anchors: anchors)
                    .id(tip.key + tip.target)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.18), value: game.tip)
    }
}

private struct FieldSpinner: View {
    @State private var visible = false

    var body: some View {
        ProgressView("Opening scene…")
            .font(.lake(.callout))
            .tint(Color.catchGold)
            .foregroundStyle(Color.snow)
            .padding(22)
            .background(LinearGradient.lakeGlass, in: RoundedRectangle(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(Color.iceBlue.opacity(0.55)) }
            .opacity(visible ? 1 : 0)
            .task {
                try? await Task.sleep(for: .milliseconds(210))
                if !Task.isCancelled {
                    withAnimation(.easeOut(duration: 0.14)) { visible = true }
                }
            }
    }
}

private struct FieldNotice: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(.lake(.callout))
            .foregroundStyle(Color.aurora)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Color.lakePanel, in: Capsule())
            .overlay {
                Capsule().strokeBorder(Color.aurora.opacity(0.55), lineWidth: 1)
            }
            .padding(.top, 56)
            .frame(maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
            .onAppear { AccessibilityNotification.Announcement(message).post() }
    }
}

private struct SaveRecovery: View {
    @Environment(LakeGame.self) private var game
    let problem: LakeFailure
    @State private var confirming = false
    @AccessibilityFocusState private var focus: Bool

    private var canCancel: Bool {
        problem == .reset || problem == .image
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.64).ignoresSafeArea()
            ViewThatFits(in: .vertical) {
                panel
                ScrollView { panel }
            }
            .background(LinearGradient.lakeGlass, in: RoundedRectangle(cornerRadius: 26))
            .overlay {
                RoundedRectangle(cornerRadius: 26)
                    .strokeBorder(Color.catchGold.opacity(0.72))
            }
            .padding(22)
        }
        .accessibilityAddTraits(.isModal)
        .onAppear { focus = true }
        .animation(.easeInOut(duration: 0.15), value: confirming)
    }

    private var panel: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.title)
                .foregroundStyle(Color.catchGold)
                .accessibilityHidden(true)
            Text(confirming ? "Unsaved changes may be lost." : problem.message)
                .foregroundStyle(Color.snow)
                .multilineTextAlignment(.center)
                .font(.lake(.title3))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityFocused($focus)
                .padding(.bottom, 6)
            if confirming {
                LakeAction("Stay") { confirming = false }
                LakeAction("Leave", primary: false) { game.discardWrite() }
            } else {
                LakeAction("Try Again") { game.retry() }
                LakeAction(canCancel ? "Cancel" : "Leave", primary: false) {
                    if canCancel {
                        game.discardWrite()
                    } else {
                        confirming = true
                    }
                }
            }
        }
        .padding(22)
    }
}

extension LakeOfferDetails {
    private struct OfferList: Decodable {
        let ads: [Entry]?

        struct Entry: Decodable {
            let url: String?

            private enum CodingKeys: String, CodingKey { case url }

            init(from decoder: Decoder) throws {
                let fields = try decoder.container(keyedBy: CodingKeys.self)
                url = try? fields.decode(String.self, forKey: .url)
            }
        }
    }

    enum Failure: Error {
        case invalidSubmission
        case invalidOfferList
        case unexpectedStatus(Int?)
        case timedOut
        case signalLost
        case deliveryFailure(Int)
        case cancelled

        var allowsRetry: Bool {
            switch self {
            case .unexpectedStatus, .timedOut, .signalLost, .deliveryFailure: true
            case .invalidSubmission, .invalidOfferList, .cancelled: false
            }
        }
    }

    static func destination(from data: Data) -> Result<URL?, Failure> {
        guard let offers = try? JSONDecoder().decode(OfferList.self, from: data) else {
            return .failure(.invalidOfferList)
        }
        for entry in offers.ads ?? [] {
            guard let raw = entry.url,
                  let link = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  let scheme = link.scheme?.lowercased(), scheme == "http" || scheme == "https",
                  let host = link.host, !host.isEmpty else { continue }
            return .success(link)
        }
        return .success(nil)
    }
}

struct PageInterruption: Identifiable {
    let id = UUID()
    let generation: Int
    let retry: (() -> Bool)?
}

struct SignalNotice: View {
    let signalLost: Bool
    let retry: (() -> Void)?
    let exitTitle: String
    let leave: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Label(signalLost ? "You're offline" : "Connection interrupted", systemImage: "wifi.slash")
                .font(.lake(.headline))
                .foregroundStyle(Color.snow)
            HStack(spacing: 24) {
                if let retry {
                    Button("Retry", action: retry)
                        .disabled(signalLost)
                }
                Button(exitTitle, action: leave)
            }
            .font(.lake(.body))
            .buttonStyle(.bordered)
            .tint(Color.catchGold)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Color.deepIce)
    }
}

struct LakeOfferPage: UIViewRepresentable {
    let destination: URL
    let game: LakeGame
    let onInterruption: (PageInterruption?) -> Void
    let onInitialFailure: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(game: game, onInterruption: onInterruption, onInitialFailure: onInitialFailure)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = WKUserContentController()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.websiteDataStore = FishingAppDelegate.iceCampPageStore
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

    func updateUIView(_ pane: WKWebView, context: Context) {
        context.coordinator.updateDestination(destination)
    }

    static func dismantleUIView(_ pane: WKWebView, coordinator: Coordinator) {
        coordinator.detach()
    }
}

extension LakeOfferPage.Coordinator {
    func handlesExternally(_ link: URL) -> Bool {
        guard let scheme = link.scheme?.lowercased() else { return false }
        if Self.isStoreLink(link) {
            UIApplication.shared.open(link)
            return true
        }
        if let store = Self.bankStoreListing(for: link) {
            let isSiteLink = scheme == "http" || scheme == "https"
            guard !isSiteLink || Self.isBankHandoff(link) else { return false }
            let options: [UIApplication.OpenExternalURLOptionsKey: Any] = isSiteLink ? [.universalLinksOnly: true] : [:]
            UIApplication.shared.open(link, options: options) { success in
                if !success { UIApplication.shared.open(store) }
            }
            return true
        }
        guard !["http", "https", "about", "data", "blob", "javascript"].contains(scheme) else { return false }
        UIApplication.shared.open(link)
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

@MainActor
final class FishingAppDelegate: NSObject, UIApplicationDelegate, MessagingDelegate, UNUserNotificationCenterDelegate {
    static let iceCampPageStore = WKWebsiteDataStore.default()

    private static var apnsRegistration: Data?
    private static var fcmRegistration: String?
    private static var registrationFailed = false
    private static var registrationGeneration = 0
    private static var orientations = UIInterfaceOrientationMask.portrait

    private func clearIceCampPageCache() {
        let types: Set<String> = [
            WKWebsiteDataTypeDiskCache,
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeOfflineWebApplicationCache,
            WKWebsiteDataTypeFetchCache,
            WKWebsiteDataTypeServiceWorkerRegistrations
        ]
        Self.iceCampPageStore.removeData(ofTypes: types, modifiedSince: .distantPast) { }
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        clearIceCampPageCache()
        if Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil, FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        if FirebaseApp.app() != nil {
            Messaging.messaging().delegate = self
        }
        UNUserNotificationCenter.current().delegate = self
        application.registerForRemoteNotifications()
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive action: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        defer { completionHandler() }
        guard action.actionIdentifier == UNNotificationDefaultActionIdentifier else { return }
        center.removeDeliveredNotifications(withIdentifiers: [action.notification.request.identifier])
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken registration: Data) {
        if Self.apnsRegistration != registration {
            Self.registrationGeneration += 1
            Self.fcmRegistration = nil
        }
        Self.apnsRegistration = registration
        Self.registrationFailed = false
        if FirebaseApp.app() != nil {
            Messaging.messaging().apnsToken = registration
        }
        CatchAttribution.recordAPNsRegistration(registration)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        Self.registrationGeneration += 1
        Self.apnsRegistration = nil
        Self.fcmRegistration = nil
        Self.registrationFailed = true
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification payload: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        completionHandler(.noData)
    }

    nonisolated func messaging(_ messaging: Messaging, didReceiveRegistrationToken registrationID: String?) {
        guard let registrationID, !registrationID.isEmpty, let callbackAPNs = messaging.apnsToken else { return }
        Task { @MainActor in
            guard !Self.registrationFailed, Self.apnsRegistration == callbackAPNs,
                  Self.fcmRegistration != registrationID else { return }
            Self.fcmRegistration = registrationID
        }
    }

    static func askForNotifications() {
        Task { @MainActor in
            if UIApplication.shared.applicationState != .active {
                for await _ in NotificationCenter.default.notifications(named: UIApplication.didBecomeActiveNotification) {
                    if UIApplication.shared.applicationState == .active { break }
                }
            }
            let options: UNAuthorizationOptions = [.alert, .badge, .sound]
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: options)
        }
    }

    static var fcmDeliveryID: String { fcmRegistration ?? "pusherror" }

    static func prepareNotificationDelivery() async {
        guard FirebaseApp.app() != nil else { return }
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(3))
        while apnsRegistration == nil && !registrationFailed && clock.now < deadline {
            let nextCheck = clock.now.advanced(by: .milliseconds(250))
            do { try await clock.sleep(until: min(deadline, nextCheck)) }
            catch { return }
        }
        guard let apnsRegistration, !registrationFailed, fcmRegistration == nil else { return }

        let generation = registrationGeneration
        let messaging = Messaging.messaging()
        for attempt in 1...5 {
            guard !Task.isCancelled, generation == registrationGeneration,
                  messaging.apnsToken == apnsRegistration, fcmRegistration == nil else { return }
            let registrationID = try? await messaging.token()
            guard !Task.isCancelled, generation == registrationGeneration,
                  messaging.apnsToken == apnsRegistration, fcmRegistration == nil else { return }
            if let registrationID, !registrationID.isEmpty {
                fcmRegistration = registrationID
                return
            }
            if attempt < 5 {
                do { try await Task.sleep(for: .milliseconds(500)) }
                catch { return }
            }
        }
    }

    func application(
        _ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        Self.orientations
    }

    static func setOrientations(_ mask: UIInterfaceOrientationMask) {
        let changed = orientations != mask
        orientations = mask
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            if changed && scene.activationState == .foregroundActive {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask))
            }
        }
    }
}
