import Foundation
import SwiftUI

struct FishingTitle: View {
    let size: CGFloat
    let gentle: Bool
    var upper: Double = 1
    var lower: Double = 1

    var body: some View {
        VStack(spacing: -size * 0.16) {
            word("FISHING", gold: false, reveal: upper)
            word("BELOW ZERO", gold: true, reveal: lower)
        }
        .compositingGroup()
        .shadow(color: Color(hex: 0x020F38).opacity(0.95), radius: 5, y: 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Fishing Below Zero")
    }

    private func word(_ text: String, gold: Bool, reveal: Double) -> some View {
        let edge = gold ? Color(hex: 0xA13C03) : Color(hex: 0x07549C)
        let highlight = gold ? Color(hex: 0xFFFBA9) : Color.white
        let base = gold ? Color(hex: 0xFF950D) : Color(hex: 0x45C4FF)
        let letters = Text(verbatim: text)
            .font(.system(size: size * (gold ? 0.71 : 1), weight: .black, design: .rounded))
            .italic()
            .tracking(-size * 0.024)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        return letters
            .foregroundStyle(LinearGradient(
                stops: [
                    .init(color: highlight, location: 0.15),
                    .init(color: Color(hex: gold ? 0xFFE873 : 0xC8F6FF), location: 0.47),
                    .init(color: base, location: 0.52),
                    .init(color: highlight, location: 0.92)
                ],
                startPoint: .top, endPoint: .bottom
            ))
            .background {
                letters.foregroundStyle(edge)
                    .offset(y: size * 0.055)
                    .shadow(color: .black.opacity(0.72), radius: 1.5, y: 1)
            }
            .offset(y: gentle ? 0 : (1 - reveal) * 9)
            .scaleEffect(gentle ? 1 : 0.9 + reveal * 0.1)
            .opacity(reveal)
    }
}

struct LoadingArt: View {
    @Environment(LakeGame.self) private var game
    let elapsed: Double
    let gentle: Bool
    var ready = true
    @State private var release: Double?
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 66

    var body: some View {
        GeometryReader { proxy in
            let scene = LakeOpening(
                size: proxy.size,
                elapsed: elapsed,
                release: release,
                toHome: game.hasFinishedIntro
            )
            ZStack {
                Image("lakeCover")
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                    .accessibilityHidden(true)
                if !gentle {
                    Canvas { context, _ in
                        scene.drawWeather(in: context)
                        scene.drawLine(in: context)
                        scene.drawReel(in: context)
                    }
                    .accessibilityHidden(true)
                }
                title(in: scene)
                indicator(in: scene)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .background(Color.deepIce)
            .clipped()
        }
        .ignoresSafeArea()
        .onChange(of: ready, initial: true) { _, available in
            release = available ? max(3.35, elapsed) : nil
        }
    }

    private func title(in scene: LakeOpening) -> some View {
        let first = scene.fade(1.05, 1.47)
        let second = scene.fade(1.13, 1.55)
        let size = min(titleSize, scene.size.width * 0.16, scene.size.height * 0.079)
        return FishingTitle(size: size, gentle: gentle, upper: first, lower: second)
            .frame(width: scene.size.width - 44)
            .position(scene.titleCenter)
            .accessibilityHidden(second < 0.5)
    }

    private var loadingCaption: String {
        switch elapsed {
        case 2.4..<3.8: "Packing the Field Guide…"
        case 3.8..<5.2: "Checking the ice…"
        default: "Preparing Lake News…"
        }
    }

    private func indicator(in scene: LakeOpening) -> some View {
        let reveal = scene.fade(0, 0.32)
        let caption = loadingCaption
        return ZStack {
            ProgressView()
                .progressViewStyle(.circular)
                .controlSize(.regular)
                .tint(Color.catchGold)
                .frame(width: 32, height: 32)
                .background(Color.deepIce.opacity(0.92), in: Circle())
                .position(scene.reel)
                .accessibilityLabel(caption)
            Text(caption)
                .contentTransition(.opacity)
                .font(.lake(.subheadline))
                .foregroundStyle(Color.snow)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 15)
                .padding(.vertical, 7)
                .background(LinearGradient.lakeGlass, in: Capsule())
                .overlay { Capsule().strokeBorder(Color.iceBlue.opacity(0.55)) }
                .animation(gentle ? nil : .easeInOut(duration: 0.2), value: caption)
                .frame(maxWidth: scene.size.width - 32)
                .position(
                    x: scene.reel.x,
                    y: scene.reel.y + (gentle ? 42 : 75)
                )
                .accessibilityHidden(true)
        }
        .opacity(reveal)
    }
}

private struct LakeOpening {
    let size: CGSize
    let elapsed: Double
    let release: Double?
    let cover: CGRect
    let hole: CGPoint
    let lamp: CGPoint
    let reel: CGPoint
    let titleCenter: CGPoint
    let destination: CGPoint

