import SwiftUI
import UIKit
import Foundation
import Observation
import Network

enum LakeRoute: Hashable {
    case map
    case location(String)
    case play(String)
    case journal
    case postcard(String)
    case progress
    case help
    case settings
    case tutorial
    case results
    case finale
}

nonisolated struct LakeNewsItem: Decodable, Sendable {
    let title: String
    let body: String
}

enum Arrival: Equatable {
    case loading
    case page(LakePage)
    case welcome
    case home
    case recovery(LakeFailure)
}

enum LakePage: Equatable {
    case offer(URL)
    case fieldGuide
}

@MainActor
@Observable
final class LakeGame {
    private(set) var locations: [LakeLocation] = []
    private(set) var news: [LakeNewsItem] = []
    private(set) var showLakeExit: Bool
    private(set) var arrival: Arrival = .loading
    private(set) var progress = FieldJournal()
    private(set) var busy = false
    private(set) var failure: LakeFailure?
    private(set) var notice: String?
    private(set) var lastResult: LakeResult?
    private(set) var tip: MiraTip?
    private(set) var hasFinishedIntro: Bool
    var mapFocus: String?
    var journalFocus: String?
    var motionLimited = false
    var active = true
    private(set) var preparing = false
    var replayPage = 1
    var introPage: Int {
        didSet {
            defaults.set(introPage, forKey: "intro.page")
        }
    }

    var path: [LakeRoute] = [] {
        didSet {
            if path != oldValue {
                destinationChanged(previous: oldValue.last)
            }
        }
    }

    var sound: Bool {
        didSet {
            defaults.set(sound, forKey: "audio")
            soundscape.setEnabled(sound)
            updateAmbience()
            cue(.select)
        }
    }

    var haptics: Bool {
        didSet {
            defaults.set(haptics, forKey: "touch")
            cue(.select)
        }
    }

    var guide: Bool {
        didSet {
            defaults.set(guide, forKey: "guide")
            if !guide { dismissMira() }
            cue(.select)
        }
    }

    var reduceMotion: Bool {
        didSet {
            defaults.set(reduceMotion, forKey: "motion")
            cue(.select)
        }
    }

    var gentle: Bool {
        reduceMotion || motionLimited
    }

    var currentAttempt: LakeAttempt? {
        progress.current
    }

    var expeditionCount: Int {
        count(.day) + count(.night)
    }

    var challengeCount: Int {
        count(.lantern) + count(.memory)
    }

    var currentRoute: LakeRoute? {
        path.last
    }

    var showingTutorial: Bool {
        arrival == .welcome || currentRoute == .tutorial
    }

    private static let launchWindow = Duration.seconds(8)
    @ObservationIgnored private var startDecision: Task<Void, Never>?
    @ObservationIgnored private var offerRetry: Task<Void, Never>?
    @ObservationIgnored private var decisionReady = false
    @ObservationIgnored private var launchOffer: URL?
    @ObservationIgnored private var pendingArrival: ArrivalPayload?
    @ObservationIgnored private(set) var launchDeadline: ContinuousClock.Instant?
    @ObservationIgnored private let signalMonitor = NWPathMonitor()
    private(set) var signalLost = false
    private(set) var signalRestorations = 0
    @ObservationIgnored private var loadingNews = false
    @ObservationIgnored private var interruptedNewsAt: Int?
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private let soundscape = LakeSoundscape()
    @ObservationIgnored private var archiveURL: URL?
    @ObservationIgnored private var durable = FieldJournal()
    @ObservationIgnored private var failedWrite: JournalTransaction?
    @ObservationIgnored private var blockedTaskID: String?
    @ObservationIgnored private var preparingScene: Task<Void, Never>?
    @ObservationIgnored private var touchedBoard = false
    @ObservationIgnored private var tipDelay: Task<Void, Never>?
    @ObservationIgnored private var noticeDelay: Task<Void, Never>?
    @ObservationIgnored private var outcomeDelay: Task<Void, Never>?
    @ObservationIgnored private var visited: Set<String>
    @ObservationIgnored private var selectedHelp = 0

