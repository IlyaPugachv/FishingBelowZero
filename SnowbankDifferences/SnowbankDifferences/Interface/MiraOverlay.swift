import SwiftUI

struct MiraOverlay: View {
    @Environment(LakeGame.self) private var game
    let tip: MiraTip
    let anchors: [String: Anchor<CGRect>]

    var body: some View {
        GeometryReader { proxy in
            let viewport = CGRect(origin: .zero, size: proxy.size)
            let frame = anchors[tip.target].map { proxy[$0] } ?? .zero
            let visible = frame.intersection(viewport)
            if !visible.isNull, visible.width > 5, visible.height > 5 {
                MiraCallout(
                    tip: tip,
                    target: visible,
                    viewport: viewport,
                    controls: anchors["tipControls"].map { proxy[$0] }
                )
            } else {
                Color.clear
                    .allowsHitTesting(false)
                    .task {
                        do {
                            try await Task.sleep(for: .milliseconds(500))
                        } catch { return }
                        if game.tip == tip { game.abandonTip() }
                    }
            }
        }
        .accessibilityAction(.escape) { game.dismissMira() }
    }
}

private struct MiraCallout: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @State private var entered = false
    @State private var traced = false
    @State private var luminous = false
    @AccessibilityFocusState private var reading: Bool
    let tip: MiraTip
    let target: CGRect
    let viewport: CGRect
    let controls: CGRect?

    private var window: CGRect {
        target.insetBy(dx: -6, dy: -6)
            .intersection(viewport.insetBy(dx: 2, dy: 2))
    }

    private var reserved: CGRect {
        guard let controls else { return window }
        let group = window.union(controls)
        let room = max(group.minY - 56, viewport.maxY - group.maxY)
        return room >= 100 ? group : window
    }

    private var above: Bool {
        reserved.minY - 56 > viewport.maxY - reserved.maxY
    }

    private var panel: CGRect {
        let start = above ? 56.0 : reserved.maxY + 10
        let end = above ? reserved.minY - 10 : viewport.maxY - 8
        let room = max(76, end - start)
        let height = min(room, type.isAccessibilitySize ? 244 : type >= .xxLarge ? 166 : 132)
        let width = min(viewport.width - 24, 382)
        let y = above ? max(54, end - height - 12) : min(viewport.height - height - 6, start + 12)
        return CGRect(x: viewport.midX - width / 2, y: y, width: width, height: height)
    }

    private var portrait: CGFloat {
        if type.isAccessibilitySize || panel.height < 95 { return 0 }
        return max(56, min(84, panel.width * 0.23))
    }

    private var origin: CGPoint {
        guard portrait > 0 else {
            return CGPoint(x: panel.minX + 24, y: above ? panel.maxY : panel.minY)
        }
        let height = portrait * 1440 / 1200
        return CGPoint(x: panel.minX + 8 + portrait * 0.78, y: panel.midY + height * 0.127)
    }

    private var beam: Path {
        var path = Path()
        let x = min(window.maxX - 10, max(window.minX + 10, window.midX))
        let y = above ? window.minY : window.maxY
        let turn = CGPoint(x: origin.x, y: y + (above ? -10 : 10))
        path.move(to: origin)
        path.addQuadCurve(to: CGPoint(x: x, y: y), control: turn)
        return path
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            shade
            message
            if !game.gentle && portrait > 0 {
                beam.trim(from: 0, to: traced ? 1 : 0)
                    .stroke(
                        LinearGradient(
                            colors: [.copper, .aurora], startPoint: .leading, endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 1.7, lineCap: .round)
                    )
                    .shadow(color: Color.aurora.opacity(0.52), radius: 4)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: viewport.width, height: viewport.height, alignment: .topLeading)
        .task {
            do {
                try await Task.sleep(for: .milliseconds(48))
                withAnimation(.easeOut(duration: 0.18)) { entered = true }
                try await Task.sleep(for: .milliseconds(90))
                withAnimation(.easeInOut(duration: game.gentle ? 0.12 : 0.24)) { traced = true }
                reading = true
                guard !game.gentle else { return }
                try await Task.sleep(for: .milliseconds(240))
                for _ in 0..<2 {
                    withAnimation(.easeInOut(duration: 0.26)) { luminous = true }
                    try await Task.sleep(for: .milliseconds(260))
                    withAnimation(.easeInOut(duration: 0.26)) { luminous = false }
                    try await Task.sleep(for: .milliseconds(260))
                }
            } catch { return }
        }
    }

    private var shade: some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(0.42)
                .ignoresSafeArea()
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .frame(width: window.width, height: window.height)
                .position(x: window.midX, y: window.midY)
                .blendMode(.destinationOut)
        }
        .compositingGroup()
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.aurora, lineWidth: luminous ? 3 : 1.8)
                .shadow(color: Color.aurora.opacity(luminous ? 0.86 : 0.48), radius: luminous ? 9 : 4)
                .frame(width: window.width, height: window.height)
                .position(x: window.midX, y: window.midY)
        }
        .opacity(traced ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var message: some View {
        HStack(spacing: 10) {
            if portrait > 0 {
                Image("miraGuide")
                    .resizable()
                    .scaledToFit()
                    .frame(width: portrait)
                    .shadow(color: .black.opacity(0.36), radius: 5, y: 3)
                    .offset(y: entered || game.gentle ? 0 : 12)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 0) {
                ViewThatFits(in: .vertical) {
                    speech
                    ScrollView { speech }
                }
                HStack(spacing: 8) {
                    Text("MIRA")
                        .font(.caption2.weight(.heavy))
                        .tracking(1.7)
                        .foregroundStyle(Color.copper)
                        .accessibilityHidden(true)
                    Spacer(minLength: 0)
                    Button {
                        game.cue(.tap)
                        game.dismissMira()
                    } label: {
                        Text("Got it")
                            .font(.callout.weight(.bold))
                            .foregroundStyle(Color.aurora)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(LakePressStyle())
                }
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
        }
        .padding(.leading, portrait == 0 ? 16 : 8)
        .padding(.top, 10)
        .padding(.trailing, 12)
        .padding(.bottom, 4)
        .frame(width: panel.width, height: panel.height)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x214656), Color.deepIce],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
                .opacity(opaque ? 1 : 0.98)
                .shadow(color: .black.opacity(0.42), radius: 12, y: 8)
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Color.frost.opacity(0.42))
                }
                .allowsHitTesting(false)
        }
        .position(x: panel.midX, y: panel.midY)
        .opacity(entered ? 1 : 0)
    }

    private var speech: some View {
        Text(tip.text)
            .font(.callout.weight(.medium))
            .foregroundStyle(Color.snow)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel("Mira. " + tip.text)
            .accessibilityFocused($reading)
    }
}
