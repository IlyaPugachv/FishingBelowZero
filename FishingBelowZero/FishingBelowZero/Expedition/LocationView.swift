import SwiftUI

struct LocationView: View {
    @Environment(LakeGame.self) private var game
    let location: LakeLocation
    @State private var pointed: String?
    @State private var signal = 0
    @State private var revealed = false

    private var hasVisited: Bool {
        game.record(location.task(.day).id).completed
    }

    private var nextMode: LakeMode {
        hasVisited ? .night : .day
    }

    var body: some View {
        VStack(spacing: 0) {
            LakeHeader("Location", route: .location(location.id))
            ScrollViewReader { reader in
                ScrollView {
                    VStack(spacing: 0) {
                        hero
                        VStack(spacing: 0) {
                            ForEach(location.tasks) { entry in
                                let row = VisitOption(
                                    task: entry,
                                    repeatedTitle: entry.title == location.name,
                                    record: game.record(entry.id),
                                    available: game.unlocked(entry),
                                    highlight: pointed == entry.id,
                                    required: pointed.flatMap { game.task($0)?.requires } == entry.id
                                ) {
                                    if game.unlocked(entry) {
                                        game.cue(.tap)
                                        game.play(entry.id, from: .location(location.id))
                                    } else {
                                        indicatePrerequisite(entry, reader: reader)
                                    }
                                }
                                Group {
                                    if entry.mode == nextMode {
                                        row.miraTarget(entry.mode.rawValue)
                                    } else {
                                        row
                                    }
                                }
                                .id(entry.id)
                                if entry.id != location.tasks.last?.id {
                                    FieldSeparator()
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .miraAnchor("tipControls")
                        .offset(y: game.gentle || revealed ? 0 : 10)
                        .opacity(revealed ? 1 : 0)
                    }
                }
                .dismissGuideOnScroll(game)
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
                .onChange(of: game.tip?.target) { _, target in
                    guard target == nextMode.rawValue else { return }
                    withAnimation(game.gentle ? nil : .smooth(duration: 0.22)) {
                        reader.scrollTo(location.task(nextMode).id)
                    }
                }
            }
        }
        .onAppear {
            let movement: Animation = game.gentle ? .easeOut(duration: 0.13) : .smooth(duration: 0.36)
            withAnimation(movement) { revealed = true }
        }
        .task(id: signal) {
            guard pointed != nil else { return }
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.22)) { pointed = nil }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 8) {
            Spacer(minLength: 85)
            HStack(spacing: 8) {
                StopNumber(location: location)
                Capsule()
                    .fill(Color.catchGold.opacity(0.82))
                    .frame(width: 32, height: 1)
                ForEach([LakeMode.day, .night], id: \.self) { mode in
                    let finished = game.record(location.task(mode).id).completed
                    HStack(spacing: 4) {
                        StopModeSymbol(mode: mode, size: 20)
                        Image(systemName: finished ? "checkmark" : "circle")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(finished ? Color.aurora : Color.frost)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(mode.title)
                    .accessibilityValue(finished ? "Complete" : "Not complete")
                }
            }
            Text(location.name)
                .lakeHeading(.largeTitle)
                .accessibilityAddTraits(.isHeader)
        }
        .shadow(color: Color.deepIce, radius: 5)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, minHeight: 195, alignment: .bottomLeading)
        .background {
            ZStack {
                LakeHorizon(location: location, night: hasVisited, horizon: 0.35)
                    .scaleEffect(game.gentle || revealed ? 1 : 1.05)
                    .clipped()
                if hasVisited {
                    NorthernGleam(light: .aurora, moving: !game.gentle)
                    RadialGradient(
                        colors: [Color.lampGlow.opacity(0.55), .clear],
                        center: UnitPoint(x: 0.76, y: 0.36),
                        startRadius: 0,
                        endRadius: 64
                    )
                    .blendMode(.screen)
                }
                LinearGradient(
                    stops: [
                        .init(color: Color.deepIce.opacity(0.04), location: 0),
                        .init(color: Color.deepIce.opacity(0.12), location: 0.25),
                        .init(color: Color.deepIce.opacity(0.81), location: 0.68),
                        .init(color: Color.deepIce, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
    }

    private func indicatePrerequisite(_ task: LakeTask, reader: ScrollViewProxy) {
        game.dismissMira()
        game.cue(.soft)
        withAnimation(.easeOut(duration: 0.16)) {
            pointed = task.id
            signal += 1
        }
        if let target = task.requires {
            withAnimation(game.gentle ? nil : .smooth(duration: 0.25)) {
                reader.scrollTo(target)
            }
        }
    }
}

private struct VisitOption: View {
    @Environment(\.dynamicTypeSize) private var type
    let task: LakeTask
    let repeatedTitle: Bool
    let record: LakeRecord
    let available: Bool
    let highlight: Bool
    let required: Bool
    let action: () -> Void

    private var detail: String {
        if available && repeatedTitle { return task.difficulty }
        if available { return "\(task.title) · \(task.difficulty)" }
        return task.mode == .night ? "Finish Day here." : "Finish Night here."
    }

    private var verb: String {
        if !available { return "Locked" }
        if record.attempt != nil { return "Resume" }
        return record.completed ? "Replay" : "Start"
    }

    private var status: String? {
        if let attempt = record.attempt {
            return "\(attempt.found.count)/\(task.total)"
        }
        if let best = record.bestHints { return "Best \(best)" }
        return nil
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                modeIcon
                let layout = type >= .xxLarge
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                    : AnyLayout(HStackLayout(spacing: 8))
                layout {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(task.mode.title)
                            .font(.lake(.headline))
                            .foregroundStyle(available ? Color.snow : Color.frost)
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(highlight ? Color.catchGold : Color.frost)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    verbPanel
                }
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 8)
            .frame(minHeight: 86)
            .multilineTextAlignment(.leading)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.catchGold.opacity(required ? 0.13 : 0))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.catchGold.opacity(required ? 0.85 : 0))
                    }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(LakePressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(available ? "Open task" : detail)
    }

    private var modeIcon: some View {
        ZStack(alignment: .bottomTrailing) {
            StopModeSymbol(mode: task.mode, size: 30)
                .opacity(available ? 1 : 0.62)
                .frame(width: 43, height: 43)
                .background(LinearGradient.lakeGlass, in: Circle())
                .overlay {
                    Circle()
                        .strokeBorder(available ? Color.catchGold.opacity(0.75) : Color.frost.opacity(0.25))
                    if let attempt = record.attempt {
                        Circle()
                            .trim(from: 0, to: CGFloat(attempt.found.count) / CGFloat(task.total))
                            .stroke(Color.aurora, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                }
            if record.completed {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.aurora, Color.deepIce)
                    .accessibilityLabel("Completed")
            }
        }
    }

    private var verbPanel: some View {
        VStack(alignment: type >= .xxLarge ? .leading : .trailing, spacing: 4) {
            HStack(spacing: 5) {
                if !available {
                    Image(systemName: "lock.fill")
                        .accessibilityHidden(true)
                }
                Text(verb)
                if available {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .accessibilityHidden(true)
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(available ? Color.catchGold : Color.frost)
            if let status {
                Text(status)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.frost)
            }
        }
        .fixedSize(horizontal: true, vertical: true)
    }
}
