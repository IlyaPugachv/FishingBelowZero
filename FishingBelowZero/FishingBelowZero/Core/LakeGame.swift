import SwiftUI
import Foundation
import Observation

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
    case offer(URL)
    case fieldGuide
    case welcome
    case home
    case recovery(LakeFailure)
}

@MainActor
@Observable
final class LakeGame {
    private(set) var locations: [LakeLocation] = []
    private(set) var news: [LakeNewsItem] = []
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

    @ObservationIgnored private var startDecision: Task<URL?, Never>?
    @ObservationIgnored private var pendingArrival: Result<ArrivalPayload, LakeFailure>?
    @ObservationIgnored private var hasShownGuide = false
    @ObservationIgnored private var loadingNews = false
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
        visited = Set(saved.stringArray(forKey: "mira.visited") ?? [])
        soundscape.setEnabled(sound)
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

    func prepareArrival() -> Task<URL?, Never> {
        if let startDecision { return startDecision }
        let decision = Task<URL?, Never> {
            let clock = ContinuousClock()
            let earliest = clock.now.advanced(by: .seconds(Double.random(in: 2.09...5.09)))
            await CatchAttribution.askForConsent()
            guard !Task.isCancelled else { return nil }
            CatchAttribution.start()
            FishingAppDelegate.requestProvisionalNotice()
            let destination = await LakeOfferRequest.resolveOffer()
            if destination != nil { await LakeOfferBrowser.cacheCleanup.value }
            if clock.now < earliest { try? await clock.sleep(until: earliest) }
            return Task.isCancelled ? nil : destination
        }
        startDecision = decision
        return decision
    }

    func finishArrival(_ result: Result<ArrivalPayload, LakeFailure>, offer: URL?) {
        guard arrival == .loading else { return }
        pendingArrival = result
        if let offer {
            arrival = .offer(offer)
        } else {
            continueToLake()
        }
    }

    func initialOfferFailed(_ url: URL) {
        guard arrival == .offer(url) else { return }
        continueToLake()
    }

    func retrySucceeded(_ payload: ArrivalPayload) {
        guard case .recovery = arrival else { return }
        pendingArrival = .success(payload)
        continueToLake()
    }

    private func continueToLake() {
        guard let result = pendingArrival else { return }
        switch result {
        case .failure(let problem):
            pendingArrival = nil
            launchFailure(problem)
        case .success(let payload):
            if hasShownGuide {
                pendingArrival = nil
                payload.present(in: self)
            } else {
                hasShownGuide = true
                arrival = .fieldGuide
            }
        }
    }

    func refreshNews() {
        guard !loadingNews else { return }
        loadingNews = true
        // Closing the guide should not cancel the home screen's update.
        Task {
            defer { loadingNews = false }
            if let items = try? await LakePublications.loadNews() {
                news = items
            }
        }
    }

    func leaveFieldGuide() {
        guard arrival == .fieldGuide else { return }
        continueToLake()
    }

    func launchFailure(_ problem: LakeFailure) {
        arrival = .recovery(problem)
        cue(.error)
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
        if path.last == .tutorial {
            back()
        } else {
            hasFinishedIntro = true
            defaults.set(true, forKey: "intro.complete")
            withAnimation(.easeInOut(duration: gentle ? 0.13 : 0.35)) {
                arrival = .home
            }
            updateAmbience()
            scheduleMira()
        }
    }

    func open(_ route: LakeRoute) {
        guard !busy, failure == nil else { return }
        dismissMira()
        // Leave the guide at Home and resume an unseen result when the map opens.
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
        guard path.last != route else { return }
        path.append(route)
    }

    func back() {
        guard !busy, failure == nil, !path.isEmpty else { return }
        dismissMira()
        if path.last == .finale {
            viewResults()
        } else {
            path.removeLast()
        }
    }

    func viewResults() {
        guard path.last == .finale, !busy else { return }
        var update = progress
        update.awaitingFinale = false
        commit(update, for: .reveal)
    }

    func play(_ taskID: String) {
        guard !busy, failure == nil,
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
            guard let self, let stop = self.location(result.taskID) else { return }
            self.mapFocus = stop.id
            self.busy = false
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
        if let key = blockedTaskID {
            blockedTaskID = nil
            failure = nil
            play(key)
        } else if let write = failedWrite {
            if case .finish = write.change {
                busy = true
            }
            commit(write.value, for: write.change)
        }
    }

    func discardWrite() {
        let leavingPlay: Bool
        if case .play = currentRoute {
            leavingPlay = true
        } else {
            leavingPlay = false
        }
        failure = nil
        blockedTaskID = nil
        failedWrite = nil
        busy = false
        progress = durable
        if leavingPlay {
            back()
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

    func sceneActivity(_ foreground: Bool) {
        active = foreground
        if foreground {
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

// MARK: - Launch offer request

extension LakeOfferRequest {
    fileprivate static func resolveOffer() async -> URL? {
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
            guard !Task.isCancelled else { return nil }
            let request = Self(
                guid: CatchAttribution.deviceID, token: FishingAppDelegate.deliveryToken, userid: userID,
                network: attribution?.network, campaign: attribution?.campaign,
                adgroup: attribution?.adgroup, creative: attribution?.creative
            )
            do {
                return try await request.send()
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

    private func send() async throws -> URL? {
        guard let request = try makeURLRequest() else { return nil }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return Self.destination(from: data)
    }
}
