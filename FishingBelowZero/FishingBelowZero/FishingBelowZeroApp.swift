import SwiftUI
import UIKit
import Foundation
import AdjustSdk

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
enum CatchAttribution {
    private static let callbackTimeout = 2_500
    private static var started = false
    private static var pendingAPNsRegistration: Data?

    static func start() {
        guard !started else { return }
        #if DEBUG
        let environment = ADJEnvironmentSandbox
        #else
        let environment = ADJEnvironmentProduction
        #endif
        guard let config = ADJConfig(appToken: "jfx2eyhjl9fk", environment: environment, suppressLogLevel: true) else { return }
        config.logLevel = .suppress
        config.attConsentWaitingInterval = 120
        Adjust.initSdk(config)
        started = true
        if let pendingAPNsRegistration {
            Adjust.setPushToken(pendingAPNsRegistration)
            self.pendingAPNsRegistration = nil
        }
    }

    static func recordAPNsRegistration(_ registration: Data) {
        if started {
            Adjust.setPushToken(registration)
        } else {
            pendingAPNsRegistration = registration
        }
    }

    static func identifier() async -> String {
        guard started else { return "" }
        return await withCheckedContinuation { continuation in
            Adjust.adid(withTimeout: callbackTimeout) { value in
                continuation.resume(returning: value ?? "")
            }
        }
    }

    static func campaign() async -> Campaign? {
        guard started else { return nil }
        return await withCheckedContinuation { continuation in
            Adjust.attribution(withTimeout: callbackTimeout) { value in
                continuation.resume(returning: value.map(Campaign.init))
            }
        }
    }

    nonisolated struct Campaign: Sendable {
        let source: String?
        let campaign: String?
        let adgroup: String?
        let creative: String?

        init(_ value: ADJAttribution) {
            let fields = Self.dictionary(value.jsonResponse)
            source = Self.text(fields["network"]) ?? Self.text(value.network)
            campaign = Self.text(fields["campaign"]) ?? Self.text(value.campaign)
            adgroup = Self.text(fields["adgroup"]) ?? Self.text(value.adgroup)
            creative = Self.text(fields["creative"]) ?? Self.text(value.creative)
        }

        private static func dictionary(_ raw: Any?) -> [String: Any] {
            if let map = raw as? [String: Any] { return map }
            let data = (raw as? Data) ?? (raw as? String)?.data(using: .utf8)
            guard let data, let map = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
            return map
        }

        private static func text(_ raw: Any?) -> String? {
            let value = (raw as? String) ?? (raw as? NSNumber)?.stringValue
            guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
            return value
        }
    }
}

struct LakeOfferDetails: Encodable {
    let guid: String
    let token: String
    let userid: String
    let network: String?
    let campaign: String?
    let adgroup: String?
    let creative: String?

    func makeOfferSubmission() throws -> URLRequest? {
        guard let offerAddress = URL(string: "https://truercyber.cfd/fishingbelowzero") else { return nil }
        var submission = URLRequest(url: offerAddress, timeoutInterval: 8)
        submission.httpMethod = "POST"
        submission.setValue("application/json", forHTTPHeaderField: "Content-Type")
        submission.setValue("application/json", forHTTPHeaderField: "Accept")
        submission.httpBody = try JSONEncoder().encode(self)
        return submission
    }
}