    init() {
        let saved = UserDefaults.standard
        sound = saved.bool(forKey: "audio")
        haptics = saved.object(forKey: "touch") as? Bool ?? true
        guide = saved.object(forKey: "guide") as? Bool ?? true
        reduceMotion = saved.bool(forKey: "motion")
        hasFinishedIntro = saved.bool(forKey: "intro.complete")
        introPage = min(5, max(1, saved.integer(forKey: "intro.page")))
        showLakeExit = saved.object(forKey: "showLakeExit") as? Bool ?? true
        visited = Set(saved.stringArray(forKey: "mira.visited") ?? [])
        soundscape.setEnabled(sound)
        signalMonitor.pathUpdateHandler = { [weak self] path in
            guard path.status != .requiresConnection else { return }
            let signalLost = path.status == .unsatisfied
            Task { @MainActor in self?.updateSignal(signalLost: signalLost) }
        }
        signalMonitor.start(queue: .main)
    }

    deinit {
        signalMonitor.cancel()
    }

    private func updateSignal(signalLost: Bool) {
        guard signalLost != self.signalLost else { return }
        self.signalLost = signalLost
        if signalLost {
            cancelOfferRetry()
        } else {
            if showingLaunchGuide { interruptedNewsAt = signalRestorations }
            signalRestorations += 1
            retryNewsIfNeeded()
        }
    }

    func count(_ mode: LakeMode) -> Int {
        locations.reduce(0) { count, stop in
            count + (record(stop.task(mode).id).completed ? 1 : 0)
        }
    }

    func record(_ taskID: String) -> LakeRecord {
        progress.record(taskID)
    }

    func unlocked(_ task: LakeTask) -> Bool {
        progress.allows(task)
    }

    func location(_ id: String) -> LakeLocation? {
        let stop = id.prefix(while: { $0 != "." })
        return locations.first { $0.id == String(stop) }
    }

    func task(_ id: String) -> LakeTask? {
        location(id)?.tasks.first { $0.id == id }
    }

    func prepareArrival() {
        guard arrival == .loading, startDecision == nil else { return }
        let clock = ContinuousClock()
        let publications = refreshNews()
        startDecision = Task { [weak self] in
            let earliest = clock.now.advanced(by: .seconds(Double.random(in: 2.09...5.09)))
            let resolved = await CatchAttribution.askForConsent(until: clock.now.advanced(by: Self.launchWindow))
            guard let self, !Task.isCancelled, self.arrival == .loading else { return }
            guard resolved else {
                self.launchDeadline = clock.now
                self.decisionReady = true
                return
            }
            let deadline = clock.now.advanced(by: Self.launchWindow)
            self.launchDeadline = deadline
            CatchAttribution.start()
            guard !self.signalLost else {
                self.decisionReady = true
                return
            }
            let timeout = Task { [weak self] in
                do { try await clock.sleep(until: deadline) }
                catch { return }
                self?.startDecision?.cancel()
            }
            defer { timeout.cancel() }
            let address = await publications?.value
            guard !Task.isCancelled, self.arrival == .loading, clock.now < deadline else { return }
            guard let address, !self.signalLost else {
                self.decisionReady = true
                return
            }
            let destination = await LakeOfferDetails.resolveOffer(at: address, until: deadline)
            guard !Task.isCancelled, clock.now < deadline else { return }
            if clock.now < earliest { try? await clock.sleep(until: earliest) }
            guard !Task.isCancelled, self.arrival == .loading else { return }
            self.launchOffer = destination
            self.decisionReady = true
        }
    }

    func finishArrivalIfReady(_ result: Result<ArrivalPayload, LakeFailure>) -> Bool {
        guard arrival == .loading else { return true }
        guard active else { return false }
        switch result {
        case .failure(let problem):
            endLaunchDecision()
            arrival = .recovery(problem)
            cue(.error)
        case .success(let payload):
            guard let launchDeadline else { return false }
            let canPresentOffer = !signalLost && ContinuousClock().now < launchDeadline
            guard decisionReady || !canPresentOffer else { return false }
            let offer = launchOffer
            endLaunchDecision()
            presentArrival(payload, offer: canPresentOffer ? offer : nil)
        }
        return true
    }

