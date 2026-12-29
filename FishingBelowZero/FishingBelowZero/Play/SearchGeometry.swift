import SwiftUI

struct SceneObject: Identifiable {
    let id: String
    let item: String
    let target: LakeDifference?
    let box: CGRect
    let detail: CGRect
    let regions: [CGRect]

    init(id: String, item: String, coordinates: [CGFloat], target: LakeDifference?) {
        self.id = id
        self.item = item
        self.target = target
        let box = CGRect(
            x: coordinates[0],
            y: coordinates[1],
            width: coordinates[2],
            height: coordinates[3]
        )
        self.box = box
        if let target {
            let artboard = CGAffineTransform(scaleX: 1600, y: 1200)
            let frame = box.applying(artboard)
            let bounds = ItemGeometry.detail(for: target.id, in: frame)
            let changes = ItemGeometry.regions(for: target.id, in: frame)
            self.detail = bounds.applying(artboard.inverted())
            self.regions = changes.map { $0.applying(artboard.inverted()) }
        } else {
            self.detail = box
            self.regions = [box]
        }
    }

    var focalPoint: CGPoint {
        let area = regions.first ?? detail
        return CGPoint(x: area.midX, y: area.midY)
    }

    func visible(inB: Bool) -> Bool {
        guard let target else { return true }
        return inB ? target.b != nil : target.a != nil
    }

    func description(inB: Bool) -> String {
        guard let target else { return itemDescription }
        guard let phrase = inB ? target.b : target.a else { return "Smooth snow" }
        let description = phrase.replacingOccurrences(of: "the same ", with: "the ")
        return "\(itemDescription). \(description)"
    }

    private var itemDescription: String {
        switch item {
        case "mitten": "Red char"
        case "glove": "Scarlet perch"
        case "icehole": "Fishing hole"
        case "iceblock": "Block of ice"
        case "tackle": "Tackle box"
        case "lunchbox": "Lunch box"
        case "rod": "Fishing rod"
        case "reel": "Fishing reel"
        case "float": "Fishing float"
        case "track": "Animal track"
        case "cone": "Pine cone"
        case "sprig": "Spruce sprig"
        default: item.capitalized
        }
    }
}

struct SearchScene {
    let objects: [SceneObject]
    let readingOrder: [SceneObject]
    let targets: [SceneObject]

    init(task: LakeTask) {
        let shared = task.common.enumerated().map { index, prop in
            SceneObject(
                id: "\(task.id).prop.\(index)",
                item: prop.item,
                coordinates: prop.box,
                target: nil
            )
        }
        let targets = task.differences.map {
            SceneObject(id: $0.id, item: $0.item, coordinates: $0.box, target: $0)
        }
        let all = shared + targets
        self.targets = targets
        self.objects = all.sorted { $0.box.maxY < $1.box.maxY }
        self.readingOrder = all.sorted { lhs, rhs in
            let row = Int(lhs.box.midY * 5)
            let other = Int(rhs.box.midY * 5)
            return row == other ? lhs.box.midX < rhs.box.midX : row < other
        }
    }

    func hit(at point: CGPoint, in view: SearchViewport) -> String? {
        let normalized = view.unproject(point)
        var closestID: String?
        var closest: CGFloat = .infinity
        var tied = false
        for object in targets {
            for region in object.regions {
                let frame = view.project(region)
                guard frame.intersects(CGRect(origin: .zero, size: view.size)) else { continue }
                let dx = max(region.minX - normalized.x, normalized.x - region.maxX, 0)
                let dy = max(region.minY - normalized.y, normalized.y - region.maxY, 0)
                let distance = hypot(dx * view.extent.width, dy * view.extent.height)
                let shortSide = min(frame.width, frame.height)
                let tolerance = min(12, max(4, (40 - shortSide) / 2))
                guard distance <= tolerance else { continue }
                if distance < closest - 0.001 {
                    closestID = object.id
                    closest = distance
                    tied = false
                } else if abs(distance - closest) <= 0.001 && closestID != object.id {
                    tied = true
                }
            }
        }
        return tied ? nil : closestID
    }

    func nextHint(for attempt: LakeAttempt) -> SceneObject? {
        if let id = attempt.activeHint,
           let current = targets.first(where: { $0.id == id && !attempt.found.contains(id) }) {
            return current
        }
        return targets.first { !attempt.found.contains($0.id) }
    }
}

