import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 255) / 255,
            green: Double((hex >> 8) & 255) / 255,
            blue: Double(hex & 255) / 255,
            opacity: 1
        )
    }

    static let deepIce = Color(hex: 0x05143A)
    static let lakePanel = Color(hex: 0x0B285E)
    static let lakeBlue = Color(hex: 0x144595)
    static let iceBlue = Color(hex: 0x73DBFF)
    static let snow = Color(hex: 0xF7FCFF)
    static let frost = Color(hex: 0xC5E2FF)
    static let catchGold = Color(hex: 0xFFD452)
    static let aurora = Color(hex: 0x56F5D0)
    static let salmon = Color(hex: 0xFFA69E)
    static let switchOn = Color(hex: 0x008D97)
    static let snowFlash = Color(hex: 0xDCEFFF)
    static let lampGlow = Color(hex: 0xFFE7AF)
}

extension Font {
    static func lake(_ style: Font.TextStyle, weight: Font.Weight = .bold) -> Font {
        .system(style, design: .rounded, weight: weight)
    }
}

extension LinearGradient {
    static let lakeGlass = LinearGradient(
        colors: [.lakeBlue, .lakePanel],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    static let catchGold = LinearGradient(
        stops: [
            .init(color: Color(hex: 0xFFF9B0), location: 0),
            .init(color: Color(hex: 0xFFDB57), location: 0.42),
            .init(color: Color(hex: 0xFFBE32), location: 0.56),
            .init(color: Color(hex: 0xFFAA22), location: 0.92),
            .init(color: Color(hex: 0xD97714), location: 1)
        ],
        startPoint: .top, endPoint: .bottom
    )

    static let iceType = LinearGradient(
        colors: [.white, .snow, .iceBlue],
        startPoint: .top, endPoint: .bottom
    )

    static let goldType = LinearGradient(
        colors: [.white, Color(hex: 0xFFF49F), .catchGold],
        startPoint: .top, endPoint: .bottom
    )
}

extension View {
    func lakeHeading(_ style: Font.TextStyle, gold: Bool = false) -> some View {
        font(.lake(style, weight: .heavy))
            .foregroundStyle(gold ? LinearGradient.goldType : LinearGradient.iceType)
            .shadow(color: Color.deepIce.opacity(0.9), radius: 1.5, y: 2)
    }

    func lakeTool(active: Bool = false) -> some View {
        background(LinearGradient.lakeGlass, in: Circle())
            .overlay {
                Circle().strokeBorder(active ? Color.aurora : Color.iceBlue.opacity(0.54), lineWidth: active ? 2 : 1)
            }
            .shadow(color: Color.deepIce.opacity(0.5), radius: 3, y: 2)
            .contentShape(Rectangle())
    }
}

struct LakeSymbol: View {
    private let key: String
    private let size: CGFloat
    private let onGold: Bool

    init(_ key: String, size: CGFloat = 26, onGold: Bool = false) {
        self.key = key
        self.size = size
        self.onGold = onGold
    }

    var body: some View {
        Image(key)
            .renderingMode(onGold ? .template : .original)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(Color.deepIce)
            .accessibilityHidden(true)
    }
}

struct LakePressStyle: ButtonStyle {
    @Environment(LakeGame.self) private var game
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !game.gentle ? 0.972 : 1)
            .brightness(configuration.isPressed ? 0.1 : 0)
            .opacity(enabled ? (configuration.isPressed ? 0.84 : 1) : 0.45)
            .animation(
                configuration.isPressed || game.gentle
                    ? .easeOut(duration: 0.08)
                    : .spring(duration: 0.18, bounce: 0.12),
                value: configuration.isPressed
            )
            .animation(.easeOut(duration: 0.15), value: enabled)
    }
}

struct LakeAction: View {
    @Environment(LakeGame.self) private var game
    private let title: String
    private let icon: String?
    private let primary: Bool
    private let cue: LakeCue
    private let action: () -> Void

    init(
        _ title: String,
        icon: String? = nil,
        primary: Bool = true,
        cue: LakeCue = .tap,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.primary = primary
        self.cue = cue
        self.action = action
    }

    var body: some View {
        Button {
            game.dismissMira()
            game.cue(cue)
            action()
        } label: {
            HStack(spacing: 12) {
                if let icon {
                    LakeSymbol(icon, onGold: primary)
                }
                Text(title)
                    .font(.lake(.headline, weight: primary ? .heavy : .bold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: primary ? "arrow.right" : "chevron.right")
                    .font(.system(size: primary ? 18 : 13, weight: .bold, design: .rounded))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(primary ? Color.deepIce : .snow)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(primary ? LinearGradient.catchGold : LinearGradient.lakeGlass, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.snow.opacity(primary ? 0.85 : 0.6), primary ? .catchGold : .iceBlue.opacity(0.32)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: .black.opacity(0.2), radius: 5, y: 4)
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(LakePressStyle())
        .accessibilityLabel(title)
    }
}

struct LakeHeader: View {
    @Environment(LakeGame.self) private var game
    private let title: String
    private let route: LakeRoute

    init(_ title: String, route: LakeRoute) {
        self.title = title
        self.route = route
    }

    var body: some View {
        HStack(spacing: 10) {
            Button {
                game.cue(.tap)
                game.back(from: route)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.lake(.headline))
                    .foregroundStyle(Color.snow)
                    .frame(width: 44, height: 44)
                    .lakeTool()
            }
            .accessibilityLabel("Back")
            .buttonStyle(LakePressStyle())
            Text(title)
                .lakeHeading(.title2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            GuideButton()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }
}

struct GuideButton: View {
    @Environment(LakeGame.self) private var game

    var body: some View {
        Button {
            game.askMira()
        } label: {
            LakeSymbol("btnGuide", size: 25)
                .frame(width: 44, height: 44)
                .lakeTool(active: game.tip != nil)
        }
        .buttonStyle(LakePressStyle())
        .accessibilityLabel(game.tip == nil ? "Ask Mira" : "Close tip")
        .miraTarget("radio")
    }
}

struct PolarBackdrop: View {
    var body: some View {
        GeometryReader { area in
            ZStack {
                LinearGradient(
                    colors: [.lakePanel, .deepIce, Color(hex: 0x071F54)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                RadialGradient(
                    colors: [Color.iceBlue.opacity(0.21), .clear],
                    center: UnitPoint(x: 0.94, y: 0.01),
                    startRadius: 3,
                    endRadius: area.size.width * 0.92
                )
                PolarTraces()
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct PolarTraces: View {
    var body: some View {
        Canvas { context, size in
            let step = max(6, size.width / 60)
            for index in 0..<18 {
                let t = CGFloat(index) / 18
                let base = size.height * (0.32 - 0.22 * t)
                var path = Path()
                path.move(to: CGPoint(x: -1, y: base))
                path.addCurve(
                    to: CGPoint(x: size.width + 2, y: size.height * 0.44 - step * CGFloat(index)),
                    control1: CGPoint(x: size.width * 0.48, y: base - 34 + 70 * t),
                    control2: CGPoint(x: size.width * 0.53, y: base + 70 + 42 * t)
                )
                context.stroke(path, with: .color(Color.iceBlue.opacity(0.09)), lineWidth: 0.7)
            }
            for index in 1...58 {
                let x = size.width * CGFloat((index * 79) % 103) / 103
                let y = size.height * CGFloat((index * index + 47) % 191) / 382
                let d: CGFloat = index.isMultiple(of: 7) ? 1.7 : 0.8
                let dot = Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d))
                context.fill(dot, with: .color(Color.snow.opacity(0.27)))
            }
        }
    }
}