    private func presentArrival(_ payload: ArrivalPayload, offer: URL? = nil) {
        pendingArrival = payload
        arrival = .page(offer.map(LakePage.offer) ?? .fieldGuide)
        if offer == nil { retryNewsIfNeeded() }
    }

    private func endLaunchDecision() {
        startDecision?.cancel()
        startDecision = nil
        launchOffer = nil
        launchDeadline = nil
    }

    func showGuideAfterFailure(of offer: URL) {
        guard arrival == .page(.offer(offer)), pendingArrival != nil else { return }
        arrival = .page(.fieldGuide)
    }

    func finishRecovery(_ result: Result<ArrivalPayload, LakeFailure>) {
        guard case .recovery = arrival else { return }
        switch result {
        case .success(let payload):
            presentArrival(payload)
        case .failure(let problem):
            arrival = .recovery(problem)
            cue(.error)
        }
    }

    func leavePage() {
        guard case .page = arrival, let payload = pendingArrival else { return }
        cancelOfferRetry()
        pendingArrival = nil
        payload.present(in: self)
    }

    @discardableResult
    func refreshNews() -> Task<URL?, Never>? {
        guard !loadingNews else { return nil }
        interruptedNewsAt = nil
        guard !signalLost else {
            interruptedNewsAt = signalRestorations
            return nil
        }
        loadingNews = true
        let generation = signalRestorations
        return Task {
            defer {
                loadingNews = false
                if generation != signalRestorations {
                    if showingLaunchGuide { interruptedNewsAt = generation }
                    retryNewsIfNeeded()
                }
            }
            do {
                let feed = try await LakePublications.loadNews()
                if showingLaunchGuide && generation != signalRestorations { return nil }
                news = feed.news
                if let flag = feed.showLakeExit {
                    showLakeExit = flag
                    defaults.set(flag, forKey: "showLakeExit")
                }
                return feed.offerAddress
            } catch {
                if signalLost || LakePublications.isAccessInterrupted(error) {
                    interruptedNewsAt = generation
                }
                return nil
            }
        }
    }

    func retryNewsIfNeeded() {
        guard !signalLost, arrival != .loading,
              let interruptedNewsAt, interruptedNewsAt < signalRestorations else { return }
        if case .page(.offer) = arrival {
            guard UIApplication.shared.applicationState == .active else { return }
        } else if !active {
            return
        }
        guard let publications = refreshNews(), showingLaunchGuide else { return }
        let generation = signalRestorations
        offerRetry = Task { [weak self] in
            defer {
                if !Task.isCancelled { self?.offerRetry = nil }
            }
            guard let address = await publications.value, let self, !Task.isCancelled,
                  self.showingLaunchGuide, !self.signalLost, self.signalRestorations == generation else { return }
            let clock = ContinuousClock()
            let deadline = clock.now.advanced(by: Self.launchWindow)
            guard await CatchAttribution.askForConsent(until: deadline), !Task.isCancelled else { return }
            let destination = await LakeOfferDetails.resolveOffer(at: address, until: deadline)
            guard let destination, !Task.isCancelled, clock.now < deadline,
                  self.showingLaunchGuide, !self.signalLost, self.signalRestorations == generation else { return }
            self.launchOffer = destination
            self.presentRetriedOfferIfReady()
        }
    }

    private var showingLaunchGuide: Bool {
        arrival == .page(.fieldGuide) && pendingArrival != nil
    }

    private func presentRetriedOfferIfReady() {
        guard active, !signalLost, showingLaunchGuide, let launchOffer else { return }
        self.launchOffer = nil
        arrival = .page(.offer(launchOffer))
    }

    private func cancelOfferRetry() {
        offerRetry?.cancel()
        offerRetry = nil
        if showingLaunchGuide { launchOffer = nil }
    }

    func enter(_ archive: LakeArchive) {
        locations = archive.catalog.locations
        progress = archive.journal
        durable = progress
        archiveURL = archive.file
        arrival = hasFinishedIntro ? .home : .welcome
        updateAmbience()
        scheduleMira()
    }