struct SearchViewport: Equatable {
    let size: CGSize
    private(set) var zoom: CGFloat
    private(set) var center: CGPoint
    private(set) var beam: CGPoint

    init(size: CGSize, attempt: LakeAttempt) {
        self.size = size
        self.zoom = min(3, max(1, attempt.zoom))
        self.center = Self.bounded(attempt.center, zoom: zoom)
        self.beam = attempt.beam
    }

    var midpoint: CGPoint {
        CGPoint(x: size.width / 2, y: size.height / 2)
    }

    var extent: CGSize {
        CGSize(width: size.width * zoom, height: size.height * zoom)
    }

    var offset: CGSize {
        CGSize(width: (0.5 - center.x) * extent.width, height: (0.5 - center.y) * extent.height)
    }

    var beamCenter: CGPoint {
        clampedToImage(project(beam))
    }

    var radius: CGFloat {
        min(size.width, size.height) * 0.24
    }

    var penumbra: CGFloat {
        min(size.width, size.height) * 0.08
    }

    func isLit(_ point: CGPoint) -> Bool {
        let light = beamCenter
        return hypot(point.x - light.x, point.y - light.y) <= radius
    }

    func project(_ point: CGPoint) -> CGPoint {
        CGPoint(
            x: midpoint.x + (point.x - center.x) * extent.width,
            y: midpoint.y + (point.y - center.y) * extent.height
        )
    }

    func project(_ region: CGRect) -> CGRect {
        CGRect(
            origin: project(region.origin),
            size: CGSize(width: region.width * extent.width, height: region.height * extent.height)
        )
    }

    func unproject(_ point: CGPoint) -> CGPoint {
        guard extent.width > 0, extent.height > 0 else { return center }
        return CGPoint(
            x: center.x + (point.x - midpoint.x) / extent.width,
            y: center.y + (point.y - midpoint.y) / extent.height
        )
    }

    func scaling(to scale: CGFloat, anchor: CGPoint, movingTo current: CGPoint) -> Self {
        let source = unproject(anchor)
        var next = self
        next.zoom = min(max(1, scale), 3)
        let updated = next.unproject(current)
        let proposed = CGPoint(
            x: center.x + source.x - updated.x,
            y: center.y + source.y - updated.y
        )
        next.center = Self.bounded(proposed, zoom: next.zoom)
        next.beam = next.beamPoint(beamCenter)
        return next
    }

    func panning(from origin: CGPoint, to current: CGPoint) -> Self {
        scaling(to: zoom, anchor: origin, movingTo: current)
    }

    func illuminating(_ point: CGPoint) -> Self {
        var next = self
        next.beam = beamPoint(point)
        return next
    }

    func focusing(on object: SceneObject, light: Bool) -> Self {
        var next = self
        let frame = project(object.detail).insetBy(dx: -6, dy: -6)
        let visible = CGRect(origin: .zero, size: size)
        if !visible.contains(frame) {
            let fitWidth = (size.width - 12) / max(0.001, object.detail.width * size.width)
            let fitHeight = (size.height - 12) / max(0.001, object.detail.height * size.height)
            next.zoom = max(1, min(zoom, fitWidth, fitHeight))
            let point = CGPoint(x: object.detail.midX, y: object.detail.midY)
            next.center = Self.bounded(point, zoom: next.zoom)
        }
        if light {
            next.beam = object.focalPoint
        }
        return next
    }

    private func clampedToImage(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(size.width, max(0, point.x)), y: min(size.height, max(0, point.y)))
    }

    private func beamPoint(_ point: CGPoint) -> CGPoint {
        let p = unproject(clampedToImage(point))
        return CGPoint(x: min(1, max(0, p.x)), y: min(1, max(0, p.y)))
    }

    private static func bounded(_ position: CGPoint, zoom: CGFloat) -> CGPoint {
        let inset = 0.5 / zoom
        return CGPoint(
            x: min(1 - inset, max(inset, position.x)),
            y: min(1 - inset, max(inset, position.y))
        )
    }
}

extension LakeAttempt {
    @MainActor
    mutating func updateViewport(_ viewport: SearchViewport, lantern: Bool) {
        center = viewport.center
        zoom = viewport.zoom
        if lantern {
            beam = viewport.beam
            if zoom == 1 {
                panMode = false
            }
        }
    }
}