    init(size: CGSize, elapsed: Double, release: Double?, toHome: Bool) {
        self.size = size
        self.elapsed = elapsed
        self.release = release
        let scale = max(size.width / 841, size.height / 1870)
        let width = 841 * scale
        let height = 1870 * scale
        let frame = CGRect(
            x: (size.width - width) / 2,
            y: (size.height - height) / 2,
            width: width,
            height: height
        )
        cover = frame
        hole = CGPoint(x: frame.minX + 245 * scale, y: frame.minY + 1102 * scale)
        lamp = CGPoint(x: frame.minX + 89 * scale, y: frame.minY + 895 * scale)
        reel = CGPoint(x: size.width * 0.5, y: min(size.height * 0.765, size.height - 122))
        titleCenter = CGPoint(x: size.width / 2, y: size.height * 0.185)
        destination = CGPoint(x: size.width / 2, y: size.height * (toHome ? 0.615 : 0.51))
    }

    func fade(_ start: Double, _ end: Double) -> Double {
        let amount = fraction(start, end)
        return amount * amount * (3 - 2 * amount)
    }

    private func fraction(_ start: Double, _ end: Double) -> Double {
        min(1, max(0, (elapsed - start) / max(0.001, end - start)))
    }

    private var ending: Double {
        guard let release else { return 0 }
        return fade(release, min(5.99, release + 0.45))
    }

    private var rotation: Angle {
        if elapsed <= 1.05 {
            let time = fraction(0.32, 1.05)
            return .degrees(time * time * (301 - 121 * time))
        }
        if elapsed <= 2.15 {
            return .degrees(180 + 360 * fraction(1.05, 2.15))
        }
        if elapsed <= 3.35 {
            let time = fraction(2.15, 3.35)
            return .degrees(540 + 60 * (1 - pow(1 - time, 6)) + 30 * time)
        }
        let wait = min(elapsed, release ?? elapsed) - 3.35
        var angle = 630 + 25 * wait
        if let release {
            let duration = min(0.45, max(0.001, 5.99 - release))
            let time = fraction(release, release + duration)
            angle += 25 * duration * (time - 0.5 * time * time)
        }
        return .degrees(angle)
    }

    func drawWeather(in source: GraphicsContext) {
        guard elapsed > 0 else { return }
        var context = source
        let horizon = cover.minY + cover.height * 0.618
        var edge = Path()
        edge.move(to: CGPoint(x: 0, y: horizon))
        edge.addCurve(
            to: CGPoint(x: size.width, y: horizon + 1),
            control1: CGPoint(x: size.width * 0.26, y: horizon + 1.5),
            control2: CGPoint(x: size.width * 0.61, y: horizon - 1.4)
        )
        context.blendMode = .screen
        let strength = fade(0, 0.32) * (1 - 0.68 * fade(0.32, 1.2))
        context.stroke(
            edge,
            with: .linearGradient(
                Gradient(colors: [.clear, Color.aurora.opacity(strength), .clear]),
                startPoint: CGPoint(x: -20, y: horizon),
                endPoint: CGPoint(x: size.width + 20, y: horizon)
            ),
            lineWidth: 1.1
        )
        if elapsed > 1.05 {
            drawSky(in: context)
        }
        if elapsed > 2.15 {
            snow(in: context, near: false)
            snow(in: context, near: true)
        }
    }

    private func drawSky(in source: GraphicsContext) {
        var context = source
        let travel = fade(1.05, 2.15)
        let level = cover.minY + cover.height * 0.28
        let high = level - 18 * CGFloat(travel)
        context.opacity = travel * (1 - 0.76 * fade(2.4, 3.8))
        for band in 0..<18 {
            let rise = CGFloat(band)
            let base = high - rise * 2.2
            var ribbon = Path()
            ribbon.move(to: CGPoint(x: -10, y: base - 16))
            ribbon.addCurve(
                to: CGPoint(x: size.width + 10, y: base - 31),
                control1: CGPoint(x: size.width * 0.27, y: base + 52 - rise),
                control2: CGPoint(x: size.width * 0.83, y: base + 8 + rise * 1.1)
            )
            let opacity = 0.24 * pow(1 - Double(band) / 18, 2)
            context.stroke(
                ribbon,
                with: .linearGradient(
                    Gradient(colors: [
                        Color.aurora.opacity(opacity),
                        Color.aurora.opacity(0.05 * opacity),
                        Color(hex: 0x7DF3D2).opacity(opacity)
                    ]),
                    startPoint: CGPoint(x: 0, y: base),
                    endPoint: CGPoint(x: size.width, y: base)
                ),
                lineWidth: 3
            )
        }
    }

