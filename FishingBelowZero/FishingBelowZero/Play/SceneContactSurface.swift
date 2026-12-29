import SwiftUI
import UIKit

struct SearchFieldLayout: Equatable {
    let size: CGSize
    let paired: Bool

    static let spacing: CGFloat = 8

    init(space: CGSize, paired: Bool) {
        let availableHeight = paired ? (space.height - Self.spacing) / 2 : space.height
        let width = max(0, min(space.width, availableHeight * 4 / 3))
        self.size = CGSize(width: width, height: width * 0.75)
        self.paired = paired
    }

    var height: CGFloat {
        paired ? size.height * 2 + Self.spacing : size.height
    }

    var bounds: CGRect {
        CGRect(origin: .zero, size: size)
    }

    var lowerOrigin: CGFloat {
        paired ? size.height + Self.spacing : 0
    }

    func panel(at point: CGPoint) -> CGRect? {
        guard size.width > 0 else { return nil }
        if bounds.contains(point) {
            return bounds
        }
        let lower = bounds.offsetBy(dx: 0, dy: lowerOrigin)
        return paired && lower.contains(point) ? lower : nil
    }
}

enum SceneContact {
    case start
    case beginPinch
    case pinch(anchor: CGPoint, midpoint: CGPoint, factor: CGFloat)
    case drag(origin: CGPoint, current: CGPoint)
    case tap(point: CGPoint, lower: Bool)
    case finish
}

struct SceneContactSurface: UIViewRepresentable {
    let layout: SearchFieldLayout
    let enabled: Bool
    let action: (SceneContact) -> Void

    func makeUIView(context: Context) -> PictureTouchView {
        let view = PictureTouchView()
        view.isMultipleTouchEnabled = true
        view.isExclusiveTouch = true
        view.isOpaque = false
        view.backgroundColor = .clear
        view.accessibilityElementsHidden = true
        return view
    }

    func updateUIView(_ uiView: PictureTouchView, context: Context) {
        uiView.configure(layout: layout, enabled: enabled, receive: action)
    }
}

final class PictureTouchView: UIView {
    private struct Pinch {
        let first: UITouch
        let second: UITouch
        let midpoint: CGPoint
        let distance: CGFloat
    }

    private var layout = SearchFieldLayout(space: .zero, paired: false)
    private var receive: ((SceneContact) -> Void)?
    private var panel: CGRect?
    private var firstTouch: UITouch?
    private var origin = CGPoint.zero
    private var pinch: Pinch?
    private var contacts = Set<UITouch>()
    private var dragging = false
    private var suppressUntilLift = false
    private var trackingEnabled = false

    func configure(layout: SearchFieldLayout, enabled: Bool, receive: @escaping (SceneContact) -> Void) {
        if (!enabled || self.layout != layout) && !contacts.isEmpty {
            suppressUntilLift = true
            panel = nil
        }
        self.layout = layout
        self.trackingEnabled = enabled
        self.receive = receive
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        trackingEnabled && super.point(inside: point, with: event)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let starting = contacts.isEmpty
        contacts.formUnion(touches)
        if starting {
            guard trackingEnabled, let frame = layout.panel(at: touch.location(in: self)) else {
                suppressUntilLift = true
                return
            }
            firstTouch = touch
            panel = frame
            origin = localPosition(of: touch, in: frame)
            receive?(.start)
        }
        guard !suppressUntilLift, contacts.count > 1, let panel else { return }
        guard contacts.count == 2, let firstTouch,
              let second = contacts.first(where: { $0 !== firstTouch }),
              panel.contains(second.location(in: self)),
              panel.contains(firstTouch.location(in: self)) else {
            suppressUntilLift = true
            return
        }
        let a = localPosition(of: firstTouch, in: panel)
        let b = localPosition(of: second, in: panel)
        pinch = Pinch(
            first: firstTouch,
            second: second,
            midpoint: midpoint(a, b),
            distance: max(1, distance(a, b))
        )
        receive?(.beginPinch)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        updateContact(touches, event: event)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        updateContact(touches, event: event)
        if trackingEnabled, !suppressUntilLift, pinch == nil, !dragging,
           let panel, let firstTouch, touches.contains(firstTouch),
           panel.contains(firstTouch.location(in: self)) {
            let final = localPosition(of: firstTouch, in: panel)
            receive?(.tap(point: final, lower: panel.minY > 0))
        }
        lift(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        lift(touches)
    }

    private func lift(_ touches: Set<UITouch>) {
        contacts.subtract(touches)
        guard contacts.isEmpty else {
            suppressUntilLift = true
            return
        }
        let hadContact = panel != nil
        panel = nil
        firstTouch = nil
        pinch = nil
        dragging = false
        suppressUntilLift = false
        if hadContact {
            receive?(.finish)
        }
    }

    private func updateContact(_ touches: Set<UITouch>, event: UIEvent?) {
        guard trackingEnabled, !suppressUntilLift, let panel else { return }
        if let pinch {
            let a = localPosition(of: pinch.first, in: panel)
            let b = localPosition(of: pinch.second, in: panel)
            receive?(.pinch(
                anchor: pinch.midpoint,
                midpoint: midpoint(a, b),
                factor: distance(a, b) / pinch.distance
            ))
            return
        }
        guard let firstTouch, touches.contains(firstTouch) else { return }
        let current = localPosition(of: firstTouch, in: panel)
        if !dragging {
            let samples = event?.coalescedTouches(for: firstTouch) ?? []
            dragging = distance(origin, current) > 8 || samples.contains { sample in
                distance(origin, localPosition(of: sample, in: panel)) > 8
            }
        }
        if dragging {
            receive?(.drag(origin: origin, current: current))
        }
    }

    private func localPosition(of touch: UITouch, in panel: CGRect) -> CGPoint {
        let point = touch.location(in: self)
        return CGPoint(x: point.x - panel.minX, y: point.y - panel.minY)
    }

    private func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
        CGPoint(x: (a.x + b.x) * 0.5, y: (a.y + b.y) * 0.5)
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}
