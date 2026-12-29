import SwiftUI

struct LakeMapView: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .body) private var stepHeight: CGFloat = 110
    @State private var selected: String?
    @State private var visibleStop: String?
    @State private var routeProgress: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            LakeHeader("Map", route: .map)
            if !type.isAccessibilitySize {
                legend
            }
            GeometryReader { proxy in
                let stopIDs = game.locations.map(\.id)
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(spacing: 0) {
                            if type.isAccessibilitySize {
                                legend
                            }
                            chart(width: proxy.size.width)
                        }
                    }
                    .scrollIndicators(.hidden)
                    .dismissGuideOnScroll(game)
                    .coordinateSpace(name: "visibleStations")
                    .onPreferenceChange(StationBounds.self) { frames in
                        let visible = StationBounds.visible(
                            frames: frames,
                            ids: stopIDs,
                            preferred: selected,
                            height: proxy.size.height
                        )
                        if visibleStop != visible {
                            visibleStop = visible
                        }
                    }
                    .onAppear {
                        if let focus = game.mapFocus, focus != selected {
                            selected = focus
                            reader.scrollTo(focus, anchor: .center)
                        }
                        if routeProgress == 0 {
                            withAnimation(game.gentle ? nil : .smooth(duration: 0.38)) {
                                routeProgress = 1
                            }
                        }
                    }
                }
            }
        }
    }

    private var legend: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        return VStack(spacing: 0) {
            layout {
                Text("Start anywhere. All daytime visits are open.")
                    .font(.subheadline)
                    .foregroundStyle(Color.frost)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                FieldCounter(count: game.expeditionCount, total: 24)
                    .foregroundStyle(Color.catchGold)
                    .accessibilityLabel("Expedition, \(game.expeditionCount) of 24")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            FieldSeparator()
        }
    }

    private func chart(width: CGFloat) -> some View {
        let currentID = game.currentAttempt.flatMap { game.location($0.taskID)?.id }
        let compact = type >= .xxLarge
        let height = max(width > 390 ? 132 : 128, stepHeight * 1.15)
        let points = game.locations.map {
            CGPoint(x: $0.mapPoint[0], y: $0.mapPoint[1])
        }
        let line = CopperRoute(points: points)
        return VStack(spacing: 0) {
            ForEach(game.locations) { stop in
                let diameter: CGFloat = width < 375 ? 64 : 76
                let side = compact ? 48 : stop.mapPoint[0] * width
                MapStation(
                    stop: stop,
                    x: side,
                    width: width,
                    minimumHeight: height,
                    emphasized: stop.id == (visibleStop ?? selected ?? game.locations.first?.id),
                    diameter: compact ? 56 : diameter,
                    captionRight: compact || stop.mapPoint[0] <= 0.50,
                    recent: currentID == stop.id
                ) {
                    selected = stop.id
                    game.cue(.tap)
                    game.open(.location(stop.id), from: .map)
                }
                .recordStationBounds(id: stop.id)
                .id(stop.id)
            }
        }
        .frame(width: width)
        .background {
            ZStack(alignment: .leading) {
                LakeContours(water: .lakeBlue, edge: .iceBlue)
                if compact {
                    Rectangle()
                        .fill(Color.catchGold.opacity(0.8))
                        .frame(width: 1.5)
                        .padding(.leading, 47)
                } else {
                    line.stroke(Color.deepIce.opacity(0.92), lineWidth: 5)
                    line.trim(from: 0, to: routeProgress)
                        .stroke(
                            Color.catchGold.opacity(0.96),
                            style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
                        )
                }
            }
            .allowsHitTesting(false)
        }
    }
}

