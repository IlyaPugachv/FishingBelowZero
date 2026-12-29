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

    private var orientations: UIInterfaceOrientationMask {
        switch game.arrival {
        case .page(.offer): .all
        case .page(.fieldGuide): .allButUpsideDown
        default: .portrait
        }
    }

    private var gamePhase: ScenePhase {
        if case .page(.offer) = game.arrival { return .inactive }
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
        case .page(let page):
            LakePageView(page: page, onExit: game.leavePage)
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

struct LakePageView: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.scenePhase) private var phase
    @State private var interruption: PageInterruption?
    @State private var guideState = FieldGuideReader.State.loading
    @State private var closed = false

    let page: LakePage
    var fromSettings = false
    let onExit: () -> Void

    private var isGuide: Bool { page == .fieldGuide }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                LakePageSurface(page: page, game: game, signalLost: game.signalLost,
                                onInterruption: { interruption = $0 },
                                onGuideState: { guideState = $0 })
                    .ignoresSafeArea(.container, edges: isGuide ? .all : [])
                    .allowsHitTesting(!isGuide || guideState == .ready)
                    .accessibilityHidden(isGuide && guideState != .ready)
                if isGuide && guideState != .ready {
                    VStack(spacing: 10) {
                        if guideState == .loading {
                            ProgressView("Loading guide…")
                                .tint(Color.catchGold)
                        } else {
                            Text("Field Guide unavailable")
                        }
                    }
                    .font(.lake(.headline))
                    .foregroundStyle(Color.snow)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background { PolarBackdrop().ignoresSafeArea() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !isGuide && (game.signalLost || interruption != nil) {
                Label(game.signalLost ? "You're offline" : "Connection interrupted", systemImage: "wifi.slash")
                    .font(.lake(.headline))
                    .foregroundStyle(Color.snow)
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(Color.deepIce)
            }
        }
        .background((isGuide ? Color.deepIce : Color.black).ignoresSafeArea())
        .overlay(alignment: .topLeading) {
            if game.showLakeExit {
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Color.black.opacity(0.52), in: Circle())
                        .padding(5)
                        .frame(width: 44, height: 44, alignment: .topLeading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isGuide ? "Close guide" : "Close offer")
                .accessibilityIdentifier(isGuide ? "daily.guide.close" : "offer.close")
            }
        }
        .overlay(alignment: .topTrailing) {
            if isGuide, let policy = LakePublications.privacyPolicyURL {
                Link(destination: policy) {
                    Label("Privacy Policy", systemImage: "hand.raised")
                        .font(.lake(.caption, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.65), in: Capsule())
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens in your browser.")
                .padding(.trailing, 8)
            }
        }
        .interactiveDismissDisabled()
        .preferredColorScheme(isGuide ? nil : .light)
        .task {
            if fromSettings { game.refreshNews() }
        }
        .onChange(of: game.signalRestorations) { retryWhenSignalReturns() }
        .onChange(of: phase) {
            if phase == .active { game.retryNewsIfNeeded() }
            retryWhenSignalReturns()
        }
        .onChange(of: interruption?.id) { retryWhenSignalReturns() }
        .onChange(of: page) { interruption = nil }
    }

    private func close() {
        guard game.showLakeExit, !closed else { return }
        closed = true
        game.cue(.tap)
        if fromSettings { FishingAppDelegate.setOrientations(.portrait) }
        onExit()
    }

    private func retryWhenSignalReturns() {
        guard !isGuide, !closed, game.arrival == .page(page),
              phase == .active, !game.signalLost, let problem = interruption,
              problem.generation < game.signalRestorations, problem.retry?() == true else { return }
        interruption = nil
    }
}

struct LakePageSurface: UIViewRepresentable {
    let page: LakePage
    let game: LakeGame
    let signalLost: Bool
    let onInterruption: (PageInterruption?) -> Void
    let onGuideState: (FieldGuideReader.State) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(game: game, onInterruption: onInterruption, onGuideState: onGuideState)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = WKUserContentController()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.websiteDataStore = FishingAppDelegate.iceCampPageStore
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        configuration.defaultWebpagePreferences.allowsContentJavaScript = page != .fieldGuide

        let pane = WKWebView(frame: .zero, configuration: configuration)
        context.coordinator.attach(pane, page: page, offline: signalLost)
        return pane
    }

    func updateUIView(_ pane: WKWebView, context: Context) {
        context.coordinator.update(page: page, offline: signalLost)
    }

    static func dismantleUIView(_ pane: WKWebView, coordinator: Coordinator) {
        coordinator.detach()
    }
}

extension LakePageSurface.Coordinator {
    func handlesExternally(_ link: URL, from source: WKWebView) -> Bool {
        guard let scheme = link.scheme?.lowercased() else { return false }
        if Self.isStoreLink(link) {
            UIApplication.shared.open(link)
            return true
        }
        if let store = Self.bankStoreListing(for: link) {
            let isSiteLink = scheme == "http" || scheme == "https"
            guard !isSiteLink || Self.isBankHandoff(link) else { return false }
            let options: [UIApplication.OpenExternalURLOptionsKey: Any] = isSiteLink ? [.universalLinksOnly: true] : [:]
            UIApplication.shared.open(link, options: options) { [weak self, weak source] success in
                guard !success, let self, let source, self.isOfferPage(source) else { return }
                UIApplication.shared.open(store)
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
final class FishingAppDelegate: NSObject, UIApplicationDelegate, MessagingDelegate {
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
        application.registerForRemoteNotifications()
        let options: UNAuthorizationOptions = [.provisional, .alert, .badge, .sound]
        UNUserNotificationCenter.current().requestAuthorization(options: options) { _, _ in }
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken registration: Data) {
        if let previous = Self.apnsRegistration, previous != registration {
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
        let callbackAPNs = messaging.apnsToken
        Task { @MainActor in
            guard !Self.registrationFailed, callbackAPNs == nil || callbackAPNs == Self.apnsRegistration else { return }
            Self.fcmRegistration = registrationID.flatMap { $0.isEmpty ? nil : $0 }
        }
    }

    static var fcmDeliveryID: String { fcmRegistration ?? "pusherror" }

    static func prepareNotificationDelivery() async {
        guard FirebaseApp.app() != nil, fcmRegistration == nil, !Task.isCancelled else { return }
        await refreshFCMRegistration()
        guard fcmRegistration == nil else { return }

        do {
            for _ in 0..<12 {
                if apnsRegistration != nil || registrationFailed { break }
                try await Task.sleep(for: .milliseconds(250))
            }
            guard let registration = apnsRegistration else { return }
            for _ in 0..<4 {
                guard !Task.isCancelled, apnsRegistration == registration, fcmRegistration == nil else { return }
                await refreshFCMRegistration()
                if fcmRegistration != nil { return }
                try await Task.sleep(for: .milliseconds(500))
            }
        } catch { return }
    }

    private static func refreshFCMRegistration() async {
        let generation = registrationGeneration
        guard let registrationID = try? await Messaging.messaging().token(),
              !registrationID.isEmpty, !Task.isCancelled, generation == registrationGeneration,
              fcmRegistration == nil else { return }
        fcmRegistration = registrationID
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
