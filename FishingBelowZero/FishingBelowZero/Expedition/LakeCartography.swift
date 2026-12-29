import Foundation
import SwiftUI

struct LakeContours: View {
    let water: Color
    let edge: Color

    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            for side in [false, true] {
                for depth in 0..<13 {
                    let step = CGFloat(depth)
                    let width = size.width * (0.32 - 0.024 * step)
                    let path = bank(size: size, width: width, step: step, reflected: side)
                    let accent = depth.isMultiple(of: 4)
                    context.fill(path, with: .color(water.opacity(accent ? 0.09 : 0.025)))
                    context.stroke(
                        path,
                        with: .color(edge.opacity(accent ? 0.33 : 0.13)),
                        lineWidth: accent ? 1 : 0.65
                    )
                }
            }
            let spacing: CGFloat = 26
            var dots = Path()
            for y in stride(from: 13.0 as CGFloat, to: size.height, by: spacing) {
                for x in stride(from: 13.0 as CGFloat, to: size.width, by: spacing) {
                    dots.addEllipse(in: CGRect(x: x, y: y, width: 1.3, height: 1.3))
                }
            }
            context.fill(dots, with: .color(edge.opacity(0.35)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func bank(size: CGSize, width: CGFloat, step: CGFloat, reflected: Bool) -> Path {
        let start = reflected ? size.width + 2 : -2
        let phase: CGFloat = reflected ? 1.72 : 0.0
        var line = Path()
        line.move(to: CGPoint(x: start, y: -16))
        for y in stride(from: -16.0 as CGFloat, through: size.height + 16, by: 4) {
            let inlet = 0.58 + 0.32 * sin(y * 0.014 + phase + step * 0.04)
            let point = 0.24 * cos(y * 0.032 - phase + step * 0.06)
            let stone = 0.075 * sin(y * 0.085 + phase)
            let shore = width * (inlet + point + stone)
            line.addLine(to: CGPoint(x: reflected ? size.width - shore : shore, y: y))
        }
        line.addLine(to: CGPoint(x: start, y: size.height + 16))
        line.closeSubpath()
        return line
    }
}

struct CopperRoute: Shape {
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        let positions = points.map { point in
            CGPoint(
                x: rect.minX + point.x * rect.width,
                y: rect.minY + point.y * rect.height
            )
        }
        var result = Path()
        guard let start = positions.first else { return result }
        result.move(to: start)
        for (previous, next) in zip(positions, positions.dropFirst()) {
            let midway = 0.5 * (next.y + previous.y)
            result.addCurve(
                to: next,
                control1: CGPoint(x: previous.x, y: midway),
                control2: CGPoint(x: next.x, y: midway)
            )
        }
        return result
    }
}

struct SurveyDial: Shape {
    var divisions = 60

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius = min(rect.width, rect.height) * 0.5
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        for index in 0..<divisions {
            let angle = 2 * CGFloat.pi * CGFloat(index) / CGFloat(divisions)
            let length: CGFloat = index.isMultiple(of: 5) ? 0.13 : 0.045
            let dx = radius * sin(angle)
            let dy = radius * cos(angle)
            path.move(to: CGPoint(x: centre.x + dx, y: centre.y - dy))
            path.addLine(to: CGPoint(
                x: centre.x + (1 - length) * dx,
                y: centre.y - (1 - length) * dy
            ))
        }
        return path
    }
}

struct NorthernGleam: View {
    let light: Color
    let moving: Bool
    @State private var displayed = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: !displayed || !moving || phase != .active)) { timeline in
            let time = moving ? timeline.date.timeIntervalSinceReferenceDate : 0
            Canvas { context, size in
                for index in 0..<4 {
                    let offset = Double(index) * 0.21
                    var ribbon = Path()
                    ribbon.move(to: CGPoint(x: -1, y: -1))
                    for step in 0...48 {
                        let x = Double(step) / 48
                        let wave = 0.19 * cos(x * 5 + offset + time * 0.23)
                        let curl = sin(x * 9 + offset - time * 0.3) * 0.06
                        let height = 0.6 - offset * 0.42 + wave + curl
                        ribbon.addLine(to: CGPoint(x: size.width * x, y: size.height * height))
                    }
                    ribbon.addLine(to: CGPoint(x: size.width, y: -1))
                    ribbon.closeSubpath()
                    context.fill(
                        ribbon,
                        with: .linearGradient(
                            Gradient(colors: [.clear, light.opacity(0.11), .clear]),
                            startPoint: .zero,
                            endPoint: CGPoint(x: size.width * 0.1, y: size.height)
                        )
                    )
                }
            }
        }
        .blendMode(.screen)
        .onAppear { displayed = true }
        .onDisappear { displayed = false }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct ExpeditionSpine: Shape {
    let stages: Int

    func path(in rect: CGRect) -> Path {
        var line = Path()
        guard stages > 1 else { return line }
        let spacing = rect.width / CGFloat(stages - 1)
        for index in 0..<(stages - 1) {
            let from = rect.minX + spacing * CGFloat(index)
            let to = from + spacing
            line.move(to: CGPoint(x: from, y: rect.midY))
            line.addQuadCurve(
                to: CGPoint(x: to, y: rect.midY),
                control: CGPoint(x: from + spacing * 0.5, y: rect.midY + 2.5)
            )
        }
        return line
    }
}

