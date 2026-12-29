import SwiftUI

struct MiraTip: Equatable {
    let key: String
    let target: String
    let text: String

    private init(_ key: String, _ target: String, _ text: String) {
        self.key = key
        self.target = target
        self.text = text
    }

    static func context(in game: LakeGame, request: Int = 0) -> MiraTip? {
        if game.showingTutorial {
            let number = game.arrival == .welcome ? game.introPage : game.replayPage
            let line: String
            switch PracticeLesson(number: number) {
            case .compare: line = "Look below the crate. Tap the red fish on the right."
            case .zoom: line = "Zoom in, then drag to explore both views."
            case .hint: line = "Hints are free to try here. Tap to finish the find."
            case .lantern: line = "Drag the light from one fish to the other."
            case .memory: line = "Switch to Search when you’re ready. Study is always here."
            }
            return Self("lesson.\(number)", "practice", line)
        }
        guard game.arrival == .home else { return nil }
        switch game.currentRoute {
        case nil:
            if game.currentAttempt != nil {
                return Self("home.return", "continue", "Your last search is right here.")
            }
            return Self("home", "explore", "Pick any shore to begin.")
        case .map:
            return Self("map", "firstStop", "All twelve shores are open by day.")
        case .location(let key):
            if !game.record(key + ".day").completed {
                return Self("visit.day", "day", "Start with Day here. Find six changes to open Night.")
            }
            if game.record(key + ".night").completed {
                return Self("visit.again", "night", "Replay Night or choose a challenge below.")
            }
            return Self("visit.night", "night", "Visit after dark to collect a postcard.")
        case .play(let key):
            guard let task = game.task(key) else { return nil }
            switch task.mode {
            case .day, .night:
                let session = "play." + task.mode.rawValue
                if request == 1 {
                    return Self(session, "zoom", "Zoom here to move both pictures together.")
                }
                if request == 2 {
                    let line = game.record(key).attempt?.activeHint == nil
                        ? "Hint points to a change. Find it yourself to keep your hint count low."
                        : "Tap Hint again to return to the same spot at no extra cost."
                    return Self(session, "hint", line)
                }
                return Self(session, "score", "Each find fills a mark. Find all six to finish.")
            case .lantern:
                if (game.record(key).attempt?.zoom ?? 1) <= 1 {
                    return Self("play.lantern", "light", "Drag to move the light. Zoom in to unlock Pan.")
                }
                return Self("play.lantern", "light", "Light moves the beam. Pan moves both pictures.")
            case .memory:
                return Self("play.memory", "memory", "Switch back to Study whenever you need it.")
            }
        case .journal:
            if game.count(.night) == 0 {
                return Self("album.empty", "album", "Complete a night visit to add its postcard here.")
            }
            return Self("album", "album", "Open a postcard to see both sides of the lake.")
        case .postcard:
            return Self("postcard", "slider", "Slide to bring night across the lake.")
        case .progress:
            return Self("progress", "scores", "The two challenges have their own progress.")
        case .help:
            return Self("help", "lesson", "Try all five lessons again without changing your score.")
        case .settings:
            return Self("settings", "guide", "Choose when you’d like my help. You can always ask me.")
        case .finale:
            return Self("finale", "final", "All twelve shores, by day and by night. See your last find.")
        case .results:
            guard let result = game.lastResult, let task = game.task(result.taskID) else { return nil }
            let line: String
            switch task.mode {
            case .day:
                line = result.isFirst ? "Night is open. Try the same shore after dark." : "Visit this shore after dark."
            case .night:
                line = result.isFirst ? "Open your new postcard." : "See this shore in your journal."
            case .lantern, .memory:
                line = result.isFirst ? "See your new badge in the journal." : "See your badges in the journal."
            }
            return Self("results." + task.mode.rawValue, "reward", line)
        case .tutorial:
            return nil
        }
    }
}

struct MiraAnchors: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }

    static func reduce(
        value: inout [String: Anchor<CGRect>],
        nextValue: () -> [String: Anchor<CGRect>]
    ) {
        value.merge(nextValue()) { _, latest in latest }
    }
}

extension View {
    @ViewBuilder
    func dismissGuideOnScroll(_ game: LakeGame) -> some View {
        if #available(iOS 18.0, *) {
            onScrollPhaseChange { _, phase in
                if phase == .interacting { game.dismissMira() }
            }
        } else {
            simultaneousGesture(
                DragGesture(minimumDistance: 12).onChanged { value in
                    if abs(value.translation.height) > abs(value.translation.width) {
                        game.dismissMira()
                    }
                },
                including: game.tip == nil ? .subviews : .all
            )
        }
    }

    func miraTarget(_ key: String) -> some View {
        miraAnchor(key).miraFocus(key)
    }

    func miraAnchor(_ key: String) -> some View {
        transformAnchorPreference(key: MiraAnchors.self, value: .bounds) { anchors, frame in
            anchors[key] = frame
        }
    }

    func miraFocus(_ key: String?) -> some View {
        modifier(MiraTarget(name: key))
    }
}

private struct MiraTarget: ViewModifier {
    @Environment(LakeGame.self) private var game
    @AccessibilityFocusState private var focused: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    let name: String?

    func body(content: Content) -> some View {
        content
            .accessibilityFocused($focused)
            .onChange(of: game.tip) { old, new in
                if let name, voiceOver, new == nil, old?.target == name, game.failure == nil {
                    focused = true
                }
            }
    }
}
