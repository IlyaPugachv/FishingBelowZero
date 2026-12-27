import Foundation

nonisolated enum LakeMode: String, Codable, Hashable, CaseIterable, Sendable {
    case day
    case night
    case lantern
    case memory

    var title: String {
        switch self {
        case .day: "Day"
        case .night: "Night"
        case .lantern: "Lantern Hunt"
        case .memory: "Frozen Memory"
        }
    }

    var isChallenge: Bool {
        self == .lantern || self == .memory
    }

    var total: Int {
        isChallenge ? 3 : 6
    }

    var predecessor: LakeMode? {
        switch self {
        case .day: nil
        case .night: .day
        case .lantern, .memory: .night
        }
    }
}

nonisolated struct LakeProp: Decodable, Hashable, Sendable {
    let item: String
    let box: [CGFloat]
}

nonisolated struct LakeDifference: Identifiable, Decodable, Hashable, Sendable {
    let id: String
    let item: String
    let box: [CGFloat]
    let kind: String
    let label: String
    let a: String?
    let b: String?
    let overlayItems: [String]?
}

nonisolated struct LakeTask: Identifiable, Decodable, Hashable, Sendable {
    let id: String
    let mode: LakeMode
    let modeName: String
    let title: String
    let difficulty: String
    let requires: String?
    let light: String
    let common: [LakeProp]
    let differences: [LakeDifference]

    var total: Int {
        differences.count
    }

    var answerKeys: Set<String> {
        Set(differences.map(\.id))
    }
}

nonisolated struct LakePostcard: Decodable, Hashable, Sendable {
    let id: String
    let caption: String
}

nonisolated struct LakeLocation: Identifiable, Decodable, Hashable, Sendable {
    let id: String
    let name: String
    let background: String
    let mapPoint: [CGFloat]
    let postcard: LakePostcard
    let tasks: [LakeTask]

    func task(_ mode: LakeMode) -> LakeTask {
        switch mode {
        case .day: tasks[0]
        case .night: tasks[1]
        case .lantern: tasks[2]
        case .memory: tasks[3]
        }
    }
}

nonisolated enum LakeFailure: Error, Equatable, Sendable {
    case noScenes
    case badProgress
    case journalUnavailable
    case late
    case write
    case finish
    case reset
    case image

    var message: String {
        switch self {
        case .noScenes, .image: "Some scenes are unavailable."
        case .badProgress: "Your saved progress could not be opened."
        case .journalUnavailable: "Your journal is unavailable. Try again when you can access your files."
        case .late: "The lake is taking longer to open."
        case .write: "Your progress couldn’t be saved."
        case .finish: "Your result couldn’t be saved."
        case .reset: "Progress couldn’t be reset."
        }
    }
}

nonisolated struct LakeCatalog: Decodable, Sendable {
    let schemaVersion: Int
    let locations: [LakeLocation]
    let atlasOrder: [String: [String]]
    let interfaceArt: [String]
    let buttonArt: [String]

    static func read() throws -> LakeCatalog {
        guard let url = Bundle.main.url(forResource: "content", withExtension: "json"),
              let source = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(Self.self, from: source) else {
            throw LakeFailure.noScenes
        }
        try catalog.validate()
        return catalog
    }

    private func validate() throws {
        let artwork = Set(atlasOrder.values.flatMap { $0 })
        guard schemaVersion == 1,
              locations.count == 12,
              Set(locations.map(\.id)).count == 12,
              Set(locations.map { $0.postcard.id }).count == 12,
              artwork.count == 64,
              atlasOrder.count == 4,
              atlasOrder.values.allSatisfy({ $0.count == 16 }),
              interfaceArt.count == 4,
              buttonArt.count == 8 else {
            throw LakeFailure.noScenes
        }
        var unique = Set<String>()
        for location in locations {
            guard location.mapPoint.count == 2,
                  location.mapPoint.allSatisfy({ (0...1).contains($0) }),
                  location.tasks.map(\.mode) == LakeMode.allCases else {
                throw LakeFailure.noScenes
            }
            for task in location.tasks {
                let key = location.id + "." + task.mode.rawValue
                let dependency = task.mode.predecessor.map { location.id + "." + $0.rawValue }
                guard task.id == key,
                      task.requires == dependency,
                      task.modeName == task.mode.title,
                      task.total == task.mode.total,
                      task.common.allSatisfy({ artwork.contains($0.item) && Self.valid($0.box) }) else {
                    throw LakeFailure.noScenes
                }
                for answer in task.differences {
                    guard answer.id.hasPrefix(key + "."),
                          unique.insert(answer.id).inserted,
                          artwork.contains(answer.item),
                          Set(answer.overlayItems ?? []).isSubset(of: artwork),
                          Self.valid(answer.box),
                          answer.a != answer.b else {
                        throw LakeFailure.noScenes
                    }
                }
            }
        }
        guard unique.count == 216 else {
            throw LakeFailure.noScenes
        }
    }

    private static func valid(_ box: [CGFloat]) -> Bool {
        guard box.count == 4, box.allSatisfy({ $0.isFinite && $0 >= 0 }) else {
            return false
        }
        return box[2] > 0 && box[3] > 0 &&
            box[0] + box[2] <= 1 && box[1] + box[3] <= 1
    }
}
