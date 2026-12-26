import CoreGraphics
import Foundation

extension FieldDrawing {
    func contactSnow(_ item: String) {
        switch item {
        case "crate", "tackle", "box", "bag", "pack":
            compression(9, at: 83, width: 82, depth: 9)
        case "bucket", "kettle", "flask", "thermos":
            compression(21, at: 87, width: 58, depth: 8)
        case "lantern":
            compression(11, at: 87, width: 78, depth: 8)
        case "stump", "post", "reed":
            compression(20, at: 82, width: 68, depth: 10)
        case "sled", "log":
            compression(8, at: 82, width: 84, depth: 12)
        case "stool":
            compression(5, at: 86, width: 30, depth: 9)
            compression(65, at: 85, width: 30, depth: 10)
        default:
            break
        }
    }

    private func compression(_ left: CGFloat, at y: CGFloat, width: CGFloat, depth: CGFloat) {
        let footprint = path { p in
            p.m(left, y)
            p.q(left + width * 0.1, y - depth * 0.5, left + width * 0.34, y - depth)
            p.q(left + width * 0.82, y - depth * 1.1, left + width, y)
            p.q(left + width * 0.95, y + depth, left + width * 0.51, y + depth)
            p.q(left + width * 0.16, y + depth * 0.95, left, y)
        }
        let tones = [Ink.steel.fade(0.13), .navy.fade(0.46), .ice.fade(0.38)]
        gradient(footprint, tones)
        let ridge = path { p in
            p.m(left + 3, y + 3)
            p.q(left + width * 0.27, y + depth * 1.38, left + width * 0.74, y + depth * 0.88)
        }
        stroke(ridge, .snow.fade(0.7), 1.4)
    }

    func settledSnow(_ item: String) {
        switch item {
        case "crate":
            powder(at: 6, y: 87, width: 22)
        case "stool":
            powder(at: 8, y: 91, width: 15)
            powder(at: 77, y: 90, width: 13)
        case "bag":
            powder(at: 14, y: 87, width: 21)
        case "pack":
            powder(at: 49, y: 90, width: 27)
        case "bucket":
            powder(at: 24, y: 90, width: 31)
        case "post":
            powder(at: 58, y: 88, width: 21)
        case "lantern":
            powder(at: 17, y: 92, width: 30)
        case "icehole":
            iceChips()
        case "sled":
            powder(at: 10, y: 89, width: 28)
        default:
            break
        }
    }

    private func powder(at x: CGFloat, y: CGFloat, width: CGFloat) {
        let drift = path { p in
            p.m(x - 1, y + 1)
            p.q(x + width * 0.1, y - 5, x + width * 0.3, y - 3)
            p.q(x + width * 0.5, y - 7, x + width * 0.66, y - 2)
            p.q(x + width * 0.88, y - 2, x + width, y + 2)
            p.q(x + width * 0.6, y + 3, x - 1, y + 1)
        }
        gradient(drift, [.snow, .ice, Ink.steel.fade(0.34)])
        fill(oval(x + 1, y - 2, 1.7, 1.1), .snow)
        fill(oval(x + width * 0.77, y - 4, 1, 0.9), .ice)
    }

    private func iceChips() {
        let fragments: [(CGFloat, CGFloat, CGFloat)] = [
            (17, 74, 7),
            (32, 85, 5),
            (82, 31, 8),
            (91, 39, 3),
            (69, 84, 5)
        ]
        for (x, y, r) in fragments {
            let sliver = poly(x - r, y, x + 1, y - r, x + r, y - 1, x + r * 0.7, y + 2)
            surface(sliver, .ice, edge: 0.45)
            fill(poly(x - r, y, x + 1, y - r, x + 2, y - 2), .snow)
        }
    }

