import SwiftUI

struct SearchPulse: Identifiable {
    enum Event {
        case found(String)
        case repeatTouch(String)
        case hint(String)
        case miss(CGPoint, lower: Bool)
        case beyondLight
        case study
    }

    let id = UUID()
    let event: Event

    init(_ event: Event) {
        self.event = event
    }

    func drawsLine(for target: String) -> Bool {
        if case .found(let selected) = event {
            return selected == target
        }
        return false
    }

    func flashes(_ target: String) -> Bool {
        switch event {
        case .hint(let selected), .repeatTouch(let selected):
            return selected == target
        default:
            return false
        }
    }

    var message: String? {
        switch event {
        case .beyondLight: "Tap inside the light."
        case .study: "Switch to Search to mark a change."
        default: nil
        }
    }
}

enum PictureCommand {
    case inspect(CGPoint)
    case illuminate(CGPoint)
}

struct ComparisonPicture: View {
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.colorSchemeContrast) private var contrast
    let location: LakeLocation
    let task: LakeTask
    let scene: SearchScene
    let attempt: LakeAttempt
    let camera: SearchViewport
    let variantB: Bool
    let pulse: SearchPulse?
    let gentle: Bool
    let shutter: Double
    let perform: (PictureCommand) -> Void

    private var frame: CGRect {
        CGRect(origin: .zero, size: camera.size)
    }

    private var name: String {
        if task.mode == .memory {
            return variantB ? "Search picture" : "Study picture"
        }
        return variantB ? "Bottom picture" : "Top picture"
    }

    var body: some View {
        let border = RoundedRectangle(cornerRadius: 6, style: .continuous)
        ZStack {
            LakePicture(location: location, task: task, variantB: variantB, scene: scene)
                .equatable()
                .frame(width: frame.width, height: frame.height)
                .scaleEffect(camera.zoom)
                .offset(camera.offset)
            if task.mode == .lantern {
                LanternBeam(camera: camera, pulse: pulse, gentle: gentle)
            }
            marks
            if let pulse, case .miss(let point, let lower) = pulse.event,
               lower == variantB || task.mode == .memory {
                FrostRing(gentle: gentle)
                    .position(camera.project(point))
                    .id(pulse.id)
            }
            if voiceOver {
                accessibleObjects
            }
            if task.mode == .memory {
                Color.snowFlash
                    .opacity(shutter)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: frame.width, height: frame.height)
        .clipShape(border)
        .overlay {
            border.strokeBorder(Color.deepIce.opacity(0.94), lineWidth: 1)
            border.inset(by: -1).stroke(
                Color.iceBlue.opacity(contrast == .increased ? 1 : 0.58),
                lineWidth: 1
            )
        }
        .accessibilityElement(children: .contain)
        .contentShape(.accessibility, border)
        .accessibilityLabel(name)
    }

    private var marks: some View {
        ForEach(scene.targets) { object in
            let found = attempt.found.contains(object.id)
            if found || attempt.activeHint == object.id {
                let animateLine = pulse?.drawsLine(for: object.id) == true
                let flashes = pulse?.flashes(object.id) == true
                ForEach(object.regions.indices, id: \.self) { index in
                    let box = camera.project(object.regions[index])
                    let padded = box.insetBy(dx: -3, dy: -3)
                    DifferenceOutline(
                        found: found,
                        drawing: animateLine,
                        gentle: gentle,
                        flash: flashes ? pulse?.id : nil
                    )
                    .frame(width: padded.width, height: padded.height)
                    .anchorPreference(key: FindAnchorKey.self, value: .bounds) { anchor in
                        guard animateLine, padded.intersects(frame) else { return [:] }
                        let source: FindAnchor = variantB ? .lower : .upper
                        return [source: anchor]
                    }
                    .position(x: padded.midX, y: padded.midY)
                    .id("\(object.id).\(index).\(found)")
                }
                if found, let position = checkPosition(for: object) {
                    FindCheck(
                        draw: animateLine,
                        gentle: gentle,
                        isFish: object.item == "mitten" || object.item == "glove"
                    )
                    .position(position)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func checkPosition(for object: SceneObject) -> CGPoint? {
        let visible = frame.insetBy(dx: 8, dy: 8)
        let obstacles = scene.targets
            .filter { $0.id != object.id }
            .flatMap { $0.regions }
            .map { camera.project($0).insetBy(dx: -10, dy: -10) }
        for area in object.regions {
            let box = camera.project(area)
            let positions = [
                CGPoint(x: box.maxX, y: box.minY),
                CGPoint(x: box.minX, y: box.minY),
                CGPoint(x: box.maxX, y: box.maxY),
                CGPoint(x: box.minX, y: box.maxY),
                CGPoint(x: box.midX, y: box.minY - 5),
                CGPoint(x: box.midX, y: box.maxY + 5)
            ]
            if let safe = positions.first(where: { point in
                visible.contains(point) && !obstacles.contains { $0.contains(point) }
            }) {
                return safe
            }
        }
        return nil
    }

    private var accessibleObjects: some View {
        ForEach(Array(scene.readingOrder.enumerated()), id: \.element.id) { index, object in
            let visible = camera.project(object.box).intersection(frame)
            if !visible.isNull, let aim = accessiblePoint(object) {
                let lit = task.mode != .lantern || camera.isLit(aim)
                let detail = lit ? object.description(inB: variantB) : "Outside the light"
                let label = "\(name), area \(index + 1). \(detail)"
                let found = attempt.found.contains(object.id)
                let highlighted = attempt.activeHint == object.id
                let status = found ? "Found" : (highlighted ? "Hint" : "")
                let button = Button {
                    perform(.inspect(aim))
                } label: {
                    Color.clear
                        .frame(width: visible.width, height: visible.height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(label)
                .accessibilityValue(status)
                .accessibilitySortPriority(Double(scene.readingOrder.count - index))
                .position(x: visible.midX, y: visible.midY)
                if task.mode == .lantern {
                    button.accessibilityAction(named: Text("Move light here")) {
                        perform(.illuminate(aim))
                    }
                } else {
                    button
                }
            }
        }
    }

    private func accessiblePoint(_ object: SceneObject) -> CGPoint? {
        var fallback: CGPoint?
        for area in object.regions {
            let visible = camera.project(area).intersection(frame)
            guard !visible.isNull, !visible.isEmpty else { continue }
            let point = CGPoint(x: visible.midX, y: visible.midY)
            if task.mode != .lantern || camera.isLit(point) {
                return point
            }
            if fallback == nil {
                fallback = point
            }
        }
        return fallback
    }
}

enum FindAnchor: Hashable {
    case counter
    case upper
    case lower
}

struct FindAnchorKey: PreferenceKey {
    static var defaultValue: [FindAnchor: Anchor<CGRect>] { [:] }

    static func reduce(
        value: inout [FindAnchor: Anchor<CGRect>],
        nextValue: () -> [FindAnchor: Anchor<CGRect>]
    ) {
        value.merge(nextValue()) { older, _ in older }
    }
}

struct ClosingLoop: View {
    let start: CGRect
    let finish: CGRect
    @State private var moving = false

    var body: some View {
        let target = finish.insetBy(dx: 2, dy: 3)
        let box = moving ? target : start
        RoundedRectangle(cornerRadius: min(box.width, box.height) * 0.41, style: .continuous)
            .stroke(Color.aurora, lineWidth: 2)
            .shadow(color: Color.aurora.opacity(0.7), radius: 4)
            .frame(width: box.width, height: box.height)
            .position(x: box.midX, y: box.midY)
            .opacity(moving ? 0.28 : 0.94)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.165)) {
                    moving = true
                }
            }
    }
}

struct LanternBeam: View {
    let camera: SearchViewport
    let pulse: SearchPulse?
    let gentle: Bool

    var body: some View {
        let center = camera.beamCenter
        let radius = camera.radius
        let unit = UnitPoint(
            x: center.x / max(1, camera.size.width),
            y: center.y / max(1, camera.size.height)
        )
        ZStack {
            RadialGradient(
                stops: [
                    .init(color: Color.clear, location: 0),
                    .init(color: Color.deepIce.opacity(0.23), location: 0.43),
                    .init(color: Color.deepIce.opacity(0.65), location: 1)
                ],
                center: unit,
                startRadius: radius,
                endRadius: radius + camera.penumbra
            )
            Circle()
                .stroke(Color.deepIce.opacity(0.74), lineWidth: 2)
                .overlay {
                    Circle().stroke(Color.lampGlow, lineWidth: 0.95)
                    if let pulse, case .beyondLight = pulse.event {
                        Circle()
                            .stroke(Color.catchGold, lineWidth: 3)
                            .modifier(MomentaryGlint(gentle: gentle))
                            .id(pulse.id)
                    }
                }
                .frame(width: 2 * radius, height: 2 * radius)
                .position(center)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct DifferenceOutline: View {
    let found: Bool
    let drawing: Bool
    let gentle: Bool
    let flash: UUID?
    @State private var fraction: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let corner = min(proxy.size.width, proxy.size.height) * 0.41
            let loop = RoundedRectangle(cornerRadius: corner, style: .continuous)
            let accent: Color = found ? .aurora : .catchGold
            let dashes: [CGFloat] = found ? [] : [5, 4]
            let path = loop.trim(from: 0, to: gentle ? 1 : fraction)
            let underlay = StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: dashes)
            let stroke = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: dashes)
            ZStack {
                path.stroke(Color.deepIce.opacity(0.95), style: underlay)
                path.stroke(accent, style: stroke)
                if let flash {
                    loop.stroke(Color.snow, style: stroke)
                        .shadow(color: accent, radius: 3)
                        .modifier(MomentaryGlint(gentle: gentle))
                        .id(flash)
                }
            }
        }
        .opacity(gentle ? fraction : 1)
        .onAppear {
            if drawing || !found {
                withAnimation(.easeOut(duration: gentle ? 0.12 : 0.26)) {
                    fraction = 1
                }
            } else {
                fraction = 1
            }
        }
    }
}

struct FindCheck: View {
    let draw: Bool
    let gentle: Bool
    let isFish: Bool
    @State private var shown = false

    var body: some View {
        let accent = isFish ? Color.catchGold : Color.aurora
        ZStack {
            Circle().fill(Color.deepIce)
            Circle().strokeBorder(accent, lineWidth: 1.15)
            Image(systemName: "checkmark")
                .font(.system(size: 9, weight: .heavy, design: .rounded))
                .foregroundStyle(accent)
        }
        .frame(width: 15, height: 15)
        .opacity(shown ? 1 : 0)
        .scaleEffect(gentle || shown ? 1 : 0.45)
        .overlay {
            if isFish && draw && !gentle {
                ForEach(0..<3, id: \.self) { index in
                    Image(systemName: "sparkle")
                        .font(.system(size: index == 1 ? 12 : 8, weight: .bold, design: .rounded))
                        .foregroundStyle(index == 1 ? Color.snow : accent)
                        .shadow(color: .catchGold, radius: 2)
                        .offset(x: shown ? CGFloat(index - 1) * 16 : 0, y: shown ? (index == 1 ? -19 : -6) : 0)
                        .opacity(shown ? 0 : 1)
                        .animation(.easeOut(duration: 0.42).delay(0.13), value: shown)
                }
            }
        }
        .onAppear {
            if draw {
                withAnimation(.easeOut(duration: 0.12).delay(gentle ? 0 : 0.17)) {
                    shown = true
                }
            } else {
                shown = true
            }
        }
    }
}

private struct MomentaryGlint: ViewModifier {
    let gentle: Bool
    @State private var faded = false

    func body(content: Content) -> some View {
        content
            .opacity(faded ? 0 : 0.95)
            .scaleEffect(gentle || faded ? 1 : 0.95)
            .onAppear {
                withAnimation(.easeOut(duration: gentle ? 0.13 : 0.32)) {
                    faded = true
                }
            }
    }
}

struct FrostRing: View {
    let gentle: Bool
    @State private var faded = false

    var body: some View {
        Circle()
            .stroke(Color.snow.opacity(0.97), lineWidth: 1.6)
            .shadow(color: Color.deepIce, radius: 1)
            .frame(width: 24, height: 24)
            .scaleEffect(gentle || faded ? 1 : 10 / 24)
            .opacity(faded ? 0 : 1)
            .onAppear {
                withAnimation(.easeOut(duration: gentle ? 0.14 : 0.22)) {
                    faded = true
                }
            }
    }
}
