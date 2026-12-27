import SwiftUI

struct LakeProgressView: View {
    @Environment(LakeGame.self) private var game
    @State private var expanded = Set<String>()

    private var visits: [LakeRecord] {
        game.locations.flatMap { stop in
            [game.record(stop.task(.day).id), game.record(stop.task(.night).id)]
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            LakeHeader("Progress")
            FieldScroll {
                VStack(alignment: .leading, spacing: 22) {
                    ProgressSummary(
                        title: "Expedition",
                        total: game.expeditionCount,
                        modes: [.day, .night],
                        accent: .copper
                    )
                    visitDetails
                    FieldSeparator()
                    ProgressSummary(
                        title: "Challenges",
                        total: game.challengeCount,
                        modes: [.lantern, .memory],
                        accent: .aurora
                    )
                    .fieldTarget("scores")
                    records
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 28)
            }
        }
    }

    private var visitDetails: some View {
        let records = visits
        return VStack(spacing: 12) {
            ProgressStatistic(
                title: "Completed without hints",
                value: records.filter { $0.bestHints == 0 }.count,
                symbol: "checkmark.seal"
            )
            ProgressStatistic(
                title: "In progress",
                value: records.filter { $0.attempt != nil }.count,
                symbol: "circle.dotted"
            )
        }
    }

    private var records: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Locations")
                .font(.system(.title2, design: .serif, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 8)
                .padding(.bottom, 12)
            ForEach(game.locations) { stop in
                FieldSeparator()
                LocationStatistics(stop: stop, expanded: expanded.contains(stop.id)) {
                    game.dismissMira()
                    game.cue(.select)
                    withAnimation(game.gentle ? .easeOut(duration: 0.12) : .snappy(duration: 0.22)) {
                        if expanded.contains(stop.id) {
                            expanded.remove(stop.id)
                        } else {
                            expanded.insert(stop.id)
                        }
                    }
                }
            }
        }
    }
}

private struct ProgressSummary: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.dynamicTypeSize) private var type
    let title: String
    let total: Int
    let modes: [LakeMode]
    let accent: Color

    var body: some View {
        let layout = type >= .xxLarge
            ? AnyLayout(VStackLayout(alignment: .center, spacing: 14))
            : AnyLayout(HStackLayout(spacing: 18))
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(.title2, design: .serif, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            layout {
                SurveyCount(value: total, accent: accent)
                VStack(spacing: 14) {
                    ForEach(modes, id: \.self) { mode in
                        modeProgress(mode)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func modeProgress(_ mode: LakeMode) -> some View {
        let count = game.count(mode)
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 6))
        return VStack(spacing: 6) {
            layout {
                HStack(spacing: 6) {
                    StopModeSymbol(mode: mode, size: 20)
                    Text(mode.title)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                FieldCounter(count: count, total: game.locations.count)
            }
            HStack(spacing: 3) {
                ForEach(game.locations) { location in
                    let obtained = game.record(location.task(mode).id).completed
                    Capsule()
                        .fill(obtained ? accent : Color.frost.opacity(0.26))
                        .frame(maxWidth: .infinity)
                        .frame(height: obtained ? 6 : 3)
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(mode.title)
        .accessibilityValue("\(count) of \(game.locations.count)")
    }
}

private struct SurveyCount: View {
    @Environment(LakeGame.self) private var game
    @State private var introduced = false
    @Environment(\.dynamicTypeSize) private var type
    let value: Int
    let accent: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.deepIce.opacity(0.79))
            Circle()
                .stroke(Color.frost.opacity(0.2), lineWidth: 3)
            SurveyDial(divisions: 48)
                .stroke(Color.frost.opacity(0.62), lineWidth: 0.9)
                .padding(6)
            Circle()
                .trim(from: 0, to: introduced ? CGFloat(value) / 24 : 0)
                .stroke(accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: accent.opacity(0.42), radius: 5)
            FieldCounter(count: value, total: 24)
                .foregroundStyle(accent)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .minimumScaleFactor(0.8)
        }
        .frame(width: type >= .xxLarge ? 148 : 94, height: type >= .xxLarge ? 148 : 94)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) of 24")
        .onAppear {
            withAnimation(game.gentle ? nil : .smooth(duration: 0.52)) {
                introduced = true
            }
        }
    }
}

private struct ProgressStatistic: View {
    let title: String
    let value: Int
    let symbol: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(Color.aurora)
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Color.frost)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Text(verbatim: String(value))
                .font(.headline.monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }
}

private struct LocationStatistics: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.dynamicTypeSize) private var type
    let stop: LakeLocation
    let expanded: Bool
    let toggle: () -> Void

    private var completed: Int {
        stop.tasks.filter { game.record($0.id).completed }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: toggle) {
                HStack(spacing: 10) {
                    StopNumber(location: stop)
                    Text(stop.name)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    if !type.isAccessibilitySize {
                        FieldCounter(count: completed, total: stop.tasks.count)
                            .foregroundStyle(Color.frost)
                    }
                    Image(systemName: "chevron.down")
                        .font(.subheadline.weight(.semibold))
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                        .foregroundStyle(Color.copper)
                }
                .padding(.vertical, 16)
                .contentShape(Rectangle())
            }
            .buttonStyle(LakePressStyle())
            .accessibilityLabel(stop.name)
            .accessibilityValue("\(completed) of \(stop.tasks.count) tasks complete. \(expanded ? "Expanded" : "Collapsed")")
            VStack(alignment: .leading, spacing: 0) {
                if expanded {
                    VStack(spacing: 16) {
                        ForEach(stop.tasks) { entry in
                            RecordDetails(
                                task: entry,
                                record: game.record(entry.id),
                                available: game.unlocked(entry)
                            )
                        }
                        LakeAction("View Location", icon: "btnMap", primary: false, cue: .map) {
                            game.open(.location(stop.id))
                        }
                    }
                    .padding(.bottom, 20)
                    .transition(.opacity)
                }
            }
            .clipped()
        }
    }
}

private struct RecordDetails: View {
    @Environment(\.dynamicTypeSize) private var type
    @Environment(LakeGame.self) private var game
    let task: LakeTask
    let record: LakeRecord
    let available: Bool

    private var state: String {
        if !available { return "Locked" }
        if record.attempt != nil { return record.completed ? "Replaying" : "In progress" }
        return record.completed ? "Completed" : "Available"
    }

    var body: some View {
        let layout = type >= .xLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 8))
        VStack(alignment: .leading, spacing: 6) {
            layout {
                HStack {
                    StopModeSymbol(mode: task.mode, size: 20)
                    Text(task.mode.title)
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                }
                Text(state)
                    .foregroundStyle(record.completed ? Color.aurora : Color.frost)
                    .font(.caption.weight(.medium))
            }
            if game.location(task.id)?.name != task.title {
                Text(task.title)
                    .font(.system(.body, design: .serif))
            }
            if let attempt = record.attempt {
                Text("Found \(attempt.found.count)/\(task.total) · Hints \(attempt.hints)")
                    .foregroundStyle(Color.copper)
                    .font(.subheadline.monospacedDigit())
            }
            let best = record.bestHints.map { String($0) } ?? "—"
            Text("Best \(best) · Completions \(record.completions)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(Color.frost)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 14)
        .overlay(alignment: .leading) {
            Capsule()
                .fill(record.completed ? Color.aurora.opacity(0.6) : Color.frost.opacity(0.22))
                .frame(width: 2)
        }
        .accessibilityElement(children: .combine)
    }
}