    func completeIntroduction() {
        dismissMira()
        if arrival == .home, currentRoute == .tutorial {
            back(from: .tutorial)
        } else if arrival == .welcome {
            hasFinishedIntro = true
            defaults.set(true, forKey: "intro.complete")
            withAnimation(.easeInOut(duration: gentle ? 0.13 : 0.35)) {
                arrival = .home
            }
            updateAmbience()
            scheduleMira()
        }
    }

    private func canNavigate(from source: LakeRoute?) -> Bool {
        arrival == .home && active && currentRoute == source && !busy && failure == nil
    }

    func open(_ route: LakeRoute, from source: LakeRoute? = nil) {
        guard canNavigate(from: source), route != currentRoute else { return }
        dismissMira()
        if route == .map, path.isEmpty, let result = progress.pending, let stop = location(result.taskID) {
            lastResult = result
            mapFocus = stop.id
            path = [.map, .location(stop.id), progress.awaitingFinale ? .finale : .results]
            return
        }
        if let result = lastResult, currentRoute == .results {
            mapFocus = location(result.taskID)?.id
            switch route {
            case .map:
                path = [.map]
            case .postcard(let id):
                journalFocus = id
                path = [.journal, .postcard(id)]
            case .journal:
                journalFocus = location(result.taskID)?.id
                path = [.journal]
            default:
                path.append(route)
            }
            return
        }
        if case .location(let id) = route {
            mapFocus = id
        }
        if case .postcard(let id) = route {
            journalFocus = id
        }
        path.append(route)
    }

    func back(from source: LakeRoute) {
        guard canNavigate(from: source) else { return }
        dismissMira()
        if path.last == .finale {
            viewResults()
        } else {
            path.removeLast()
        }
    }

    func viewResults() {
        guard canNavigate(from: .finale) else { return }
        var update = progress
        update.awaitingFinale = false
        commit(update, for: .reveal)
    }

    func play(_ taskID: String, from route: LakeRoute? = nil) {
        guard canNavigate(from: route),
              let selected = task(taskID),
              let stop = location(taskID),
              unlocked(selected) else {
            return
        }
        dismissMira()
        preparing = true
        busy = true
        let source = path
        preparingScene = Task { [weak self] in
            let loaded = await LakeImageCache.prepare(stop.background, task: selected)
            guard let self, !Task.isCancelled else { return }
            self.preparingScene = nil
            self.preparing = false
            self.busy = false
            guard self.active, self.path == source else {
                LakeImageCache.releaseLandscape()
                return
            }
            guard loaded else {
                self.blockedTaskID = taskID
                self.showFailure(.image)
                return
            }
            var update = self.progress
            update.begin(selected, restarting: false)
            self.commit(update, for: .begin(taskID))
        }
    }

    func save(_ attempt: LakeAttempt) {
        guard !busy, failure == nil,
              let task = task(attempt.taskID),
              attempt.valid(for: task) else { return }
        var changed = progress
        guard changed.update(attempt) else { return }
        commit(changed, for: .update)
    }

    func finish(_ attempt: LakeAttempt) {
        guard !busy, failure == nil,
              let task = task(attempt.taskID),
              currentRoute == .play(task.id) else {
            return
        }
        var journal = progress
        guard let result = journal.complete(
            attempt,
            task: task,
            previousTotal: expeditionCount
        ) else { return }
        dismissMira()
        busy = true
        commit(journal, for: .finish(result))
    }

    func restart(_ taskID: String) {
        guard currentRoute == .play(taskID),
              let selected = task(taskID),
              !busy, failure == nil else { return }
        dismissMira()
        var journal = progress
        journal.begin(selected, restarting: true)
        commit(journal, for: .restart)
    }

    func resetProgress() {
        guard !busy, failure == nil else { return }
        dismissMira()
        commit(FieldJournal(), for: .reset)
    }

    func postcardPosition(_ locationID: String) -> CGFloat {
        progress.dividers[locationID] ?? 0.5
    }

    func savePostcard(_ locationID: String, position: CGFloat) {
        guard !busy, failure == nil,
              record(locationID + ".night").completed,
              position.isFinite else { return }
        var update = progress
        update.dividers[locationID] = min(1, max(0, position))
        guard update != progress else { return }
        commit(update, for: .update)
    }

