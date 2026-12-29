import SwiftUI

enum SearchAction {
    case back
    case zoomBy(CGFloat)
    case resetView
    case hint
    case restart
    case selectSegment(Bool)
    case adjustView(CGSize)
}

struct SearchHeader: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.dynamicTypeSize) private var textSize
    let location: LakeLocation
    let task: LakeTask
    let count: Int
    let compact: Bool
    let perform: (SearchAction) -> Void

    private var canShowTitle: Bool {
        !compact && !textSize.isAccessibilitySize && location.name != task.title
    }

    var body: some View {
        HStack(spacing: 4) {
            Button {
                perform(.back)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.snow)
                    .frame(width: 44, height: 44)
                    .lakeTool()
            }
            .accessibilityLabel("Back")
            .buttonStyle(LakePressStyle())

            VStack(alignment: .leading, spacing: 1) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 5) {
                        place
                        Text("·")
                            .foregroundStyle(Color.frost)
                        Text(task.modeName)
                            .foregroundStyle(Color.catchGold)
                    }
                    .font(.lake(.headline))
                    .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 0) {
                        place
                        Text(task.modeName)
                            .font(.lake(.caption))
                            .foregroundStyle(Color.catchGold)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                }
                if canShowTitle {
                    Text(task.title)
                        .font(.lake(.caption, weight: .semibold))
                        .foregroundStyle(Color.frost)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(location.name == task.title
                                ? "\(location.name), \(task.modeName)"
                                : "\(location.name), \(task.modeName), \(task.title)")
            .accessibilityAddTraits(.isHeader)

            FindCounter(count: count, total: task.total, gentle: game.gentle)
                .layoutPriority(1)
                .miraTarget("score")
                .anchorPreference(key: FindAnchorKey.self, value: .bounds) { [.counter: $0] }
            GuideButton()
        }
        .frame(minHeight: 44)
    }

    private var place: some View {
        Text(location.name)
            .lakeHeading(.headline)
    }
}

private struct FindCounter: View {
    let count: Int
    let total: Int
    let gentle: Bool

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 2) {
                Text("\(count)")
                    .foregroundStyle(count > 0 ? Color.aurora : Color.snow)
                    .contentTransition(gentle ? .opacity : .numericText())
                    .phaseAnimator([false, true], trigger: count) { content, raised in
                        content
                            .scaleEffect(raised && !gentle ? 1.14 : 1)
                            .brightness(raised ? 0.16 : 0)
                    } animation: { raised in
                        raised ? .easeOut(duration: 0.09) : .easeIn(duration: 0.13)
                    }
                Text("/")
                    .foregroundStyle(Color.iceBlue)
                Text("\(total)")
                    .foregroundStyle(count == total ? Color.aurora : Color.snow)
            }
            .font(.lake(.headline, weight: .heavy).monospacedDigit())
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .animation(.easeOut(duration: 0.18), value: count)
            HStack(spacing: 3) {
                ForEach(0..<total, id: \.self) { index in
                    Capsule()
                        .fill(index < count ? Color.aurora : Color.iceBlue.opacity(0.38))
                        .frame(width: total < 6 ? 10 : 5, height: 3)
                }
            }
            .animation(.easeInOut(duration: 0.17), value: count)
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 44)
        .fixedSize(horizontal: true, vertical: false)
        .background { SearchRailPlate() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Differences found")
        .accessibilityValue("\(count) of \(total)")
    }
}

struct SearchRailPlate: View {
    @Environment(\.colorSchemeContrast) private var contrast
    var hint = false
    var active = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let edge = hint ? Color.catchGold : Color.iceBlue
        let outline = contrast == .increased ? edge : edge.opacity(hint ? 0.8 : 0.58)
        ZStack {
            shape.fill(active ? LinearGradient.catchGold : LinearGradient.lakeGlass)
            shape.strokeBorder(
                active ? Color.deepIce : outline,
                style: StrokeStyle(lineWidth: active ? 1.5 : 1, dash: active ? [6, 3] : [])
            )
        }
    }
}

struct SearchToolRail: View {
    @Environment(LakeGame.self) private var game
    let zoom: CGFloat
    let hints: Int
    let activeHint: Bool
    let perform: (SearchAction) -> Void

    private var amount: String {
        let rounded = (zoom * 100).rounded() / 100
        return Double(rounded).formatted(
            .number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US"))
        )
    }

