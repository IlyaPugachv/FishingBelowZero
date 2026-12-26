import SwiftUI

struct HomeView: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 40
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
                    toolbar
                    title(narrow: narrow)
                        .padding(.top, narrow ? 2 : 12)
                    Spacer(minLength: narrow ? 28 : 44)
                    menu
                        .padding(.top, 40)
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
                            .padding(.top, -60)
                            .padding(.bottom, -40)
                            .allowsHitTesting(false)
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
                    .background(Color.deepIce.opacity(0.55), in: Circle())
                    .overlay { Circle().strokeBorder(Color.frost.opacity(0.2)) }
                    .contentShape(Circle())
            }
            .buttonStyle(LakePressStyle())
            .accessibilityLabel("Settings")
            GuideButton()
        }
        .frame(minHeight: 52)
    }

    private func title(narrow: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Snowbank\nDifferences")
                .font(.system(size: titleSize * (narrow ? 0.84 : 1), weight: .bold, design: .serif))
                .foregroundStyle(Color.snow)
                .shadow(color: Color.deepIce.opacity(0.6), radius: 8, y: 3)
                .lineSpacing(0)
                .minimumScaleFactor(0.72)
                .accessibilityAddTraits(.isHeader)
                .accessibilityLabel("Snowbank Differences")
            HStack(spacing: 6) {
                Capsule()
                    .fill(Color.copper)
                    .frame(width: 52, height: 1.5)
                Circle()
                    .stroke(Color.copper, lineWidth: 1)
                    .frame(width: 5, height: 5)
            }
            .accessibilityHidden(true)
        }
        .offset(y: game.gentle || entered ? 0 : -10)
        .opacity(entered ? 1 : 0)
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
                        .font(.headline)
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
            .background {
                RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(
                        colors: [Color(hex: 0xFFD59A), Color.copper],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
            }
        }
        .buttonStyle(LakePressStyle())
    }
}

struct HomeWaterscape: View {
    @Environment(LakeGame.self) private var game

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                Image("lakeCover")
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                NorthernGleam(light: .aurora, moving: !game.gentle)
                    .frame(height: proxy.size.height * 0.42)
                LinearGradient(
                    stops: [
                        .init(color: Color.deepIce.opacity(0.64), location: 0),
                        .init(color: Color.deepIce.opacity(0.32), location: 0.23),
                        .init(color: .clear, location: 0.4),
                        .init(color: Color.deepIce.opacity(0.83), location: 0.76),
                        .init(color: Color.deepIce, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .ignoresSafeArea()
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
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    FieldCounter(count: game.expeditionCount, total: 24)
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
                        .stroke(Color.copper.opacity(0.84), lineWidth: 1)
                        .padding(.horizontal, inset)
                    ForEach(Array(game.locations.enumerated()), id: \.element.id) { index, stop in
                        let day = game.record(stop.task(.day).id).completed
                        let night = game.record(stop.task(.night).id).completed
                        VStack(spacing: 1) {
                            Capsule()
                                .fill(day ? Color.copper : Color.frost.opacity(0.48))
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