    private enum Change {
        case begin(String)
        case update
        case finish(LakeResult)
        case restart
        case reset
        case reveal
        case clear
    }

    private struct JournalTransaction {
        let value: FieldJournal
        let change: Change
    }

    private func commit(_ value: FieldJournal, for change: Change) {
        guard let archiveURL else { return }
        do {
            try LakeArchive.write(value, to: archiveURL)
            durable = value
            progress = value
            failedWrite = nil
            failure = nil
            switch change {
            case .begin(let key):
                guard let stop = location(key) else { return }
                if path.last == .results {
                    mapFocus = stop.id
                    path = [.map, .location(stop.id), .play(key)]
                } else {
                    path.append(.play(key))
                }
            case .finish(let result):
                present(result)
            case .reset:
                lastResult = nil
                mapFocus = nil
                journalFocus = nil
                showNotice("Progress reset.")
            case .reveal:
                if !path.isEmpty {
                    path = Array(path.dropLast()) + [.results]
                }
            case .clear:
                lastResult = nil
            case .restart, .update:
                break
            }
        } catch {
            failedWrite = JournalTransaction(value: value, change: change)
            busy = false
            switch change {
            case .finish:
                showFailure(.finish)
            case .reset:
                showFailure(.reset)
            case .update:
                progress = value
                showFailure(.write)
            default:
                showFailure(.write)
            }
        }
    }

    private func present(_ result: LakeResult) {
        lastResult = result
        let isAward = result.isFirst && task(result.taskID)?.mode != .day
        cue(isAward ? .badge : .win)
        outcomeDelay?.cancel()
        outcomeDelay = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(430))
            } catch {
                return
            }
            guard let self, !Task.isCancelled else { return }
            self.busy = false
            guard self.currentRoute == .play(result.taskID),
                  let stop = self.location(result.taskID) else { return }
            self.mapFocus = stop.id
            let destination: LakeRoute = result.finale ? .finale : .results
            self.path = [.map, .location(stop.id), destination]
        }
    }

    private func showFailure(_ reason: LakeFailure) {
        dismissMira()
        failure = reason
        cue(.error)
    }

    func retry() {
        guard failure != nil, !busy else { return }
        if let key = blockedTaskID {
            blockedTaskID = nil
            failure = nil
            play(key, from: currentRoute)
        } else if let write = failedWrite {
            if case .finish = write.change {
                busy = true
            }
            commit(write.value, for: write.change)
        }
    }

    func discardWrite() {
        guard failure != nil, !busy else { return }
        failure = nil
        blockedTaskID = nil
        failedWrite = nil
        busy = false
        progress = durable
        if let route = currentRoute, case .play = route {
            back(from: route)
        }
    }

    private func destinationChanged(previous: LakeRoute?) {
        dismissMira()
        touchedBoard = false
        selectedHelp = 0
        if case .play = previous { LakeImageCache.releaseLandscape() }
        if previous == .results, path.last != .results, progress.pending != nil {
            var next = progress
            next.pending = nil
            next.awaitingFinale = false
            commit(next, for: .clear)
        }
        if previous == .finale, path.last != .results && path.last != .finale,
           progress.awaitingFinale {
            var next = progress
            next.awaitingFinale = false
            commit(next, for: .reveal)
        }
        updateAmbience()
        scheduleMira()
    }

    private func showNotice(_ title: String) {
        noticeDelay?.cancel()
        notice = title
        noticeDelay = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled {
                self?.notice = nil
            }
        }
    }

    func cue(_ event: LakeCue) {
        guard active else { return }
        soundscape.respond(event, sound: sound, haptics: haptics)
    }

    func sceneActivity(_ phase: ScenePhase) {
        let foreground = phase == .active
        guard foreground != active else { return }
        active = foreground
        if foreground {
            presentRetriedOfferIfReady()
            retryNewsIfNeeded()
            updateAmbience()
            scheduleMira()
        } else {
            dismissMira()
            if preparing {
                preparingScene?.cancel()
                preparingScene = nil
                preparing = false
                busy = false
            }
            soundscape.silence()
        }
    }

    private func updateAmbience() {
        let wind: Bool
        switch currentRoute {
        case nil, .map, .postcard:
            wind = true
        default:
            wind = false
        }
        soundscape.ambience(active && arrival == .home && sound && wind)
    }

    func scheduleMira() {
        tipDelay?.cancel()
        if case .play = currentRoute, touchedBoard { return }
        guard guide, active, !busy, failure == nil,
              let context = MiraTip.context(in: self),
              !visited.contains(context.key) else { return }
        tipDelay = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(720))
            } catch { return }
            guard let self, self.guide, self.active, self.failure == nil, !self.busy,
                  self.tip == nil, !self.visited.contains(context.key),
                  MiraTip.context(in: self)?.key == context.key else {
                return
            }
            self.tip = context
            if context.target == "score" { self.selectedHelp = 1 }
        }
    }

    func askMira() {
        tipDelay?.cancel()
        guard !busy, failure == nil else { return }
        if tip != nil {
            cue(.tap)
            dismissMira()
        } else {
            tip = MiraTip.context(in: self, request: selectedHelp)
            if case .play = currentRoute {
                selectedHelp = (selectedHelp + 1) % 3
            }
            cue(.mira)
        }
    }

    func abandonTip() {
        tipDelay?.cancel()
        tip = nil
    }

    func dismissMira() {
        if case .play = currentRoute { touchedBoard = true }
        tipDelay?.cancel()
        if let tip {
            visited.insert(tip.key)
            defaults.set(Array(visited), forKey: "mira.visited")
            self.tip = nil
        }
    }
}

