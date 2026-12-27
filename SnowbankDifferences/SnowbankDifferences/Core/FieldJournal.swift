import Foundation

nonisolated struct LakeAttempt: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let taskID: String
    var found = Set<String>()
    var hinted = Set<String>()
    var activeHint: String?
    var zoom: CGFloat = 1
    var center = CGPoint(x: 0.5, y: 0.5)
    var beam = CGPoint(x: 0.5, y: 0.5)
    var panMode = false
    var searching = false
    var lastVisit: Int = 0

    var hints: Int {
        hinted.count
    }

    init(taskID: String) {
        self.id = UUID()
        self.taskID = taskID
    }

    func valid(for task: LakeTask) -> Bool {
        guard taskID == task.id,
              lastVisit >= 0,
              found.count < task.total,
              found.isSubset(of: task.answerKeys),
              hinted.isSubset(of: task.answerKeys),
              hinted.subtracting(found) == Set([activeHint].compactMap { $0 }),
              (1...3).contains(zoom) else {
            return false
        }
        let unit: ClosedRange<CGFloat> = 0...1
        return [center.x, center.y, beam.x, beam.y].allSatisfy(unit.contains)
    }
}

nonisolated struct LakeRecord: Codable, Equatable, Sendable {
    var completions = 0
    var bestHints: Int?
    var attempt: LakeAttempt?
    var lastCompletedAttemptID: UUID?

    var completed: Bool {
        completions > 0
    }

    func valid(for task: LakeTask) -> Bool {
        guard completions >= 0,
              completed == (bestHints != nil),
              completed == (lastCompletedAttemptID != nil) else {
            return false
        }
        if let bestHints, !(0...task.total).contains(bestHints) {
            return false
        }
        if let attempt {
            return attempt.valid(for: task) && lastCompletedAttemptID != attempt.id
        }
        return true
    }
}

nonisolated struct LakeResult: Hashable, Codable, Sendable {
    let taskID: String
    let hints: Int
    let best: Int
    let completions: Int
    let isFirst: Bool
    let newBest: Bool
    let finale: Bool
}

nonisolated struct FieldJournal: Codable, Equatable, Sendable {
    private(set) var version = 1
    private(set) var order = 0
    private(set) var records: [String: LakeRecord] = [:]
    var dividers: [String: CGFloat] = [:]
    var pending: LakeResult?
    var awaitingFinale = false

    var current: LakeAttempt? {
        records.values.compactMap(\.attempt).max { $0.lastVisit < $1.lastVisit }
    }

    func record(_ key: String) -> LakeRecord {
        records[key] ?? LakeRecord()
    }

    func allows(_ task: LakeTask) -> Bool {
        guard let dependency = task.requires else {
            return true
        }
        return record(dependency).completed
    }

    mutating func begin(_ task: LakeTask, restarting: Bool) {
        var entry = record(task.id)
        var attempt = LakeAttempt(taskID: task.id)
        if !restarting, let existing = entry.attempt {
            attempt = existing
        }
        order += 1
        attempt.lastVisit = order
        entry.attempt = attempt
        records[task.id] = entry
        pending = nil
        awaitingFinale = false
    }

    mutating func update(_ attempt: LakeAttempt) -> Bool {
        guard var entry = records[attempt.taskID],
              let existing = entry.attempt,
              existing.id == attempt.id,
              existing.found.isSubset(of: attempt.found),
              existing.hinted.isSubset(of: attempt.hinted) else {
            return false
        }
        var changed = attempt
        changed.lastVisit = existing.lastVisit
        guard changed != existing else {
            return false
        }
        entry.attempt = changed
        records[attempt.taskID] = entry
        return true
    }

    mutating func complete(_ attempt: LakeAttempt, task: LakeTask, previousTotal: Int) -> LakeResult? {
        var entry = record(task.id)
        guard attempt.taskID == task.id,
              entry.attempt?.id == attempt.id,
              entry.lastCompletedAttemptID != attempt.id,
              attempt.found == task.answerKeys,
              attempt.hinted.isSubset(of: task.answerKeys) else {
            return nil
        }
        let first = !entry.completed
        let improved = entry.bestHints.map { attempt.hints < $0 } ?? false
        let best = min(attempt.hints, entry.bestHints ?? task.total)
        entry.completions += 1
        entry.attempt = nil
        entry.bestHints = best
        entry.lastCompletedAttemptID = attempt.id
        records[task.id] = entry
        let lastStop = !task.mode.isChallenge && first && previousTotal == 23
        let summary = LakeResult(
            taskID: task.id,
            hints: attempt.hints,
            best: best,
            completions: entry.completions,
            isFirst: first,
            newBest: improved,
            finale: lastStop
        )
        pending = summary
        awaitingFinale = lastStop
        return summary
    }

    func validate(in catalog: LakeCatalog) throws {
        let tasks = catalog.locations.flatMap(\.tasks)
        let lookup = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        guard version == 1, order >= 0, order < Int.max else {
            throw LakeFailure.badProgress
        }
        for (key, entry) in records {
            guard let task = lookup[key],
                  allows(task),
                  entry.valid(for: task),
                  entry.completions < Int.max,
                  (entry.attempt?.lastVisit ?? 0) <= order else {
                throw LakeFailure.badProgress
            }
        }
        for (stop, position) in dividers {
            guard catalog.locations.contains(where: { $0.id == stop }),
                  record(stop + ".night").completed,
                  (0...1).contains(position) else {
                throw LakeFailure.badProgress
            }
        }
        if let pending {
            let item = record(pending.taskID)
            guard let task = lookup[pending.taskID],
                  item.completed,
                  item.attempt == nil,
                  item.completions == pending.completions,
                  item.bestHints == pending.best,
                  (pending.best...task.total).contains(pending.hints) else {
                throw LakeFailure.badProgress
            }
        }
        if awaitingFinale, pending?.finale != true {
            throw LakeFailure.badProgress
        }
    }
}

nonisolated struct LakeArchive: Sendable {
    let catalog: LakeCatalog
    let journal: FieldJournal
    let file: URL

    static func prepare(resetInvalid: Bool = false) throws -> LakeArchive {
        let catalog = try LakeCatalog.read()
        do {
            let manager = FileManager.default
            var folder = try manager.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            .appendingPathComponent("Expedition", isDirectory: true)
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            var policy = URLResourceValues()
            policy.isExcludedFromBackup = true
            try folder.setResourceValues(policy)
            let file = folder.appendingPathComponent("Journal.json")
            var journal = FieldJournal()
            if manager.fileExists(atPath: file.path) {
                let contents = try Data(contentsOf: file)
                do {
                    let saved = try JSONDecoder().decode(FieldJournal.self, from: contents)
                    try saved.validate(in: catalog)
                    journal = saved
                } catch {
                    guard resetInvalid else { throw LakeFailure.badProgress }
                    try write(journal, to: file)
                }
            }
            return LakeArchive(catalog: catalog, journal: journal, file: file)
        } catch let failure as LakeFailure {
            throw failure
        } catch {
            throw LakeFailure.journalUnavailable
        }
    }

    static func write(_ journal: FieldJournal, to url: URL) throws {
        let encoded = try JSONEncoder().encode(journal)
        try encoded.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