    private func snow(in source: GraphicsContext, near: Bool) {
        var context = source
        let drift = elapsed - 2.15
        let speed = near ? 44.0 : 20.0
        let count = near ? 16 : 32
        let exclusions = CGRect(
            x: 16,
            y: titleCenter.y - 78,
            width: size.width - 32,
            height: 156
        )
        context.opacity = fade(2.15, 2.54)
        for index in 0..<count {
            let seed = index * 2 + (near ? 1 : 0)
            let x = size.width * CGFloat((seed * 83 + 13) % 157) / 157
            let y = size.height * CGFloat((seed * seed * 71 + 23) % 251) / 251
            let offset = sin(Double(seed) + drift * 1.24) * (near ? 8 : 3)
            let point = CGPoint(
                x: x + CGFloat(offset),
                y: (y + CGFloat(drift * speed)).truncatingRemainder(dividingBy: max(1, size.height))
            )
            if exclusions.contains(point) || (abs(point.x - reel.x) < 112 && abs(point.y - reel.y) < 108) {
                continue
            }
            let radius: CGFloat = near ? 1.35 : 0.75
            context.fill(
                circle(at: point, radius: radius),
                with: .color(Color.snow.opacity(near ? 0.68 : 0.46))
            )
        }
    }

    private var lineOrigin: CGPoint {
        CGPoint(x: reel.x + 52, y: reel.y)
    }

    private var firstKnot: CGPoint {
        CGPoint(x: lineOrigin.x + 4, y: reel.y - size.height * 0.12)
    }

    private var lastKnot: CGPoint {
        CGPoint(x: hole.x - size.width * 0.08, y: hole.y + size.height * 0.08)
    }

    private func linePoint(_ time: Double) -> CGPoint {
        let t = CGFloat(time)
        let s = 1 - t
        let a = s * s * s
        let b = 3 * s * s * t
        let c = 3 * s * t * t
        let d = t * t * t
        return CGPoint(
            x: a * lineOrigin.x + b * firstKnot.x + c * lastKnot.x + d * hole.x,
            y: a * lineOrigin.y + b * firstKnot.y + c * lastKnot.y + d * hole.y
        )
    }

    func drawLine(in source: GraphicsContext) {
        guard elapsed > 1.05 else { return }
        var context = source
        let wind = fade(1.05, 1.56)
        let cast = fade(1.56, 2.15)
        var cable = Path()
        for index in 0...68 {
            let time = Double(index) / 68
            let angle = CGFloat(1.84 * Double.pi * (1 - time * wind))
            let point = CGPoint(x: reel.x + 52 * cos(angle), y: reel.y + 52 * sin(angle))
            if index == 0 {
                cable.move(to: point)
            } else {
                cable.addLine(to: point)
            }
        }
        if cast > 0 {
            var trail = Path()
            trail.move(to: lineOrigin)
            trail.addCurve(to: hole, control1: firstKnot, control2: lastKnot)
            cable.addPath(trail.trimmedPath(from: 0, to: CGFloat(cast)))
        }
        context.opacity = 1 - ending * 0.68
        context.stroke(cable, with: .color(Color.deepIce.opacity(0.65)), lineWidth: 2.5)
        context.stroke(
            cable,
            with: .linearGradient(
                Gradient(colors: [Color.catchGold, Color.lampGlow, Color.catchGold]),
                startPoint: reel,
                endPoint: hole
            ),
            lineWidth: 1.15
        )
        if cast > 0 && cast < 1 {
            glint(at: linePoint(cast), radius: 11, strength: 0.85, in: source)
        }
        guard elapsed >= 2.15 else { return }
        for index in 0..<3 {
            let start = 2.15 + 0.295 * Double(index)
            let time = fraction(start, start + 0.61)
            if time > 0 && time < 1 {
                glint(at: linePoint(time), radius: 10, strength: sin(time * .pi), in: source)
            }
        }
        glint(at: lamp, radius: 26, strength: 0.42 + 0.16 * sin(elapsed * 6), in: source)
        glint(at: hole, radius: 14, strength: 0.35 + 0.17 * cos(elapsed * 4), in: source)
        if ending > 0 {
            let returning = linePoint(max(0, 1 - ending * 0.56))
            let blending = CGFloat(ending * ending)
            let incoming = CGPoint(
                x: returning.x + (destination.x - returning.x) * blending,
                y: returning.y + (destination.y - returning.y) * blending
            )
            glint(at: incoming, radius: 16 + 18 * ending, strength: 0.92, in: source)
        }
    }

