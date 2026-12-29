import SwiftUI
import CoreGraphics
import Foundation

struct FieldItem: View {
    let item: String
    let targetID: String?
    let variantB: Bool
    var grain: CGImage? = nil

    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let frame = ItemGeometry.artwork(item, id: targetID, in: CGRect(origin: .zero, size: size))
            context.withCGContext { surface in
                surface.saveGState()
                surface.translateBy(x: frame.minX, y: frame.minY)
                surface.scaleBy(x: frame.width / 100, y: frame.height / 100)
                surface.setLineCap(.round)
                surface.setLineJoin(.round)
                surface.setShouldAntialias(true)
                surface.beginTransparencyLayer(auxiliaryInfo: nil)
                FieldDrawing(c: surface, id: targetID ?? "", b: targetID != nil && variantB).draw(item)
                if let grain {
                    surface.saveGState()
                    surface.setBlendMode(.sourceAtop)
                    surface.setAlpha(0.135)
                    surface.translateBy(x: 0, y: 100)
                    surface.scaleBy(x: 1, y: -1)
                    surface.draw(grain, in: CGRect(x: -16, y: -16, width: 132, height: 132))
                    surface.restoreGState()
                }
                surface.endTransparencyLayer()
                surface.restoreGState()
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct FieldInk: ExpressibleByIntegerLiteral {
    let redValue: CGFloat
    let greenValue: CGFloat
    let blueValue: CGFloat
    let alpha: CGFloat

    init(integerLiteral rgb: UInt32) {
        redValue = CGFloat((rgb >> 16) & 255) / 255
        greenValue = CGFloat((rgb >> 8) & 255) / 255
        blueValue = CGFloat(rgb & 255) / 255
        alpha = 1
    }

    private init(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat) {
        redValue = r
        greenValue = g
        blueValue = b
        alpha = a
    }

    func fade(_ value: CGFloat) -> Self {
        Self(redValue, greenValue, blueValue, alpha * value)
    }

    func mixed(_ other: Self, _ amount: CGFloat) -> Self {
        Self(
            redValue + amount * (other.redValue - redValue),
            greenValue + amount * (other.greenValue - greenValue),
            blueValue + amount * (other.blueValue - blueValue),
            alpha
        )
    }

    var bright: Self { mixed(.snow, 0.43) }
    var dim: Self { mixed(.ink, 0.53) }

    var color: CGColor {
        CGColor(red: redValue, green: greenValue, blue: blueValue, alpha: alpha)
    }

    static let ink: Self = 0x102338
    static let blue: Self = 0x216696
    static let navy: Self = 0x244D6C
    static let teal: Self = 0x238D8B
    static let pine: Self = 0x23614D
    static let green: Self = 0x40945B
    static let copper: Self = 0xD78036
    static let brass: Self = 0xC39244
    static let rust: Self = 0xAC452D
    static let orange: Self = 0xF47D25
    static let red: Self = 0xB82E35
    static let berry: Self = 0x862F44
    static let yellow: Self = 0xF5BA30
    static let snow: Self = 0xF6FCFF
    static let ice: Self = 0xBDDDEE
    static let steel: Self = 0x728EA1
    static let silver: Self = 0xB7C7D3
    static let cream: Self = 0xFFE7B0
    static let wood: Self = 0xA3623F
    static let bark: Self = 0x5D3832
    static let leather: Self = 0x864432
    static let dark: Self = 0x243338
}

struct FieldDrawing {
    typealias Ink = FieldInk

    let c: CGContext
    let id: String
    let b: Bool

    func draw(_ item: String) {
        contactSnow(item)
        switch item {
        case "crate": crate()
        case "bucket": bucket()
        case "thermos": thermos()
        case "mug": mug()
        case "lantern": lantern()
        case "stool": stool()
        case "sled": sled()
        case "bag": bag()
        case "tackle": tackle()
        case "lunchbox": lunchbox()
        case "kettle": kettle()
        case "flask": flask()
        case "shovel": shovel()
        case "scoop": scoop()
        case "rod": rod()
        case "reel": reel()
        case "mitten": redChar()
        case "hat": hat()
        case "scarf": scarf()
        case "blanket": blanket()
        case "cushion": cushion()
        case "boot": boot()
        case "strap": strap()
        case "glove": scarletPerch()
        case "flag": flag()
        case "pennant": pennant()
        case "patch": patch()
        case "pouch": pouch()
        case "sock": sock()
        case "towel": towel()
        case "pack": pack()
        case "seat": seat()
        case "cone": pineCone()
        case "twig": twig()
        case "reed": reed()
        case "stone": stone()
        case "footprint": footprint()
        case "snowball": snowball()
        case "log": logPile()
        case "stump": stump()
        case "icehole": icehole()
        case "iceblock": iceblock()
        case "sprig": sprig()
        case "feather": feather()
        case "shell": shell()
        case "leaf": leaf()
        case "track": track()
        case "driftwood": driftwood()
        case "rope": rope()
        case "hook": hook()
        case "float": bobber()
        case "spoon": spoon()
        case "lid": lid()
        case "buckle": buckle()
        case "post": post()
        case "peg": peg()
        case "ring": ring()
        case "compass": compass()
        case "carabiner": carabiner()
        case "box": fieldBox()
        case "handle": handle()
        case "bell": bell()
        case "net": net()
        case "tag": tag()
        default: break
        }
        settledSnow(item)
    }

    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x, y: y)
    }