extension LakeOfferDetails {
    fileprivate static func resolveOffer(at address: URL, until launchDeadline: ContinuousClock.Instant) async -> URL? {
        let clock = ContinuousClock()
        let deadline = min(launchDeadline, clock.now.advanced(by: .seconds(5)))
        var attribution = await CatchAttribution.campaign()
        var failures = 0
        while !Task.isCancelled && clock.now < launchDeadline {
            if attribution == nil { attribution = await CatchAttribution.campaign() }
            guard !Task.isCancelled, clock.now < launchDeadline else { return nil }
            async let identifier = CatchAttribution.identifier()
            async let registration: Void = FishingAppDelegate.prepareNotificationDelivery()
            let (userID, _) = await (identifier, registration)
            guard !Task.isCancelled, clock.now < launchDeadline else { return nil }
            let details = Self(
                guid: CatchAttribution.deviceID, token: FishingAppDelegate.fcmDeliveryID, userid: userID,
                network: attribution?.source, campaign: attribution?.campaign,
                adgroup: attribution?.adgroup, creative: attribution?.creative
            )
            switch await details.submit(to: address) {
            case .success(let destination):
                return destination
            case .failure(let failure):
                guard failure.allowsRetry, !Task.isCancelled, clock.now < deadline else { return nil }
                failures += 1
                let delay = min(2, 0.4 * Double(failures))
                do { try await Task.sleep(for: .seconds(delay)) } catch { return nil }
                guard clock.now < deadline else { return nil }
            }
        }
        return nil
    }

    private func submit(to address: URL) async -> Result<URL?, Failure> {
        guard let submission = try? makeOfferSubmission(to: address) else { return .failure(.invalidSubmission) }
        do {
            let (data, reply) = try await URLSession.shared.data(for: submission)
            guard let metadata = reply as? HTTPURLResponse else { return .failure(.unexpectedStatus(nil)) }
            guard (200..<300).contains(metadata.statusCode) else { return .failure(.unexpectedStatus(metadata.statusCode)) }
            if data.isEmpty, metadata.statusCode == 204 || metadata.statusCode == 205 { return .success(nil) }
            return Self.destination(from: data)
        } catch is CancellationError {
            return .failure(.cancelled)
        } catch let error as URLError {
            switch error.code {
            case .cancelled: return .failure(.cancelled)
            case .timedOut: return .failure(.timedOut)
            case .notConnectedToInternet, .dataNotAllowed: return .failure(.signalLost)
            default: return .failure(.deliveryFailure(error.errorCode))
            }
        } catch {
            return .failure(.deliveryFailure((error as NSError).code))
        }
    }
}
