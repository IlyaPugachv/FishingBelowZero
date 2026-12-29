import Foundation
import SwiftUI

struct ResultsView: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.dynamicTypeSize) private var type
    let location: LakeLocation
    let task: LakeTask
    let result: LakeResult
    @State private var entered = false

    private var award: String {
        switch task.mode {
        case .day: "Night unlocked"
        case .night: "Postcard unlocked"
        case .lantern: "Brass lantern earned"
        case .memory: "Silver snowflake earned"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            LakeHeader("Results", route: .results)
            FieldScroll {
                VStack(spacing: 18) {
                    vista
                    VStack(spacing: 18) {
                        outcome
                        if result.isFirst || task.mode.isChallenge {
                            awardLine
                        }
                        nextAction
                            .fieldTarget("reward")
                        secondaryActions
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 20)
                    .opacity(entered ? 1 : 0)
                    .offset(y: game.gentle || entered ? 0 : 14)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onAppear {
            let arrival: Animation = game.gentle ? .easeOut(duration: 0.12) : .smooth(duration: 0.42)
            withAnimation(arrival) { entered = true }
        }
    }

    private var vista: some View {
        VStack(alignment: .leading, spacing: 8) {
            Spacer(minLength: 80)
            HStack(spacing: 8) {
                StopModeSymbol(mode: task.mode, size: 23)
                Text(task.mode.title)
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                FieldCounter(count: task.total, total: task.total)
                    .foregroundStyle(Color.aurora)
            }
            Text(location.name)
                .lakeHeading(.title, gold: true)
                .accessibilityAddTraits(.isHeader)
            if task.title != location.name {
                Text(task.title)
                    .font(.body)
                    .foregroundStyle(Color.frost)
            }
        }
        .shadow(color: Color.deepIce, radius: 3)
        .padding(.horizontal, 18)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, minHeight: 214, alignment: .bottomLeading)
        .background {
            GeometryReader { proxy in
                let size = proxy.size
                let width = max(size.width, size.height * 4 / 3)
                LakePicture(location: location, task: task, variantB: false)
                    .equatable()
                    .frame(width: width, height: width * 0.75)
                    .scaleEffect(entered || game.gentle ? 1 : 1.07, anchor: .top)
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .overlay { AwardSnow() }
                    .overlay {
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.1),
                                .init(color: Color.deepIce.opacity(0.7), location: 0.5),
                                .init(color: Color.deepIce, location: 1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .clipped()
            }
        }
    }

    private var outcome: some View {
        VStack(alignment: .leading, spacing: 14) {
            if result.newBest || result.hints == 0 {
                VStack(alignment: .leading, spacing: 6) {
                    if result.newBest {
                        Label("New best", systemImage: "rosette")
                            .foregroundStyle(Color.catchGold)
                    }
                    if result.hints == 0 {
                        Label("Completed without hints", systemImage: "checkmark.seal")
                            .foregroundStyle(Color.aurora)
                    }
                }
                .font(.lake(.subheadline))
            }
            if type >= .xxLarge {
                metric("Hints used", result.hints)
                metric("Best", result.best)
                metric("Completions", result.completions)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    metric("Hints used", result.hints)
                    metric("Best", result.best)
                    metric("Completions", result.completions)
                }
            }
            FieldSeparator()
        }
    }

    private func metric(_ label: String, _ amount: Int) -> some View {
        let layout = type >= .xxLarge
            ? AnyLayout(HStackLayout(spacing: 8))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
        return layout {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Color.frost)
                .fixedSize(horizontal: false, vertical: true)
            if type >= .xxLarge {
                Spacer(minLength: 0)
            }
            Text(verbatim: String(amount))
                .font(.lake(.title, weight: .heavy))
                .foregroundStyle(LinearGradient.iceType)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var awardLine: some View {
        HStack(spacing: 12) {
            if task.mode.isChallenge {
                MedalReveal(mode: task.mode, animate: result.isFirst)
            } else if task.mode == .night {
                LakeSymbol("btnJournal", size: 40)
                    .accessibilityHidden(true)
            } else {
                StopModeSymbol(mode: .night, size: 36)
            }
            VStack(alignment: .leading, spacing: 4) {
                if result.isFirst {
                    Text(award)
                        .font(.lake(.headline))
                    if task.mode == .night {
                        Text("Lantern Hunt and Frozen Memory are open.")
                            .foregroundStyle(Color.frost)
                            .font(.subheadline)
                    }
                } else {
                    Text(task.mode == .lantern ? "Brass lantern" : "Silver snowflake")
                        .font(.lake(.headline))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var nextAction: some View {
        switch task.mode {
        case .day:
            LakeAction("Play Night") {
                game.play(location.task(.night).id, from: .results)
            }
        case .night:
            LakeAction("View Postcard", icon: "btnJournal", cue: .journal) {
                game.open(.postcard(location.id), from: .results)
            }
        case .lantern, .memory:
            LakeAction("View Journal", icon: "btnJournal", cue: .journal) {
                game.open(.journal, from: .results)
            }
        }
    }

    private var secondaryActions: some View {
        let layout = type >= .xxLarge
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            LakeAction("Play Again", primary: false) {
                game.play(task.id, from: .results)
            }
            LakeAction("Map", icon: "btnMap", primary: false, cue: .map) {
                game.open(.map, from: .results)
            }
        }
    }
}

private struct MedalReveal: View {
    @Environment(LakeGame.self) private var game
    let mode: LakeMode
    let animate: Bool
    @State private var revealed = false

    var body: some View {
        BadgeSeal(mode: mode, earned: true, size: 54)
            .overlay {
                if animate && !game.gentle {
                    LinearGradient(
                        colors: [.clear, Color.white.opacity(0.64), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 20, height: 74)
                    .rotationEffect(.degrees(18))
                    .offset(x: revealed ? 48 : -48)
                    .blendMode(.screen)
                }
            }
            .clipShape(Circle())
            .keyframeAnimator(initialValue: 1.0, trigger: revealed && animate && !game.gentle) { content, scale in
                content
                    .scaleEffect(scale)
                    .rotation3DEffect(
                        .degrees((1 - scale) * 90),
                        axis: (x: 0.2, y: 1, z: 0)
                    )
            } keyframes: { _ in
                CubicKeyframe(0.89, duration: 0.12)
                SpringKeyframe(1.055, duration: 0.2, spring: .snappy)
                CubicKeyframe(1.0, duration: 0.18)
            }
            .onAppear {
                withAnimation(game.gentle ? nil : .easeInOut(duration: 0.42).delay(0.16)) {
                    revealed = true
                }
            }
    }
}

struct FinaleView: View {
    @Environment(LakeGame.self) private var game
    @State private var visible = false

    var body: some View {
        GeometryReader { proxy in
            FieldScroll {
                VStack(spacing: 20) {
                    ZStack(alignment: .top) {
                        HStack {
                            Spacer()
                            GuideButton()
                        }
                        emblem
                            .frame(width: min(158, proxy.size.width * 0.37), height: min(158, proxy.size.width * 0.37))
                    }
                    .frame(minHeight: HomeWaterscape.sceneHeight(in: proxy.size), alignment: .top)
                    VStack(spacing: 12) {
                        Text("Expedition Complete")
                            .lakeHeading(.largeTitle, gold: true)
                            .accessibilityAddTraits(.isHeader)
                        FieldCounter(count: game.expeditionCount, total: 24, emphasized: true)
                            .foregroundStyle(Color.catchGold)
                        Text("You explored every stop by day and by night.")
                            .font(.body)
                            .foregroundStyle(Color.snow)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .shadow(color: Color.deepIce, radius: 5)
                    .multilineTextAlignment(.center)
                    .opacity(visible ? 1 : 0)
                    .offset(y: visible || game.gentle ? 0 : 8)
                    Spacer(minLength: 12)
                    ExpeditionLine(showCount: false)
                    LakeAction("View Results") {
                        game.viewResults()
                    }
                    .fieldTarget("final")
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background {
            HomeWaterscape()
                .overlay { AwardSnow().ignoresSafeArea() }
        }
        .onAppear {
            withAnimation(.easeOut(duration: game.gentle ? 0.12 : 0.38)) {
                visible = true
            }
        }
    }

    private var emblem: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.aurora.opacity(0.27), .clear],
                        center: .center,
                        startRadius: 28,
                        endRadius: 85
                    )
                )
            SurveyDial()
                .stroke(Color.catchGold.opacity(0.82), lineWidth: 1)
                .padding(3)
            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [.white, .catchGold, .lampGlow, .catchGold],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 3
                )
                .padding(15)
            Image("iceMark")
                .resizable()
                .scaledToFit()
                .clipShape(Circle())
                .padding(18)
                .scaleEffect(game.gentle || visible ? 1 : 0.78)
                .opacity(visible ? 1 : 0)
                .animation(game.gentle ? .easeOut(duration: 0.12) : .smooth(duration: 0.32).delay(0.32), value: visible)
        }
        .accessibilityHidden(true)
    }
}

private struct AwardSnow: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.scenePhase) private var phase

    var body: some View {
        if !game.gentle, phase == .active {
            TimelineView(.animation(minimumInterval: 1.0 / 24)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, size in
                    for index in 0..<32 {
                        let seed = Double(index)
                        let x = cos(seed * 19.21) * 0.49 + 0.5
                        let step = (seed * 0.371 + t * (0.045 + 0.011 * cos(seed))).truncatingRemainder(dividingBy: 1)
                        let radius: CGFloat = index.isMultiple(of: 3) ? 2 : 1
                        let position = CGPoint(
                            x: x * size.width + 8 * sin(t * 0.86 + seed),
                            y: step * size.height
                        )
                        let rect = CGRect(origin: position, size: CGSize(width: radius, height: radius))
                        context.fill(Path(ellipseIn: rect), with: .color(Color.snow.opacity(0.7)))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
