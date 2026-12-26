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

    static let deepIce = Color(hex: 0x081B2C)
    static let snow = Color(hex: 0xF3F8FC)
    static let copper = Color(hex: 0xFFAE59)
    static let aurora = Color(hex: 0x57E5C5)
    static let frost = Color(hex: 0xAAC5D6)
}

struct LakeSymbol: View {
    private let key: String
    private let size: CGFloat

    init(_ key: String, size: CGFloat = 26) {
        self.key = key
        self.size = size
    }

    var body: some View {
        Image(key)
            .renderingMode(.original)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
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
    @Environment(\.accessibilityReduceTransparency) private var solid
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

    private var finish: LinearGradient {
        let warm = [Color(hex: 0xFFCE8D), .copper, Color(hex: 0xF59D4F)]
        let petrol = [
            Color(hex: 0x23445A).opacity(solid ? 1 : 0.92),
            Color(hex: 0x112C40)
        ]
        return LinearGradient(
            colors: primary ? warm : petrol,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var body: some View {
        Button {
            game.dismissMira()
            game.cue(cue)
            action()
        } label: {
            HStack(spacing: 12) {
                if let icon {
                    if primary {
                        Image(icon)
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 26, height: 26)
                            .accessibilityHidden(true)
                    } else {
                        LakeSymbol(icon)
                    }
                }
                Text(title)
                    .font(.headline.weight(.bold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: primary ? "arrow.right" : "chevron.right")
                    .font(.system(size: primary ? 18 : 13, weight: .semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(primary ? Color.deepIce : .snow)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(finish, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(primary ? 0.65 : 0.26), .white.opacity(0.06)],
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

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        HStack(spacing: 10) {
            Button {
                game.cue(.tap)
                game.back()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .foregroundStyle(Color.snow)
                    .frame(width: 44, height: 44)
                    .background(Color.deepIce.opacity(0.5), in: Circle())
                    .overlay { Circle().strokeBorder(.white.opacity(0.17)) }
            }
            .accessibilityLabel("Back")
            .buttonStyle(LakePressStyle())
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.snow)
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
                .background(Color.deepIce.opacity(0.75), in: Circle())
                .overlay {
                    Circle().strokeBorder(game.tip == nil ? .white.opacity(0.22) : Color.aurora)
                }
                .contentShape(Circle())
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
                    colors: [Color(hex: 0x133951), Color.deepIce, Color(hex: 0x04121F)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [Color.aurora.opacity(0.14), .clear],
                    center: UnitPoint(x: 0.9, y: 0.03),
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
                context.stroke(path, with: .color(Color.frost.opacity(0.045)), lineWidth: 0.6)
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
