import SwiftUI

struct HomeView: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 56
    @State private var entered = false

    private var complete: Bool {
        game.expeditionCount == 24 && game.currentAttempt == nil
    }

    var body: some View {
        GeometryReader { container in
            let narrow = container.size.width <= 375
            let inset: CGFloat = narrow ? 16 : 20
            FieldScroll {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(spacing: 0) {
                        toolbar
                        FishingTitle(size: min(titleSize, container.size.width * 0.13), gentle: game.gentle)
                            .accessibilityAddTraits(.isHeader)
                            .offset(y: game.gentle || entered ? 0 : -10)
                            .opacity(entered ? 1 : 0)
                    }
                    .frame(minHeight: HomeWaterscape.sceneHeight(in: container.size), alignment: .top)
                    Spacer(minLength: 0)
                    menu
                        .padding(.top, 12)
                        .padding(.bottom, 14)
                        .background(alignment: .top) {
                            LinearGradient(
                                colors: [
                                    .clear, Color.deepIce.opacity(opaque ? 1 : 0.88), Color.deepIce
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .padding(.horizontal, -inset)
                            .padding(.top, -10)
                            .padding(.bottom, -40)
                            .allowsHitTesting(false)
                        }
                    if !game.news.isEmpty {
                        LakeNewsSection(items: game.news)
                            .padding(.bottom, 20)
                    }
                }
                .padding(.horizontal, inset)
                .frame(minHeight: container.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .background { HomeWaterscape() }
        .onAppear {
            withAnimation(game.gentle ? .easeOut(duration: 0.14) : .smooth(duration: 0.46)) {
                entered = true
            }
        }
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            Spacer()
            Button {
                game.cue(.tap)
                game.open(.settings)
            } label: {
                LakeSymbol("btnSettings", size: 26)
                    .frame(width: 44, height: 44)
                    .lakeTool()
            }
            .buttonStyle(LakePressStyle())
            .accessibilityLabel("Settings")
            GuideButton()
        }
        .frame(minHeight: 52)
    }

    private var menu: some View {
        VStack(spacing: 0) {
            ExpeditionLine()
                .padding(.bottom, 16)
            if let attempt = game.currentAttempt,
               let task = game.task(attempt.taskID),
               let stop = game.location(attempt.taskID) {
                continueButton(attempt: attempt, task: task, stop: stop)
                    .fieldTarget("continue")
                    .padding(.bottom, 8)
            } else if complete {
                LakeAction("View Journal", icon: "btnJournal", cue: .journal) {
                    game.open(.journal)
                }
                .padding(.bottom, 8)
            }
            if complete || game.currentAttempt != nil {
                FieldRowLink(title: "Explore Map", icon: "btnMap", cue: .map) {
                    game.open(.map)
                }
                .fieldTarget("explore")
                FieldSeparator()
            } else {
                LakeAction("Explore Map", icon: "btnMap", cue: .map) {
                    game.open(.map)
                }
                .fieldTarget("explore")
                .padding(.bottom, 8)
            }
            if !complete {
                FieldRowLink(title: "Journal", icon: "btnJournal", cue: .journal) {
                    game.open(.journal)
                }
                FieldSeparator()
            }
            FieldRowLink(title: "Progress", icon: "btnProgress") {
                game.open(.progress)
            }
            FieldSeparator()
            FieldRowLink(title: "How to Play", system: "book.closed") {
                game.open(.help)
            }
        }
        .offset(y: game.gentle || entered ? 0 : 14)
        .opacity(entered ? 1 : 0)
    }

    private func continueButton(attempt: LakeAttempt, task: LakeTask, stop: LakeLocation) -> some View {
        Button {
            game.cue(.tap)
            game.play(attempt.taskID)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Continue")
                        .font(.lake(.headline, weight: .heavy))
                    Text("\(stop.name) · \(task.mode.title) · \(attempt.found.count)/\(task.total) · Hints \(attempt.hints)")
                        .font(.subheadline)
                        .monospacedDigit()
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.right.circle.fill")
                    .font(.title2)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.deepIce)
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .background(LinearGradient.catchGold, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(LakePressStyle())
    }
}

private struct LakeNewsSection: View {
    let items: [LakeNewsItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Lake News", systemImage: "newspaper.fill")
                .lakeHeading(.title2, gold: true)
                .accessibilityAddTraits(.isHeader)
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                FieldSeparator()
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: item.title)
                        .font(.lake(.headline))
                        .foregroundStyle(Color.snow)
                    Text(verbatim: item.body)
                        .font(.subheadline)
                        .foregroundStyle(Color.frost)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(16)
        .background(LinearGradient.lakeGlass, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.iceBlue.opacity(0.43))
        }
    }
}

struct HomeWaterscape: View {
    @Environment(LakeGame.self) private var game

    static func sceneHeight(in size: CGSize) -> CGFloat {
        max(size.width * 0.96, size.height * 0.5)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let scene = Self.sceneHeight(in: size)
            let scale = size.width / 841
            ZStack(alignment: .top) {
                Color.deepIce.ignoresSafeArea()
                Image("lakeCover")
                    .resizable()
                    .frame(width: size.width, height: 1870 * scale)
                    .offset(y: scene - 1140 * scale)
                NorthernGleam(light: .aurora, moving: !game.gentle)
                    .frame(height: scene * 0.65)
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: Color.deepIce.opacity(0.8), location: 0.15),
                        .init(color: Color.deepIce, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: max(0, size.height - scene) + 60)
                .offset(y: scene - 8)
            }
            .frame(width: size.width, height: size.height, alignment: .top)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct ExpeditionLine: View {
    @Environment(LakeGame.self) private var game
    var showCount = true
    @State private var progress: CGFloat = 0

    var body: some View {
        VStack(spacing: 8) {
            if showCount {
                HStack {
                    Text("Expedition")
                        .font(.lake(.subheadline))
                    Spacer()
                    FieldCounter(count: game.expeditionCount, total: 24)
                        .foregroundStyle(Color.catchGold)
                }
                .foregroundStyle(Color.snow)
            }
            GeometryReader { geometry in
                let route = ExpeditionSpine(stages: game.locations.count)
                let inset: CGFloat = 7
                let track = max(0, geometry.size.width - 2 * inset)
                let spacing = track / CGFloat(max(1, game.locations.count - 1))
                ZStack(alignment: .leading) {
                    route
                        .trim(from: 0, to: progress)
                        .stroke(Color.catchGold.opacity(0.84), lineWidth: 1)
                        .padding(.horizontal, inset)
                    ForEach(Array(game.locations.enumerated()), id: \.element.id) { index, stop in
                        let day = game.record(stop.task(.day).id).completed
                        let night = game.record(stop.task(.night).id).completed
                        VStack(spacing: 1) {
                            Capsule()
                                .fill(day ? Color.catchGold : Color.frost.opacity(0.48))
                                .frame(width: day ? 5 : 2, height: 7)
                            Capsule()
                                .fill(night ? Color.aurora : Color.frost.opacity(0.48))
                                .frame(width: night ? 5 : 2, height: 7)
                        }
                        .position(x: inset + CGFloat(index) * spacing, y: geometry.size.height / 2)
                    }
                }
            }
            .frame(height: 17)
            .accessibilityHidden(true)
        }
        .shadow(color: Color.deepIce.opacity(0.86), radius: 4)
        .accessibilityElement(children: .combine)
        .onAppear {
            withAnimation(game.gentle ? nil : .easeOut(duration: 0.52)) {
                progress = 1
            }
        }
    }
}
