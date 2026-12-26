import SwiftUI

struct JournalView: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.dynamicTypeSize) private var type
    @State private var selected: String?
    @State private var visibleStop: String?

    private var unlockedCount: Int {
        game.count(.night)
    }

    private var guideLocations: [String] {
        let open = game.locations.filter { game.record($0.task(.night).id).completed }
        return (open.isEmpty ? game.locations : open).map(\.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            LakeHeader("Journal")
            GeometryReader { proxy in
                let split = proxy.size.width >= 390 && type <= .large
                let eligible = guideLocations
                let focus = visibleStop ?? eligible.first
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            introduction
                            pages(twoColumns: split, target: focus)
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 28)
                    }
                    .dismissGuideOnScroll(game)
                    .coordinateSpace(name: "visibleStations")
                    .onPreferenceChange(StationBounds.self) { frames in
                        let visible = StationBounds.visible(
                            frames: frames,
                            ids: eligible,
                            preferred: selected,
                            height: proxy.size.height
                        )
                        if visibleStop != visible { visibleStop = visible }
                    }
                    .onChange(of: game.tip?.target) { _, key in
                        guard key == "album", let focus else { return }
                        withAnimation(game.gentle ? nil : .smooth(duration: 0.22)) {
                            reader.scrollTo(focus)
                        }
                    }
                    .onAppear {
                        if let id = game.journalFocus, selected != id {
                            selected = id
                            reader.scrollTo(id, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Postcards")
                    .font(.system(.title, design: .serif, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                FieldCounter(count: unlockedCount, total: game.locations.count)
                    .foregroundStyle(Color.copper)
            }
            if unlockedCount == 0 {
                Text("Explore a stop by day and by night to collect its postcard.")
                    .font(.body)
                    .foregroundStyle(Color.frost)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 14)
    }

    private func pages(twoColumns: Bool, target: String?) -> some View {
        let column = GridItem(.flexible(minimum: 0), spacing: 14, alignment: .top)
        return LazyVGrid(columns: Array(repeating: column, count: twoColumns ? 2 : 1), spacing: 22) {
            ForEach(game.locations) { stop in
                let opened = game.record(stop.task(.night).id).completed
                let link = Button {
                    selected = stop.id
                    game.journalFocus = stop.id
                    game.cue(opened ? .journal : .map)
                    game.open(opened ? .postcard(stop.id) : .location(stop.id))
                } label: {
                    JournalEntry(stop: stop, opened: opened, narrow: twoColumns)
                }
                .buttonStyle(LakePressStyle())
                .accessibilityHint(opened ? "Open postcard" : "Open location")
                Group {
                    if stop.id == target {
                        link.miraTarget("album")
                    } else {
                        link
                    }
                }
                .recordStationBounds(id: stop.id)
                .id(stop.id)
            }
        }
    }
}

private struct JournalEntry: View {
    @Environment(LakeGame.self) private var game
    let stop: LakeLocation
    let opened: Bool
    let narrow: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            impression
                .aspectRatio(narrow ? 1.55 : 2.45, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay {
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(opened ? Color.snow.opacity(0.82) : Color.frost.opacity(0.32), lineWidth: opened ? 3 : 1)
                }
                .shadow(color: Color.black.opacity(0.25), radius: 5, y: 3)
                .overlay(alignment: .topLeading) { tab }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(stop.name)
                    .font(.system(.headline, design: .serif))
                    .foregroundStyle(opened ? Color.snow : Color.frost)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .foregroundStyle(opened ? Color.copper : Color.frost)
                    .font(.caption.weight(.medium))
                    .accessibilityHidden(true)
            }
            if !opened {
                Text("Finish Night here to collect this postcard.")
                    .font(.caption)
                    .foregroundStyle(Color.frost)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var tab: some View {
        HStack(spacing: 4) {
            StopNumber(location: stop)
            if !opened {
                Image(systemName: "lock.fill")
                    .foregroundStyle(Color.snow)
                    .font(.caption)
                    .accessibilityLabel("Locked")
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 7)
        .background(Color.deepIce.opacity(0.9))
        .padding(6)
    }

    private var impression: some View {
        ZStack(alignment: .bottomTrailing) {
            LakeHorizon(location: stop, horizon: 0.53)
                .saturation(opened ? 1 : 0)
                .opacity(opened ? 1 : 0.24)
            if opened {
                LakeHorizon(location: stop, night: true, horizon: 0.53)
                    .mask {
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.25),
                                .init(color: .black, location: 0.78)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    }
                HStack(spacing: 5) {
                    ForEach([LakeMode.lantern, .memory], id: \.self) { mode in
                        if game.record(stop.task(mode).id).completed {
                            BadgeSeal(mode: mode, earned: true, size: 31)
                                .accessibilityLabel("\(mode.title) earned")
                        }
                    }
                }
                .padding(10)
            } else {
                Color.deepIce.opacity(0.26)
                LakeContours(water: .deepIce, edge: .frost)
                    .opacity(0.38)
            }
        }
    }
}

struct BadgeSeal: View {
    let mode: LakeMode
    let earned: Bool
    let size: CGFloat

    var metal: Color {
        mode == .lantern ? Color(hex: 0xE5B662) : Color(hex: 0xDDE9F2)
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.deepIce)
            Circle()
                .strokeBorder(earned ? metal.opacity(0.84) : Color.frost.opacity(0.32), lineWidth: 1.2)
            if earned && size > 35 {
                SurveyDial(divisions: 40)
                    .stroke(metal.opacity(0.65), lineWidth: 0.8)
                    .padding(3)
            }
            LinearGradient(
                colors: earned ? [Color.snow, metal, metal.opacity(0.72)] : [Color.frost.opacity(0.36)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .mask {
                Image(mode == .lantern ? "btnLantern" : "btnMemory")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.15)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: earned ? metal.opacity(0.22) : .clear, radius: 5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(mode == .lantern ? "Brass lantern" : "Silver snowflake")
        .accessibilityValue(earned ? "Earned" : "Not earned")
    }
}