struct FieldCounter: View {
    let count: Int
    let total: Int
    var emphasized = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(verbatim: String(count))
                .fontWeight(.heavy)
                .contentTransition(.numericText(value: Double(count)))
            Text(verbatim: "/\(total)")
                .font(.lake(emphasized ? .title3 : .callout, weight: .semibold))
                .foregroundStyle(Color.frost)
        }
        .font(.lake(emphasized ? .largeTitle : .headline))
        .monospacedDigit()
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) of \(total)")
    }
}

struct LakeHorizon: View {
    let location: LakeLocation
    var night = false
    var horizon: CGFloat = 0.42

    private var landmarkX: CGFloat {
        switch location.id {
        case "L01": 0.21
        case "L02", "L10": 0.88
        case "L03": 0.38
        case "L04": 0.23
        case "L05", "L11": 0.31
        case "L06": 0.86
        case "L07": 0.18
        case "L08": 0.71
        case "L09": 0.78
        default: 0.5
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let shoreline: CGFloat = 0.2
            let width = max(proxy.size.width, proxy.size.height * horizon / shoreline * 4 / 3)
            let height = width * 0.75
            let x = min(0, max(proxy.size.width - width, proxy.size.width / 2 - width * landmarkX))
            let y = min(0, proxy.size.height * horizon - height * shoreline)
            LakeLandscape(location.background)
                .frame(width: width, height: height)
                .offset(x: x, y: y)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .overlay {
                    if night {
                        LinearGradient(
                            colors: [Color(hex: 0x293F72), Color(hex: 0x5184B1), Color(hex: 0x324F79)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .blendMode(.multiply)
                    }
                }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

struct StopNumber: View {
    let location: LakeLocation

    var body: some View {
        Text(verbatim: String(location.id.suffix(2)))
            .font(.lake(.caption, weight: .heavy).monospacedDigit())
            .tracking(1)
            .foregroundStyle(Color.catchGold)
            .accessibilityHidden(true)
    }
}

struct StopModeSymbol: View {
    let mode: LakeMode
    var size: CGFloat = 25

    var body: some View {
        Group {
            switch mode {
            case .day:
                Image(systemName: "sun.max.fill")
                    .foregroundStyle(Color.catchGold)
            case .night:
                Image(systemName: "moon.stars.fill")
                    .foregroundStyle(Color.iceBlue)
            case .lantern:
                LakeSymbol("btnLantern", size: size)
            case .memory:
                LakeSymbol("btnMemory", size: size)
            }
        }
        .font(.system(size: size * 0.82, weight: .semibold, design: .rounded))
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct FieldRowLink: View {
    @Environment(LakeGame.self) private var game
    let title: String
    var icon: String?
    var system: String?
    var cue: LakeCue = .tap
    let action: () -> Void

    var body: some View {
        Button {
            game.cue(cue)
            action()
        } label: {
            HStack(spacing: 14) {
                if let icon {
                    LakeSymbol(icon, size: 29)
                        .accessibilityHidden(true)
                } else if let system {
                    Image(systemName: system)
                        .font(.title3)
                        .foregroundStyle(Color.catchGold)
                        .frame(width: 29)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.lake(.body))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(Color.snow)
                Spacer(minLength: 8)
                HStack(spacing: 2) {
                    Capsule()
                        .fill(Color.iceBlue.opacity(0.54))
                        .frame(width: 17, height: 1)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(Color.iceBlue)
                .accessibilityHidden(true)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 8)
            .frame(minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(LakePressStyle())
    }
}

struct FieldSeparator: View {
    var body: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [Color.iceBlue.opacity(0.09), Color.iceBlue.opacity(0.36), Color.iceBlue.opacity(0.09)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

struct FieldScroll<Content: View>: View {
    @Environment(LakeGame.self) private var game
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                content
            }
            .dismissGuideOnScroll(game)
            .onChange(of: game.tip?.target) { _, key in
                guard let key, key != "radio" else { return }
                withAnimation(game.gentle ? nil : .smooth(duration: 0.22)) {
                    reader.scrollTo("guide.\(key)")
                }
            }
        }
    }
}

extension View {
    func fieldTarget(_ key: String) -> some View {
        miraTarget(key).id("guide.\(key)")
    }

    func recordStationBounds(id: String) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: StationBounds.self,
                    value: [id: proxy.frame(in: .named("visibleStations"))]
                )
            }
        }
    }
}

nonisolated struct StationBounds: PreferenceKey {
    static var defaultValue: [String: CGRect] { [:] }

    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }

    static func visible(
        frames: [String: CGRect],
        ids: [String],
        preferred: String?,
        height: CGFloat
    ) -> String? {
        let present = ids.filter { id in
            guard let frame = frames[id] else { return false }
            return frame.minY >= 0 && frame.maxY <= height
        }
        if let preferred, present.contains(preferred) { return preferred }
        if let first = present.first { return first }
        let intersecting = ids.compactMap { id -> (String, CGFloat)? in
            guard let frame = frames[id] else { return nil }
            let overlap = min(frame.maxY, height) - max(frame.minY, 0)
            return overlap > 0 ? (id, overlap) : nil
        }
        return intersecting.max { $0.1 < $1.1 }?.0
    }
}