    private func glint(at point: CGPoint, radius: CGFloat, strength: Double, in source: GraphicsContext) {
        var context = source
        context.opacity = strength
        context.blendMode = .screen
        context.fill(
            circle(at: point, radius: radius),
            with: .radialGradient(
                Gradient(colors: [Color.snow, Color.catchGold.opacity(0.45), .clear]),
                center: point,
                startRadius: 0,
                endRadius: radius
            )
        )
        context.fill(circle(at: point, radius: 1.9), with: .color(Color.snow))
    }

    private func circle(at center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        ))
    }

    func drawReel(in source: GraphicsContext) {
        guard elapsed > 0.32 else { return }
        var context = source
        let reveal = fade(0.32, 1.05)
        context.translateBy(x: reel.x, y: reel.y)
        context.opacity = 1 - ending * 0.5
        let rim = circle(at: .zero, radius: 46.5)
        let well = circle(at: .zero, radius: 43.5)
        let copper = metal(radius: 46)
        let paint = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [Color(hex: 0x1762B7), Color(hex: 0x062352), Color(hex: 0x113F89)]),
            startPoint: CGPoint(x: -38, y: -38),
            endPoint: CGPoint(x: 38, y: 38)
        )
        context.fill(
            circle(at: .zero, radius: 48),
            with: .color(Color.deepIce.opacity(0.9 * reveal))
        )
        context.stroke(
            rim.trimmedPath(from: 0, to: CGFloat(reveal)),
            with: copper,
            style: StrokeStyle(lineWidth: 3, lineCap: .round)
        )
        context.opacity *= fade(0.42, 0.88)
        context.fill(well, with: paint)
        context.stroke(well, with: .color(Color(hex: 0x4B3122)), lineWidth: 1.2)
        context.stroke(circle(at: .zero, radius: 41.5), with: copper, lineWidth: 0.85)
        context.stroke(circle(at: .zero, radius: 21), with: copper, lineWidth: 1.4)
        context.stroke(circle(at: .zero, radius: 18), with: .color(Color.deepIce), lineWidth: 4)
        context.rotate(by: rotation)
        for index in 0..<6 {
            let angle = CGFloat(index) * .pi / 3
            let hole = CGPoint(x: 31 * cos(angle), y: 31 * sin(angle))
            let rim = circle(at: hole, radius: 6.5)
            context.fill(rim, with: .color(Color(hex: 0x04111D)))
            context.stroke(rim, with: copper, lineWidth: 0.95)
            context.stroke(
                circle(at: hole, radius: 5.2).trimmedPath(from: 0.06, to: 0.37),
                with: .color(Color.frost.opacity(0.29)),
                lineWidth: 0.7
            )
        }
        for index in 0..<48 {
            let angle = CGFloat(index) * .pi / 24
            let inside: CGFloat = index.isMultiple(of: 4) ? 38.8 : 39.9
            var notch = Path()
            notch.move(to: CGPoint(x: inside * cos(angle), y: inside * sin(angle)))
            notch.addLine(to: CGPoint(x: 41 * cos(angle), y: 41 * sin(angle)))
            context.stroke(notch, with: .color(Color.catchGold.opacity(0.82)), lineWidth: 0.85)
        }
        context.rotate(by: .degrees(-30))
        let arm = Path(roundedRect: CGRect(x: 18.5, y: -2.7, width: 23, height: 5.4), cornerRadius: 2.5)
        context.fill(arm, with: copper)
        let knob = CGPoint(x: 40, y: 0)
        let grip = circle(at: knob, radius: 5.8)
        context.fill(grip, with: .color(Color(hex: 0x4E291E)))
        context.stroke(grip, with: copper, lineWidth: 1.4)
        context.fill(circle(at: knob, radius: 2.8), with: .color(Color.catchGold))
        context.fill(circle(at: CGPoint(x: 39, y: -1), radius: 1.1), with: .color(Color.snow))
    }

    private func metal(radius: CGFloat) -> GraphicsContext.Shading {
        .linearGradient(
            Gradient(colors: [
                Color(hex: 0xBD5911),
                Color(hex: 0xFFF8BF),
                Color(hex: 0xFFC932),
                Color(hex: 0xBE5E04),
                Color(hex: 0xFFE766)
            ]),
            startPoint: CGPoint(x: -radius, y: -radius),
            endPoint: CGPoint(x: radius, y: radius)
        )
    }
}