private struct MapStation: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.dynamicTypeSize) private var type
    let stop: LakeLocation
    let x: CGFloat
    let width: CGFloat
    let minimumHeight: CGFloat
    let emphasized: Bool
    let diameter: CGFloat
    let captionRight: Bool
    let recent: Bool
    let action: () -> Void

    private var day: LakeRecord { game.record(stop.task(.day).id) }
    private var night: LakeRecord { game.record(stop.task(.night).id) }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if captionRight {
                    marker
                    caption
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    caption
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    marker
                }
            }
            .padding(.leading, captionRight ? max(0, x - diameter / 2) : 14)
            .padding(.trailing, captionRight ? 14 : max(0, width - x - diameter / 2))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
            .frame(minHeight: minimumHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(LakePressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stop.name), \(stop.task(.day).difficulty)")
        .accessibilityValue(accessibilityStatus)
        .accessibilityHint("Open location")
        .miraFocus(emphasized ? "firstStop" : nil)
    }

    private var marker: some View {
        ZStack {
            Circle()
                .fill(Color.deepIce)
                .shadow(color: Color.deepIce, radius: 5, y: 3)
            LakeHorizon(location: stop, night: night.completed, horizon: 0.5)
                .clipShape(Circle())
                .padding(5)
            Circle()
                .strokeBorder(recent ? Color.aurora : Color.catchGold, lineWidth: recent ? 2.5 : 1.5)
            Circle()
                .strokeBorder(Color.snow.opacity(0.48), lineWidth: 0.6)
                .padding(4)
            if recent {
                Circle()
                    .fill(Color.aurora)
                    .overlay { Circle().stroke(Color.deepIce, lineWidth: 2) }
                    .frame(width: 10, height: 10)
                    .offset(y: -diameter * 0.5)
            }
        }
        .frame(width: diameter, height: diameter)
        .overlay(alignment: .bottom) {
            StopNumber(location: stop)
                .padding(.vertical, 2)
                .padding(.horizontal, 6)
                .background(Color.deepIce, in: Capsule())
                .offset(y: 6)
        }
    }

    private var caption: some View {
        VStack(alignment: captionRight ? .leading : .trailing, spacing: 4) {
            Text(stop.name)
                .font(.lake(.headline, weight: .heavy))
                .foregroundStyle(Color.snow)
                .multilineTextAlignment(captionRight ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)
            Text(stop.task(.day).difficulty)
                .font(.caption)
                .foregroundStyle(Color.frost)
            let layout = type.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
                : AnyLayout(HStackLayout(spacing: 8))
            layout {
                if emphasized {
                    MapCondition(mode: .day, record: day, available: true)
                        .miraAnchor("firstStop")
                } else {
                    MapCondition(mode: .day, record: day, available: true)
                }
                MapCondition(mode: .night, record: night, available: day.completed)
            }
            if night.completed {
                HStack(spacing: 6) {
                    badge(.lantern, brass: true)
                    badge(.memory, brass: false)
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.lakePanel.opacity(0.96))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(recent ? Color.aurora : Color.iceBlue.opacity(0.36))
                }
        }
    }

    private func badge(_ mode: LakeMode, brass: Bool) -> some View {
        let earned = game.record(stop.task(mode).id).completed
        return Image(brass ? "btnLantern" : "btnMemory")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(brass ? Color.catchGold : Color.frost)
            .opacity(earned ? 1 : 0.32)
            .frame(width: 19, height: 19)
    }

    private var accessibilityStatus: String {
        var items: [String] = []
        if recent { items.append("Most recent") }
        for task in stop.tasks {
            let record = game.record(task.id)
            var status = task.mode.title
            if !game.unlocked(task) {
                status += " locked"
            } else if record.completed {
                status += " complete"
            } else if record.attempt == nil {
                status += " available"
            }
            if let attempt = record.attempt {
                status += ", \(attempt.found.count) of \(task.total)"
            }
            items.append(status)
        }
        return items.joined(separator: ". ")
    }
}

private struct MapCondition: View {
    let mode: LakeMode
    let record: LakeRecord
    let available: Bool

    var body: some View {
        HStack(spacing: 3) {
            StopModeSymbol(mode: mode, size: 15)
            if !available {
                Image(systemName: "lock.fill")
                    .foregroundStyle(Color.frost)
            } else if record.completed {
                Image(systemName: "checkmark")
                    .foregroundStyle(Color.aurora)
            } else if let attempt = record.attempt {
                Circle()
                    .trim(from: 0, to: CGFloat(attempt.found.count) / CGFloat(mode.total))
                    .stroke(Color.aurora, lineWidth: 2)
                    .rotationEffect(.degrees(-90))
                    .background { Circle().stroke(Color.frost.opacity(0.4)) }
                    .frame(width: 11, height: 11)
            } else {
                Circle()
                    .stroke(Color.frost, lineWidth: 1)
                    .frame(width: 11, height: 11)
            }
            if let attempt = record.attempt {
                Text("\(attempt.found.count)/\(mode.total)")
                    .monospacedDigit()
                    .fixedSize()
            }
        }
        .font(.caption2.weight(.semibold))
    }
}