    func polishedEdge(_ shape: CGPath) {
        let frame = shape.boundingBoxOfPath
        let x = frame.minX
        let y = frame.minY
        let w = frame.width
        let h = frame.height
        clipped(shape) {
            let sky = path { p in
                p.m(x, y)
                p.l(frame.maxX, y)
                p.l(frame.maxX, y + h * 0.21)
                p.q(frame.midX, y + h * 0.46, x, y + h * 0.3)
                p.closeSubpath()
            }
            gradient(sky, [.snow.fade(0.28), .ice.fade(0.03)])
            let horizon = path { p in
                p.m(x, y + h * 0.69)
                p.q(x + w * 0.17, y + h * 0.62, x + w * 0.32, y + h * 0.75)
                p.q(frame.midX, y + h * 0.57, frame.maxX, y + h * 0.55)
                p.l(frame.maxX, frame.maxY)
                p.l(x, frame.maxY)
                p.closeSubpath()
            }
            gradient(horizon, [.navy.fade(0.13), .ink.fade(0.02), .ice.fade(0.33)])
            let scratch = path { p in
                p.m(x + w * 0.18, y + h * 0.27)
                p.q(x + w * 0.22, y + h * 0.32, x + w * 0.29, y + h * 0.33)
            }
            stroke(scratch, .snow.fade(0.42), 0.9)
            let rim = path { p in
                p.m(x + w * 0.12, y + h * 0.78)
                p.q(x + w * 0.38, y + h * 0.91, x + w * 0.57, y + h * 0.87)
            }
            stroke(rim, .snow.fade(0.41), 1.2)
        }
    }

    func timberWhorl(in frame: CGRect) {
        let x = frame.minX + frame.width * 0.34
        let y = frame.minY + frame.height * 0.36
        let w = min(9, frame.width * 0.18)
        let h = min(4, frame.height * 0.16)
        fill(oval(x, y, w, h), .bark.fade(0.55))
        stroke(oval(x, y, w + 3, h + 2), .cream.fade(0.49), 1.2)
        stroke(oval(x, y, w * 0.5, h * 0.5), .ink.fade(0.41), 1.2)
        let grain = path { p in
            p.m(frame.minX, y)
            p.c(x - w, y - 14, x + w, y - 7, frame.maxX, y - 5)
        }
        stroke(grain, .cream.fade(0.35), 1.5)
    }

    func cableKnit(_ shape: CGPath, _ color: Ink) {
        let box = shape.boundingBoxOfPath
        clipped(shape) {
            let step: CGFloat = 9
            var column = box.minX + step / 2
            while column < box.maxX {
                let yarn = path { p in
                    var y = box.minY
                    while y < box.maxY {
                        p.m(column - 3, y)
                        p.q(column - 3, y + 4, column, y + 7)
                        p.q(column + 3, y + 4, column + 3, y)
                        y += step
                    }
                }
                stroke(yarn, color.dim.fade(0.34), 2)
                group {
                    c.translateBy(x: 0, y: -1)
                    stroke(yarn, color.bright.fade(0.48), 1.4)
                }
                column += step
            }
        }
    }

    func leatherSeam(_ path: CGPath, shade: Ink) {
        stroke(path, shade.dim, 4)
        group {
            c.translateBy(x: -1, y: -0.5)
            stroke(path, shade.bright, 2)
        }
        stitch(path, .cream, 1)
    }

    func teaSteamReflection() {
        let reflection = path { p in
            p.m(29, 24)
            p.c(35, 18, 54, 18, 65, 20)
            p.q(55, 22, 46, 22)
            p.q(37, 22, 29, 24)
        }
        fill(reflection, .ice.fade(0.56))
        fill(oval(63, 26, 3, 1.5), .cream.fade(0.71))
        fill(oval(69, 25, 1.3, 1.1), .cream.fade(0.51))
    }

    func lanternLens(_ glass: CGPath) {
        clipped(glass) {
            let glint = path { p in
                p.m(28, 38)
                p.q(54, 51, 37, 82)
                p.q(31, 55, 28, 38)
            }
            gradient(glint, [.snow.fade(0.47), .yellow.fade(0.12)])
            let flare = path { p in
                p.m(52, 72)
                p.c(32, 65, 45, 50, 51, 41)
                p.c(51, 55, 67, 63, 52, 72)
            }
            gradient(flare, [.yellow, .snow, .orange])
            stroke(line(68, 46, 69, 58), .cream.fade(0.69), 1.8)
        }
    }
}
