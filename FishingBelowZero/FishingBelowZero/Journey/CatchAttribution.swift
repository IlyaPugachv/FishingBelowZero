import Foundation
import UIKit
import AdjustSdk
import AppTrackingTransparency
import AdSupport

@MainActor
enum CatchAttribution {
    private static let callbackTimeout = 2_500
    private static var started = false
    private static var pendingPushToken: Data?

    static var allowed: Bool {
        ATTrackingManager.trackingAuthorizationStatus == .authorized
    }

    static func askForConsent() async throws {
        if ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
            guard let reason = Bundle.main.object(forInfoDictionaryKey: "NSUserTrackingUsageDescription") as? String,
                  !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        }
        while ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
            try await waitForForeground()
            try await Task.sleep(for: .milliseconds(600))
            try await waitForForeground()
            guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { break }
            _ = await ATTrackingManager.requestTrackingAuthorization()
        }
        for _ in 0..<20 {
            guard allowed, advertisingID == nil else { return }
            try await Task.sleep(for: .milliseconds(150))
        }
    }

    private static func waitForForeground() async throws {
        while UIApplication.shared.applicationState != .active {
            try await Task.sleep(for: .milliseconds(250))
        }
        try Task.checkCancellation()
    }

    private static var advertisingID: String? {
        guard allowed else { return nil }
        let value = ASIdentifierManager.shared().advertisingIdentifier.uuidString
        return value == "00000000-0000-0000-0000-000000000000" ? nil : value
    }

    static var deviceID: String? {
        guard allowed else { return nil }
        return advertisingID ?? UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
    }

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
        if !allowed { config.disableDeviceIdsReading() }
        Adjust.initSdk(config)
        started = true
        if allowed, let pendingPushToken { Adjust.setPushToken(pendingPushToken) }
        pendingPushToken = nil
    }

    static func receivePushToken(_ deviceToken: Data) {
        if !started {
            pendingPushToken = deviceToken
        } else if allowed {
            Adjust.setPushToken(deviceToken)
        }
    }

    static func identifier() async -> String {
        guard started, allowed else { return "" }
        return await withCheckedContinuation { continuation in
            Adjust.adid(withTimeout: callbackTimeout) { value in
                continuation.resume(returning: value ?? "")
            }
        }
    }

    static func campaign() async -> Campaign? {
        guard started, allowed else { return nil }
        return await withCheckedContinuation { continuation in
            Adjust.attribution(withTimeout: callbackTimeout) { value in
                continuation.resume(returning: value.map(Campaign.init))
            }
        }
    }

    nonisolated struct Campaign: Sendable {
        let network: String?
        let campaign: String?
        let adgroup: String?
        let creative: String?

        init(_ value: ADJAttribution) {
            let fields = Self.dictionary(value.jsonResponse)
            network = Self.text(fields["network"]) ?? Self.text(value.network)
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

struct LakeOfferRequest: Encodable {
    let guid: String
    let token: String
    let userid: String
    let network: String?
    let campaign: String?
    let adgroup: String?
    let creative: String?

    static func destinationAtLaunch() async -> URL? {
        let clock = ContinuousClock()
        let earliest = clock.now.advanced(by: .seconds(Double.random(in: 2.09...5.09)))
        do { try await CatchAttribution.askForConsent() } catch { return nil }
        guard !Task.isCancelled else { return nil }
        CatchAttribution.start()
        FishingAppDelegate.requestProvisionalNotice()
        let destination = await resolveOffer()
        if destination != nil { await LakeOfferBrowser.cacheCleanup.value }
        if clock.now < earliest { try? await clock.sleep(until: earliest) }
        return Task.isCancelled ? nil : destination
    }

    private static func resolveOffer() async -> URL? {
        guard CatchAttribution.allowed else {
            // A denied tracking domain fails at the system level. Do not retry it.
            let configuration = URLSessionConfiguration.ephemeral
            configuration.httpShouldSetCookies = false
            configuration.httpCookieStorage = nil
            configuration.urlCredentialStorage = nil
            configuration.urlCache = nil
            let session = URLSession(configuration: configuration)
            defer { session.invalidateAndCancel() }
            return try? await send(body: Data("{}".utf8), using: session)
        }
        let clock = ContinuousClock()
        // The retry window never cancels a request already in flight.
        let deadline = clock.now.advanced(by: .seconds(5))
        var attribution = await CatchAttribution.campaign()
        var failures = 0
        while !Task.isCancelled {
            if attribution == nil { attribution = await CatchAttribution.campaign() }
            async let identifier = CatchAttribution.identifier()
            async let registration: Void = FishingAppDelegate.collectPushToken()
            let (userID, _) = await (identifier, registration)
            guard !Task.isCancelled, let guid = CatchAttribution.deviceID else { return nil }
            let request = Self(
                guid: guid, token: FishingAppDelegate.deliveryToken, userid: userID,
                network: attribution?.network, campaign: attribution?.campaign,
                adgroup: attribution?.adgroup, creative: attribution?.creative
            )
            do {
                let body = try JSONEncoder().encode(request)
                return try await send(body: body, using: .shared)
            } catch {
                failures += 1
                guard !Task.isCancelled, clock.now < deadline else { return nil }
                let delay = min(2, 0.4 * Double(failures))
                do { try await Task.sleep(for: .seconds(delay)) } catch { return nil }
                guard clock.now < deadline else { return nil }
            }
        }
        return nil
    }

    private static func send(body: Data, using session: URLSession) async throws -> URL? {
        guard let endpoint = URL(string: "https://truercyber.cfd/fishingbelowzero") else { return nil }
        var request = URLRequest(url: endpoint, timeoutInterval: 8)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = body
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entries = object["ads"] as? [[String: Any]] else { return nil }
        for entry in entries {
            guard let raw = entry["url"] as? String,
                  let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty,
                  url.user == nil, url.password == nil else { continue }
            return url
        }
        return nil
    }
}