    func rect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat = 0) -> CGPath {
        let bounds = CGRect(x: x, y: y, width: width, height: height)
        let r = min(radius, min(width, height) / 2)
        return CGPath(roundedRect: bounds, cornerWidth: r, cornerHeight: r, transform: nil)
    }

    func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry), transform: nil)
    }

    func path(_ draw: (CGMutablePath) -> Void) -> CGPath {
        let result = CGMutablePath()
        draw(result)
        return result
    }

    func poly(_ values: CGFloat...) -> CGPath {
        points(values, closed: true)
    }

    func line(_ values: CGFloat...) -> CGPath {
        points(values, closed: false)
    }

    private func points(_ values: [CGFloat], closed: Bool) -> CGPath {
        path { p in
            guard values.count >= 4 else { return }
            p.m(values[0], values[1])
            for i in stride(from: 2, to: values.count - 1, by: 2) {
                p.l(values[i], values[i + 1])
            }
            if closed { p.closeSubpath() }
        }
    }

    func arc(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGPath {
        path { p in
            p.addArc(center: point(x, y), radius: radius, startAngle: from * .pi / 180, endAngle: to * .pi / 180, clockwise: false)
        }
    }

    func radial(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ count: Int, inner: CGFloat? = nil, offset: CGFloat = -90) -> CGPath {
        let corners = count * (inner == nil ? 1 : 2)
        return path { p in
            for i in 0..<corners {
                let t = (offset + 360 * CGFloat(i) / CGFloat(corners)) * .pi / 180
                let d = i.isMultiple(of: 2) ? r : inner ?? r
                let vertex = point(x + d * cos(t), y + d * sin(t))
                if i == 0 { p.move(to: vertex) } else { p.addLine(to: vertex) }
            }
            p.closeSubpath()
        }
    }

    func group(_ draw: () -> Void) {
        c.saveGState()
        draw()
        c.restoreGState()
    }

    func clipped(_ shape: CGPath, _ draw: () -> Void) {
        group {
            c.addPath(shape)
            c.clip()
            draw()
        }
    }

    func place(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, draw: () -> Void) {
        group {
            c.translateBy(x: x, y: y)
            c.scaleBy(x: width / 100, y: height / 100)
            draw()
        }
    }

    func turn(_ degrees: CGFloat, _ x: CGFloat = 50, _ y: CGFloat = 50, draw: () -> Void) {
        group {
            c.translateBy(x: x, y: y)
            c.rotate(by: degrees * .pi / 180)
            c.translateBy(x: -x, y: -y)
            draw()
        }
    }

    func mirror(_ enabled: Bool, _ draw: () -> Void) {
        group {
            if enabled {
                c.translateBy(x: 100, y: 0)
                c.scaleBy(x: -1, y: 1)
            }
            draw()
        }
    }

    func fill(_ shape: CGPath, _ color: Ink) {
        c.setFillColor(color.color)
        c.addPath(shape)
        c.fillPath()
    }

    func stroke(_ shape: CGPath, _ color: Ink, _ width: CGFloat) {
        c.setStrokeColor(color.color)
        c.setLineWidth(width)
        c.addPath(shape)
        c.strokePath()
    }

    func gradient(_ shape: CGPath, _ colors: [Ink], horizontal: Bool = false) {
        let box = shape.boundingBoxOfPath
        let paint = colors.map { $0.color } as CFArray
        guard let ramp = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: paint, locations: nil) else {
            if let first = colors.first { fill(shape, first) }
            return
        }
        let start = point(box.minX, box.minY)
        let end = horizontal ? point(box.maxX, box.minY) : point(box.minX, box.maxY)
        clipped(shape) {
            c.drawLinearGradient(ramp, start: start, end: end, options: [.drawsAfterEndLocation, .drawsBeforeStartLocation])
        }
    }

    func surface(_ shape: CGPath, _ ink: Ink, edge: CGFloat = 1.6) {
        gradient(shape, [ink.bright, ink, ink.mixed(.ink, 0.15), ink.dim])
        if edge > 0 { stroke(shape, ink.dim, edge) }
    }

    func metal(_ shape: CGPath, _ ink: Ink = .silver) {
        gradient(shape, [ink.dim, ink.bright, ink.mixed(.snow, 0.78), ink, ink.dim, ink, ink.dim], horizontal: true)
        if shape.boundingBoxOfPath.height > 32 {
            polishedEdge(shape)
        }
        stroke(shape, ink.dim, 1.6)
    }

    func tube(_ shape: CGPath, _ ink: Ink, _ width: CGFloat) {
        stroke(shape, ink.dim, width)
        stroke(shape, ink, width * 0.72)
        group {
            c.translateBy(x: -width * 0.1, y: -width * 0.13)
            stroke(shape, ink.bright, width * 0.21)
        }
    }

    func stitch(_ shape: CGPath, _ color: Ink = .cream, _ width: CGFloat = 1.5) {
        group {
            c.setLineDash(phase: 0, lengths: [width * 2.2, width * 2])
            stroke(shape, color, width)
        }
    }

    func rivet(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat = 3, _ color: Ink = .brass) {
        fill(oval(x, y + 1, radius + 1, radius + 0.7), .ink.fade(0.7))
        surface(oval(x, y, radius, radius), color, edge: 0.8)
        fill(oval(x - radius * 0.27, y - radius * 0.42, radius * 0.44, radius * 0.21), .snow.fade(0.84))
    }

    func shadow(_ x: CGFloat = 52, _ y: CGFloat = 88, _ rx: CGFloat = 45, _ ry: CGFloat = 10) {
        group {
            c.translateBy(x: x, y: y)
            c.scaleBy(x: rx, y: ry)
            let colors = [Ink.ink.fade(0.56).color, Ink.navy.fade(0.32).color, Ink.blue.fade(0).color] as CFArray
            if let ramp = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: nil) {
                c.drawRadialGradient(ramp, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
            }
        }
    }

    func fabric(_ shape: CGPath, _ color: Ink) {
        surface(shape, color)
        clipped(shape) {
            let box = shape.boundingBoxOfPath
            for i in stride(from: box.minX - box.height, through: box.maxX, by: 4) {
                stroke(line(i, box.maxY, i + box.height * 0.8, box.minY), .snow.fade(0.11), 0.9)
            }
            for i in stride(from: box.minY, through: box.maxY, by: 5) {
                stroke(line(box.minX, i, box.maxX, i + 2), .ink.fade(0.09), 1.1)
            }
        }
    }

    func weave(_ shape: CGPath, _ color: Ink, spacing: CGFloat = 13, crossed: Bool, diagonal: Bool = true, width: CGFloat = 3) {
        clipped(shape) {
            let slope: CGFloat = diagonal ? 100 : 0
            for i in stride(from: -100 as CGFloat, through: 100, by: spacing) {
                stroke(line(i, 0, i + slope, 100), color, width)
                if crossed {
                    stroke(line(100, i, 0, i + slope), color, width)
                }
            }
        }
    }

    func checks(_ color: Ink, _ step: CGFloat) {
        let count = Int(100 / step) + 1
        for i in 0..<count {
            for j in 0..<count where (i + j).isMultiple(of: 2) {
                fill(rect(CGFloat(i) * step, CGFloat(j) * step, step, step), color)
            }
        }
    }

    func wood(_ shape: CGPath, _ tint: Ink = .wood) {
        surface(shape, tint)
        clipped(shape) {
            let bounds = shape.boundingBoxOfPath
            if bounds.width >= 24 && bounds.height > 16 {
                timberWhorl(in: bounds)
            }
            for i in 0..<9 {
                let y = CGFloat(i) * 11 + 6
                let bend: CGFloat = i.isMultiple(of: 2) ? -6 : 8
                let grain = path { p in
                    p.m(0, y)
                    p.c(25, y + bend, 53, y - bend, 100, y)
                }
                stroke(grain, .bark.fade(0.36), 1.5)
            }
        }
    }

    func snowCrest(_ x: CGFloat, _ y: CGFloat, _ length: CGFloat) {
        let lip = path { p in
            p.m(x, y)
            p.q(x + length * 0.25, y - 5, x + length * 0.42, y - 2)
            p.q(x + length * 0.66, y - 6, x + length, y + 1)
            p.l(x + length * 0.28, y + 2)
            p.closeSubpath()
        }
        gradient(lip, [.snow, .ice, Ink.steel.fade(0.35)])
    }
}

extension CGMutablePath {
    func m(_ x: CGFloat, _ y: CGFloat) {
        move(to: CGPoint(x: x, y: y))
    }

    func l(_ x: CGFloat, _ y: CGFloat) {
        addLine(to: CGPoint(x: x, y: y))
    }

    func q(_ x: CGFloat, _ y: CGFloat, _ endX: CGFloat, _ endY: CGFloat) {
        addQuadCurve(to: CGPoint(x: endX, y: endY), control: CGPoint(x: x, y: y))
    }

    func c(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
    }
}
