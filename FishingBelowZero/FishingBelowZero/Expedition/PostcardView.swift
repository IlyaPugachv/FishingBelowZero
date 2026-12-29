import SwiftUI

struct PostcardView: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var type
    let location: LakeLocation
    private let dayImage: LakePicture
    private let nightImage: LakePicture
    @State private var draft: CGFloat?
    @State private var crossed = false
    @State private var horizontal: Bool?
    @GestureState private var dragging = false

    init(location: LakeLocation) {
        self.location = location
        dayImage = LakePicture(location: location, task: location.task(.day), variantB: false)
        nightImage = LakePicture(location: location, task: location.task(.night), variantB: false)
    }

    private var daylight: CGFloat {
        draft ?? game.postcardPosition(location.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            LakeHeader("Postcard", route: .postcard(location.id))
            FieldScroll {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        StopNumber(location: location)
                        Text(location.name)
                            .lakeHeading(.title)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .padding(.top, 12)
                    panorama
                    endpoints
                        .miraAnchor("tipControls")
                    Text(location.postcard.caption)
                        .font(.lake(.body, weight: .medium))
                        .lineSpacing(5)
                        .foregroundStyle(Color.snow)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 6)
                    FieldSeparator()
                    badges
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onChange(of: phase) { _, value in
            if value != .active { commit() }
        }
        .onChange(of: dragging) { _, active in
            if !active { commit() }
        }
        .onDisappear { commit() }
    }

    private var panorama: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let cut = size.width * daylight
            ZStack(alignment: .topLeading) {
                nightImage.equatable()
                    .frame(width: size.width, height: size.height)
                    .overlay(alignment: .top) {
                        NorthernGleam(light: .aurora, moving: !game.gentle)
                            .frame(height: size.height * 0.26)
                    }
                dayImage.equatable()
                    .frame(width: size.width, height: size.height)
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: cut)
                    }
                Capsule()
                    .fill(Color.catchGold)
                    .shadow(color: Color.deepIce, radius: 2)
                    .frame(width: 2, height: size.height)
                    .position(x: cut, y: size.height / 2)
                handle
                    .position(x: min(max(23, cut), size.width - 23), y: size.height / 2)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(adjustDaylight(width: size.width))
        }
        .aspectRatio(4 / 3, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(Color.iceBlue, lineWidth: 3)
                .allowsHitTesting(false)
        }
        .shadow(color: .black.opacity(0.28), radius: 8, y: 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Day and night divider")
        .miraFocus("slider")
        .accessibilityValue("\(Int((daylight * 100).rounded())) percent day")
        .accessibilityHint("Adjust to reveal the shore by day or by night.")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                choose(min(1, daylight + 0.1))
            case .decrement:
                choose(max(0, daylight - 0.1))
            @unknown default:
                break
            }
        }
    }

    private var handle: some View {
        HStack(spacing: 3) {
            Image(systemName: "chevron.left")
            Image(systemName: "chevron.right")
        }
        .font(.system(size: 12, weight: .bold, design: .rounded))
        .foregroundStyle(Color.deepIce)
        .frame(width: 35, height: 35)
        .background(LinearGradient.catchGold, in: Circle())
        .overlay { Circle().strokeBorder(Color.snow.opacity(0.68)) }
        .scaleEffect(dragging && !game.gentle ? 1.08 : 1)
        .shadow(color: .black.opacity(0.36), radius: 3)
        .frame(width: 44, height: 44)
        .miraAnchor("slider")
        .id("guide.slider")
    }

    private var endpoints: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            endpoint(.day, value: 1)
            endpoint(.night, value: 0)
        }
    }

    private func endpoint(_ mode: LakeMode, value: CGFloat) -> some View {
        let active = daylight == value
        return Button {
            choose(value)
        } label: {
            HStack(spacing: 8) {
                StopModeSymbol(mode: mode, size: 20)
                Text(mode.title)
                    .font(.lake(.body))
                    .foregroundStyle(active ? Color.catchGold : Color.snow)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background {
                RoundedRectangle(cornerRadius: 11)
                    .fill(active ? Color.lakeBlue : Color.lakePanel)
                    .overlay {
                        RoundedRectangle(cornerRadius: 11)
                            .strokeBorder(active ? Color.catchGold : Color.iceBlue.opacity(0.36))
                    }
            }
        }
        .buttonStyle(LakePressStyle())
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var badges: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            ForEach([LakeMode.lantern, .memory], id: \.self) { mode in
                let earned = game.record(location.task(mode).id).completed
                VStack(spacing: 8) {
                    BadgeSeal(mode: mode, earned: earned, size: 60)
                    Text(mode.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(earned ? Color.snow : Color.frost)
                    Text(earned ? "Earned" : "Finish this challenge")
                        .font(.caption)
                        .foregroundStyle(earned ? Color.aurora : Color.frost)
                }
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func adjustDaylight(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($dragging) { _, active, _ in active = true }
            .onChanged { gesture in
                guard width > 0 else { return }
                if horizontal == nil {
                    game.dismissMira()
                    horizontal = abs(gesture.translation.width) > abs(gesture.translation.height)
                }
                guard horizontal == true else { return }
                let next = min(1, max(0, gesture.location.x / width))
                if !crossed, (daylight < 0.5 && next >= 0.5) || (daylight > 0.5 && next <= 0.5) {
                    game.cue(.select)
                    crossed = true
                }
                draft = next
            }
            .onEnded { _ in commit() }
    }

    private func choose(_ value: CGFloat) {
        game.dismissMira()
        guard daylight != value else {
            game.cue(.soft)
            return
        }
        game.cue(.select)
        withAnimation(game.gentle ? nil : .smooth(duration: 0.3)) {
            game.savePostcard(location.id, position: value)
        }
    }

    private func commit() {
        crossed = false
        horizontal = nil
        guard let value = draft else { return }
        draft = nil
        if game.postcardPosition(location.id) != value {
            game.savePostcard(location.id, position: value)
        }
    }
}
