import SwiftUI
import UIKit
import Foundation
import UserNotifications
import FirebaseCore
import FirebaseMessaging

@main
struct FishingBelowZeroApp: App {
    @UIApplicationDelegateAdaptor(FishingAppDelegate.self) private var appDelegate
    @State private var game = LakeGame()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(game)
                .environment(\.layoutDirection, .leftToRight)
                .preferredColorScheme(.dark)
                .fontDesign(.rounded)
                .tint(Color.catchGold)
        }
    }
}

@MainActor
final class FishingAppDelegate: NSObject, UIApplicationDelegate, MessagingDelegate {
    private static var apnsToken: Data?
    private static var messagingToken: String?
    private static var registrationFailed = false
    private static var registrationGeneration = 0
    private static var orientations = UIInterfaceOrientationMask.portrait

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        _ = LakeOfferBrowser.cacheCleanup
        if Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil, FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        if FirebaseApp.app() != nil {
            Messaging.messaging().delegate = self
        }
        application.registerForRemoteNotifications()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        if Self.apnsToken != deviceToken {
            Self.registrationGeneration += 1
            Self.messagingToken = nil
        }
        Self.apnsToken = deviceToken
        Self.registrationFailed = false
        if FirebaseApp.app() != nil {
            Messaging.messaging().apnsToken = deviceToken
        }
        CatchAttribution.receivePushToken(deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        Self.registrationGeneration += 1
        Self.apnsToken = nil
        Self.messagingToken = nil
        Self.registrationFailed = true
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification payload: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        completionHandler(.noData)
    }

    nonisolated func messaging(_ messaging: Messaging, didReceiveRegistrationToken token: String?) {
        Task { @MainActor in
            // The first token is collected against the current APNs registration.
            guard Self.messagingToken != nil, let token, !token.isEmpty else { return }
            Self.messagingToken = token
        }
    }

    static func requestProvisionalNotice() {
        let options: UNAuthorizationOptions = [.provisional, .alert, .badge, .sound]
        UNUserNotificationCenter.current().requestAuthorization(options: options) { _, _ in }
    }

    static var deliveryToken: String { messagingToken ?? "pusherror" }

    static func collectPushToken() async {
        guard FirebaseApp.app() != nil else { return }
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(3))
        while apnsToken == nil && !registrationFailed && clock.now < deadline {
            let nextCheck = clock.now.advanced(by: .milliseconds(250))
            do { try await clock.sleep(until: min(deadline, nextCheck)) }
            catch { return }
        }
        guard apnsToken != nil, !registrationFailed else { return }

        let generation = registrationGeneration
        for attempt in 1...5 {
            guard !Task.isCancelled, generation == registrationGeneration else { return }
            let token = try? await Messaging.messaging().token()
            guard !Task.isCancelled, generation == registrationGeneration else { return }
            if let token, !token.isEmpty {
                messagingToken = token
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
