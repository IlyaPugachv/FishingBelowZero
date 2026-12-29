import SwiftUI

enum PracticeObject: Int, CaseIterable {
    case crate
    case leftFish
    case rightFish

    static let fishKey = "mitten"

    var center: CGPoint {
        switch self {
        case .crate: CGPoint(x: 0.5, y: 0.24)
        case .leftFish: CGPoint(x: 0.31, y: 0.72)
        case .rightFish: CGPoint(x: 0.69, y: 0.72)
        }
    }

    var frame: CGRect {
        let size = self == .crate ? CGSize(width: 0.76, height: 0.44) : CGSize(width: 0.30, height: 0.24)
        return CGRect(
            x: center.x - size.width / 2,
            y: center.y - size.height / 2,
            width: size.width,
            height: size.height
        )
    }

    func label(variantB: Bool) -> String {
        switch self {
        case .crate: "Blue fishing crate"
        case .leftFish: "Red fish on the left"
        case .rightFish: variantB ? "Bare snow on the right" : "Red fish on the right"
        }
    }

    func contains(_ point: CGPoint, in camera: SearchViewport) -> Bool {
        let box = camera.project(frame)
        guard box.intersects(CGRect(origin: .zero, size: camera.size)) else { return false }
        let horizontal = min(9, max(2, (44 - box.width) / 2))
        let vertical = min(9, max(2, (44 - box.height) / 2))
        return box.insetBy(dx: -horizontal, dy: -vertical).contains(point)
    }
}

struct PracticePair: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.colorSchemeContrast) private var contrast
    let lesson: PracticeLesson
    let coached: Bool
    let variantB: Bool
    let camera: SearchViewport
    let found: Bool
    let highlighted: Bool
    let pulse: SearchPulse?
    let shutter: Double
    let perform: (PictureCommand) -> Void

    private var memory: Bool { lesson == .memory }
    private var lantern: Bool { lesson == .lantern }
    private var label: String {
        if memory { return variantB ? "Search picture" : "Study picture" }
        return variantB ? "Bottom picture" : "Top picture"
    }

    var body: some View {
        let border = RoundedRectangle(cornerRadius: 8, style: .continuous)
        ZStack {
            FishOnSnow(variantB: variantB)
                .equatable()
                .frame(width: camera.size.width, height: camera.size.height)
                .scaleEffect(camera.zoom)
                .offset(camera.offset)
            if lantern {
                LanternBeam(camera: camera, pulse: pulse, gentle: game.gentle)
                    .transition(.opacity)
            }
            if highlighted || found {
                marker
            }
            if let pulse, case .miss(let normalized, let lower) = pulse.event,
               lower == variantB || memory {
                FrostRing(gentle: game.gentle)
                    .position(camera.project(normalized))
                    .id(pulse.id)
            }
            if coached && !variantB {
                practiceGuideAnchor
            }
            if voiceOver {
                accessibleItems
            }
            if memory {
                Color.snowFlash
                    .opacity(shutter)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: camera.size.width, height: camera.size.height)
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
        .accessibilityLabel(label)
    }

    private var marker: some View {
        let area = camera.project(PracticeObject.rightFish.frame)
            .insetBy(dx: -3, dy: -3)
        let drawing = pulse?.drawsLine(for: PracticeObject.fishKey) == true
        return ZStack {
            DifferenceOutline(
                found: found,
                drawing: drawing,
                gentle: game.gentle,
                flash: pulse?.flashes(PracticeObject.fishKey) == true ? pulse?.id : nil
            )
            .frame(width: area.width, height: area.height)
            .position(x: area.midX, y: area.midY)
            .id(found)
            if found {
                FindCheck(draw: drawing, gentle: game.gentle, isFish: true)
                    .position(x: area.maxX, y: area.minY)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    @ViewBuilder private var practiceGuideAnchor: some View {
        if lesson == .compare || lantern {
            let frame = camera.project(PracticeObject.rightFish.frame)
            let point = lantern ? camera.beamCenter : camera.project(PracticeObject.rightFish.center)
            Color.clear
                .frame(
                    width: lantern ? camera.radius * 2 : max(44, frame.width),
                    height: lantern ? camera.radius * 2 : max(44, frame.height)
                )
                .miraAnchor("practice")
                .position(point)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
        }
    }

    private var accessibleItems: some View {
        ForEach(PracticeObject.allCases, id: \.rawValue) { item in
            let region = camera.project(item.frame)
                .intersection(CGRect(origin: .zero, size: camera.size))
            if !region.isNull && !region.isEmpty {
                let center = CGPoint(x: region.midX, y: region.midY)
                let illuminated = !lantern || camera.isLit(center)
                let name = illuminated ? item.label(variantB: variantB) : "Outside the light"
                let button = Button {
                    perform(.inspect(center))
                } label: {
                    Color.clear
                        .frame(width: region.width, height: region.height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(label). \(name)")
                .accessibilityValue(item == .rightFish && found ? "Marked" : "")
                .accessibilitySortPriority(Double(3 - item.rawValue))
                .miraFocus(coached && !variantB && (lesson == .compare || lantern) && item == .rightFish ? "practice" : nil)
                .position(center)
                if lantern {
                    button.accessibilityAction(named: Text("Move light here")) {
                        perform(.illuminate(center))
                    }
                } else {
                    button
                }
            }
        }
    }
}

private struct FishOnSnow: View, Equatable {
    let variantB: Bool

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Image("practiceCrate")
                    .renderingMode(.original)
                    .resizable()
                    .scaledToFill()
                fish(.leftFish, in: proxy.size)
                if !variantB {
                    fish(.rightFish, in: proxy.size)
                        .transition(.identity)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .accessibilityHidden(true)
    }

    private func fish(_ item: PracticeObject, in size: CGSize) -> some View {
        let area = item.frame
        let scale: CGFloat = 3
        return FieldItem(item: PracticeObject.fishKey, targetID: nil, variantB: false)
            .frame(width: size.width * area.width * scale, height: size.height * area.height * scale)
            .scaleEffect(x: item == .leftFish ? 1 / scale : -1 / scale, y: 1 / scale)
            .position(x: area.midX * size.width, y: area.midY * size.height)
    }
}