    var body: some View {
        HStack(spacing: 6) {
            zoomRail
            hintButton
            Button {
                perform(.restart)
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.snow)
                    .frame(width: 44, height: 44)
                    .lakeTool()
            }
            .accessibilityLabel("Restart")
            .accessibilityHint("Opens a confirmation before clearing this attempt.")
            .buttonStyle(LakePressStyle())
        }
        .frame(minHeight: 44)
    }

    private var zoomRail: some View {
        HStack(spacing: 0) {
            zoomStep(plus: false)
            Button {
                perform(.resetView)
            } label: {
                Text("\(amount)×")
                    .font(.lake(.body).monospacedDigit())
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .foregroundStyle(Color.snow)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(width: 58, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Reset View")
            .accessibilityValue("\(amount) times")
            .accessibilityHint("Show the whole picture.")
            .picturePanActions(zoom: zoom) { perform(.adjustView($0)) }
            zoomStep(plus: true)
        }
        .buttonStyle(LakePressStyle())
        .background { SearchRailPlate() }
        .miraTarget("zoom")
    }

    private func zoomStep(plus: Bool) -> some View {
        let enabled = plus ? zoom < 3 : zoom > 1
        return Button {
            perform(.zoomBy(plus ? 0.5 : -0.5))
        } label: {
            Image(systemName: plus ? "plus" : "minus")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.iceBlue)
                .frame(width: 44, height: 44)
                .opacity(enabled ? 1 : 0.33)
                .contentShape(Rectangle())
        }
        .animation(.easeOut(duration: 0.12), value: enabled)
        .disabled(!enabled)
        .accessibilityLabel(plus ? "Zoom in" : "Zoom out")
    }

    private var hintButton: some View {
        Button {
            perform(.hint)
        } label: {
            HStack(spacing: 5) {
                LakeSymbol("btnHint", size: 23, onGold: activeHint)
                ViewThatFits(in: .horizontal) {
                    Text("Hint \(hints)")
                        .fixedSize()
                    Text("\(hints)")
                        .fixedSize()
                }
                .font(.lake(.body, weight: .heavy).monospacedDigit())
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .foregroundStyle(activeHint ? Color.deepIce : Color.catchGold)
                .contentTransition(game.gentle ? .opacity : .numericText())
            }
            .padding(.horizontal, 5)
            .frame(minWidth: 54, maxWidth: .infinity, minHeight: 44)
            .background { SearchRailPlate(hint: true, active: activeHint) }
            .animation(.easeInOut(duration: 0.18), value: activeHint)
            .animation(.easeInOut(duration: 0.18), value: hints)
            .contentShape(Rectangle())
        }
        .buttonStyle(LakePressStyle())
        .accessibilityLabel("Hint")
        .accessibilityValue("\(hints) used. \(activeHint ? "One active." : "None active.")")
        .accessibilityHint(activeHint ? "Return to the highlighted area." : "Highlight one difference.")
        .miraTarget("hint")
    }
}

extension View {
    func picturePanActions(zoom: CGFloat, move: @escaping (CGSize) -> Void) -> some View {
        accessibilityActions {
            if zoom > 1 {
                Button("Pan up") { move(CGSize(width: 0, height: 0.3)) }
                Button("Pan down") { move(CGSize(width: 0, height: -0.3)) }
                Button("Pan left") { move(CGSize(width: 0.3, height: 0)) }
                Button("Pan right") { move(CGSize(width: -0.3, height: 0)) }
            }
        }
    }
}

struct SearchModeSwitch: View {
    @Environment(LakeGame.self) private var game
    @Namespace private var line
    let memory: Bool
    let second: Bool
    let secondAvailable: Bool
    let perform: (SearchAction) -> Void

    var body: some View {
        HStack(spacing: 4) {
            segment(second: false)
            segment(second: true)
        }
        .frame(maxWidth: 340)
        .miraTarget(memory ? "memory" : "light")
        .animation(game.gentle ? .easeInOut(duration: 0.12) : .smooth(duration: 0.16), value: second)
    }

    private func segment(second isSecond: Bool) -> some View {
        let selected = second == isSecond
        let available = !isSecond || secondAvailable
        let label = memory ? (isSecond ? "Search" : "Study") : (isSecond ? "Pan" : "Light")
        let icon = memory ? (isSecond ? "magnifyingglass" : "eye") : (isSecond ? "hand.draw" : "flashlight.on.fill")
        return Button {
            perform(.selectSegment(isSecond))
        } label: {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Text(label)
                    .font(.lake(.subheadline, weight: .heavy))
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(selected ? Color.deepIce : Color.snow)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background {
                let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                shape.fill(selected ? LinearGradient.catchGold : LinearGradient.lakeGlass)
                shape.strokeBorder(selected ? Color.snow.opacity(0.8) : Color.iceBlue.opacity(0.58), lineWidth: 1)
            }
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if selected {
                    if game.gentle {
                        indicator
                    } else {
                        indicator.matchedGeometryEffect(id: "selection", in: line)
                    }
                }
            }
            .opacity(available ? 1 : 0.46)
        }
        .buttonStyle(LakePressStyle())
        .disabled(!available)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(available ? "" : "Zoom in to pan.")
    }

    private var indicator: some View {
        Capsule()
            .fill(Color.deepIce.opacity(0.68))
            .frame(height: 2)
            .padding(.horizontal, 14)
    }
}
