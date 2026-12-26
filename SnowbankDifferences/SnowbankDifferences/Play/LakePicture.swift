import SwiftUI

struct LakePicture: View, Equatable {
    let location: LakeLocation
    let task: LakeTask
    let variantB: Bool
    private let scene: SearchScene
    private let light: SceneDaylight
    private let drawingScale: CGFloat
    @State private var textured: Bool

    init(location: LakeLocation, task: LakeTask, variantB: Bool, scene: SearchScene? = nil) {
        self.location = location
        self.task = task
        self.variantB = variantB
        self.scene = scene ?? SearchScene(task: task)
        self.light = SceneDaylight(location: location, task: task)
        self.drawingScale = scene == nil ? 1 : 3
        self._textured = State(initialValue: LakeImageCache.texturesReady(for: task))
    }

    nonisolated static func == (lhs: LakePicture, rhs: LakePicture) -> Bool {
        lhs.task.id == rhs.task.id && lhs.variantB == rhs.variantB && lhs.drawingScale == rhs.drawingScale
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                LakeLandscape(location.background, full: drawingScale > 1)
                    .frame(width: size.width, height: size.height)
                    .saturation(light.saturation)
                    .colorMultiply(light.filter)
                    .overlay { light.horizon(in: size) }
                ForEach(scene.objects) { object in
                    if object.visible(inB: variantB) {
                        FieldItem(
                            item: object.item,
                            targetID: object.target?.id,
                            variantB: object.target != nil && variantB,
                            grain: textured ? LakeImageCache.texture(for: object.item) : nil
                        )
                        .frame(
                            width: size.width * object.box.width * drawingScale,
                            height: size.height * object.box.height * drawingScale
                        )
                        .colorMultiply(light.bounce)
                        .scaleEffect(1 / drawingScale)
                        .position(
                            x: size.width * object.box.midX,
                            y: size.height * object.box.midY
                        )
                    }
                }
                light.reflection(in: size)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .task(id: task.id) {
            guard !textured else { return }
            let ready = await LakeImageCache.completeTextures(for: task)
            if !Task.isCancelled { textured = ready }
        }
        .accessibilityHidden(true)
    }
}

private struct SceneDaylight {
    let palette: SceneTint
    let source: UnitPoint
    let night: Bool
    let dusk: Bool
    let lantern: Bool

    init(location: LakeLocation, task: LakeTask) {
        night = task.mode == .night || task.mode == .lantern
        lantern = task.mode == .lantern
        dusk = task.mode == .memory && ["L01", "L04", "L05", "L10", "L12"].contains(location.id)
        switch task.light {
        case "lantern amber", "warm canvas", "firelight", "lamplit planks", "hearth glow",
             "coal embers", "copper dusk", "lighthouse glow", "harbour glow", "window light":
            palette = .fire
        case "apricot dawn", "rose afterglow", "late afternoon", "pink daylight", "peach afternoon":
            palette = .blush
        case "low winter sun", "low morning sun", "gold needles", "sunlit haze", "pale ochre":
            palette = .sun
        case "silver moon", "moonlit birches", "starlight", "midnight", "deep blue",
             "blue night", "blue midnight", "cold harbour night":
            palette = .moon
        case "indigo night", "violet dusk", "striped shadows":
            palette = .violet
        case "light under ice", "aurora and sunset", "green twilight", "green night", "glacier blue":
            palette = .mint
        case "hazy noon", "misty dawn", "late snow", "fog blue", "pearl dawn", "soft overcast":
            palette = .haze
        default:
            palette = .openSky
        }
        switch location.id {
        case "L01": source = UnitPoint(x: 0.31, y: 0.15)
        case "L02", "L10": source = UnitPoint(x: 0.78, y: 0.12)
        case "L03": source = UnitPoint(x: 0.39, y: 0.16)
        case "L04", "L06", "L09": source = UnitPoint(x: 0.71, y: 0.16)
        case "L05", "L07": source = UnitPoint(x: 0.25, y: 0.14)
        case "L11": source = UnitPoint(x: 0.32, y: 0.18)
        default: source = UnitPoint(x: 0.48, y: 0.1)
        }
    }

    var filter: Color {
        if lantern { return Color(hex: 0x94B2D0) }
        if night { return Color(hex: 0x779CC7) }
        if dusk { return Color(hex: 0xCAD7E8) }
        return Color(hex: 0xF9FBFF)
    }

    var saturation: Double {
        if night { return 0.94 }
        return palette == .haze ? 0.88 : 1.08
    }

    var bounce: Color {
        if night { return Color(hex: 0xDEECFA) }
        if dusk { return Color(hex: 0xEEF4FF) }
        return .white
    }

    func horizon(in size: CGSize) -> some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: palette.sky.opacity(night ? 0.66 : 0.12), location: 0),
                    .init(color: palette.sky.opacity(night ? 0.25 : 0.03), location: 0.22),
                    .init(color: Color.clear, location: 0.43)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [palette.glow.opacity(night ? 0.32 : 0.21), palette.glow.opacity(0)],
                center: source,
                startRadius: 0,
                endRadius: size.width * (night ? 0.18 : 0.38)
            )
            if palette == .fire {
                RadialGradient(
                    colors: [Color(hex: 0xFFDE92).opacity(0.65), Color.copper.opacity(0)],
                    center: source,
                    startRadius: 0,
                    endRadius: size.width * 0.06
                )
            }
        }
    }

    func reflection(in size: CGSize) -> some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Color.clear, location: 0.18),
                    .init(color: palette.glow.opacity(night ? 0.08 : 0.045), location: 0.4),
                    .init(color: Color.clear, location: 0.75),
                    .init(color: palette.sky.opacity(night ? 0.15 : 0.055), location: 1)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color.clear, Color.deepIce.opacity(night ? 0.26 : 0.09)],
                center: UnitPoint(x: 0.49, y: 0.56),
                startRadius: size.width * 0.35,
                endRadius: size.width * 0.7
            )
        }
    }
}

private enum SceneTint {
    case fire, blush, sun, moon, violet, mint, haze, openSky

    var sky: Color {
        switch self {
        case .fire: Color(hex: 0x102552)
        case .blush: Color(hex: 0xB26778)
        case .sun: Color(hex: 0x97835D)
        case .moon: Color(hex: 0x091C47)
        case .violet: Color(hex: 0x392659)
        case .mint: Color(hex: 0x043646)
        case .haze: Color(hex: 0x9AA9C1)
        case .openSky: Color(hex: 0x4786A9)
        }
    }

    var glow: Color {
        switch self {
        case .fire: Color(hex: 0xFFAB54)
        case .blush: Color(hex: 0xFFA87A)
        case .sun: Color(hex: 0xFFDA89)
        case .moon: Color(hex: 0xBAE8FF)
        case .violet: Color(hex: 0xE2B4FF)
        case .mint: Color(hex: 0x6BFFD3)
        case .haze: Color(hex: 0xEAE6FF)
        case .openSky: Color(hex: 0xFFEDC4)
        }
    }
}
