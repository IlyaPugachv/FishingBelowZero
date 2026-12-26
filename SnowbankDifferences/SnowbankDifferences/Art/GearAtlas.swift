import CoreGraphics
import Foundation

extension FieldDrawing {
    func crate() {
        let open = id == "L06.night.02" && !b
        let slats = id == "L10.day.05"
        let color: Ink = slats ? .wood : .blue
        shadow()
        if open {
            wood(poly(16, 5, 87, 5, 93, 30, 21, 33), .navy)
            stroke(poly(23, 10, 81, 10, 86, 26, 26, 27), .ice, 2)
        }
        surface(poly(7, 37, 76, 39, 93, 26, 92, 75, 76, 88, 8, 86), color)
        fill(poly(76, 38, 93, 26, 92, 75, 76, 88), .ink.fade(0.39))
        for y in [CGFloat(53), 70] {
            stroke(line(8, y, 76, y + 2, 92, y - 10), color.dim, 2)
            stroke(line(9, y + 2, 75, y + 4), color.bright, 1)
        }
        let lid = poly(5, 38, 22, 23, 94, 24, 76, 41)
        if open {
            fill(lid, .ink)
            stroke(lid, .steel, 3)
            stroke(line(23, 25, 23, 37), .blue, 2)
        } else {
            wood(lid, color.bright)
            metal(rect(5, 38, 72, 7, 2), .steel)
            tube(line(77, 41, 94, 26), .steel, 6)
            snowCrest(12, 36, 20)
        }
        for x in [CGFloat(10), 69] {
            metal(rect(x, 43, 6, 42, 1), .steel)
            rivet(x + 3, 49, 1.65)
            rivet(x + 3, 80, 1.65)
        }
        if slats {
            let count = b ? 2 : 3
            for i in 0..<count {
                let x = 25 + CGFloat(i) * 17
                wood(rect(x - 5, 44, 11, 42, 1), .brass)
                rivet(x, 50, 2, .steel)
                rivet(x, 81, 2, .steel)
            }
        } else if id == "L01.day.02" || id == "L12.night.03" {
            let badge: CGPath
            if !b {
                badge = oval(42, 65, 16, 16)
            } else if id == "L01.day.02" {
                badge = poly(42, 47, 61, 65, 42, 83, 23, 65)
            } else {
                badge = rect(26, 49, 32, 32, 1)
            }
            surface(badge, id == "L01.day.02" ? .cream : .brass)
            stroke(badge, .bark, 2.5)
            rivet(42, 65, 3.5, .steel)
        } else {
            metal(rect(30, 45, 22, 14, 3), .brass)
            fill(oval(41, 52, 4, 3), .ink)
        }
    }

    func bucket() {
        shadow(52, 91, 39, 8)
        let lowered = (id == "L02.day.04" || id == "L05.day.04") && b
        let painted = id == "L12.day.02"
        let tint: Ink
        switch id {
        case "L06.night.01": tint = .blue
        case "L12.day.02": tint = b ? .orange : .green
        case "L02.day.04": tint = .teal
        default: tint = .silver
        }
        let wall = path { p in
            p.m(11, 38)
            p.l(20, 84)
            p.c(25, 96, 73, 96, 80, 84)
            p.l(89, 38)
            p.closeSubpath()
        }
        metal(wall, tint)
        clipped(wall) {
            if painted {
                if b {
                    checks(.cream, 14)
                } else {
                    for y in [CGFloat(51), 69] {
                        stroke(line(12, y, 31, y + 11, 50, y, 69, y + 11, 88, y), .cream, 7)
                    }
                }
            }
        }
        stroke(path { p in
            p.m(20, 81)
            p.q(50, 95, 80, 81)
        }, .ink.fade(0.46), 3)
        if !lowered {
            tube(path { p in
                p.m(14, 43)
                p.c(16, -4, 84, -4, 86, 43)
            }, .steel, 5)
            if id == "L06.night.01" {
                metal(rect(30, 4, 40, 13, 1), .wood)
                if b {
                    surface(oval(31, 10, 9, 9), .copper)
                    surface(oval(69, 10, 9, 9), .copper)
                }
            } else if id == "L03.night.01" && b {
                surface(rect(27, 4, 46, 11, 1), .wood)
            } else {
                tube(path { p in
                    p.m(31, 15)
                    p.q(50, 2, 69, 15)
                }, .copper, 12)
            }
        }
        surface(oval(50, 38, 40, 13), .ink)
        stroke(oval(50, 38, 40, 13), .steel, 5)
        stroke(oval(50, 37, 40, 13), .snow, 1.7)
        if id == "L10.night.04" {
            mirror(b) {
                metal(poly(17, 29, 2, 30, 13, 44, 22, 44), .silver)
                fill(poly(19, 32, 6, 32, 17, 39), .navy)
            }
        }
        if lowered {
            tube(path { p in
                p.m(14, 44)
                p.c(18, 83, 82, 83, 86, 44)
            }, .steel, 5)
            tube(line(34, 71, 66, 71), .copper, 10)
        }
        rivet(14, 43, 3)
        rivet(86, 43, 3)
    }

    func thermos() {
        let sleeve = id == "L01.day.03"
        let painted = id == "L09.night.03"
        let tint: Ink = painted ? (b ? .green : .blue) : (sleeve ? (b ? .blue : .red) : .teal)
        shadow(53, 90, 37, 9)
        metal(rect(21, 24, 58, 68, 11), tint)
        surface(oval(50, 27, 28, 8), tint)
        metal(rect(23, 81, 54, 11, 5), .steel)
        metal(rect(29, 14, 42, 12, 2))
        let cap = id == "L04.day.04" && !b ? oval(50, 12, 26, 11) : rect(24, 6, 52, 15, 3)
        metal(cap, .steel)
        stroke(line(29, 20, 71, 20), .ink, 2)
        switch id {
        case "L01.day.03":
            if b {
                surface(rect(21, 48, 58, 12, 2), .snow)
            } else {
                stroke(line(23, 46, 37, 62, 51, 46, 65, 62, 77, 46), .snow, 8)
            }
        case "L01.night.01":
            surface(rect(21, 35, 58, 11, 2), .cream)
            if !b { surface(rect(21, 59, 58, 11, 2), .cream) }
        case "L02.day.06":
            if !b { metal(rect(21, 45, 58, 15, 2), .dark) }
        case "L05.day.03":
            surface(rect(21, 28, 58, 26, 4), b ? .silver : .green)
            if b {
                stroke(line(23, 38, 77, 38), .snow, 5)
                stroke(line(23, 48, 77, 48), .snow, 4)
            } else {
                fill(poly(50, 29, 66, 41, 50, 53, 34, 41), .cream)
            }
        case "L07.night.03":
            if b {
                tube(path { p in
                    p.m(25, 39)
                    p.c(5, 38, 6, 70, 26, 76)
                }, .leather, 11)
            } else {
                tube(line(25, 39, 73, 60), .leather, 11)
            }
            rivet(25, 39)
            rivet(73, 60)
        case "L09.night.03":
            if b {
                metal(oval(50, 54, 19, 17))
            } else {
                metal(rect(26, 39, 48, 9, 2))
                metal(rect(26, 59, 48, 9, 2))
            }
        case "L11.night.04":
            let y: CGFloat = b ? 75 : 32
            tube(oval(79, y, 13, 12), .orange, 6)
            rivet(70, y, 4)
        default:
            stroke(line(31, 35, 31, 73), .snow.fade(0.45), 3)
        }
    }

    func mug() {
        let pewter = id == "L05.night.03"
        let pattern = id == "L08.night.02"
        let badge = id == "L11.day.03"
        let body: Ink
        switch id {
        case "L08.night.02": body = b ? .blue : .orange
        case "L11.day.03": body = b ? .green : .yellow
        case "L02.night.04": body = .silver
        case "L05.night.03": body = .steel
        case "L01.day.06": body = .berry
        default: body = .teal
        }
        shadow(51, 82, 46, 12)
        if id == "L10.day.03" && !b {
            metal(oval(50, 80, 48, 15), .brass)
            stroke(oval(50, 78, 40, 10), .cream, 2)
        }
        let move = id == "L01.day.06" || id == "L02.night.04"
        mirror(move && !b) {
            tube(path { p in
                p.m(74, 34)
                p.c(103, 21, 101, 69, 74, 66)
            }, body, 9)
        }
        let cup = path { p in
            p.m(20, 24)
            if pewter {
                p.l(21, 42)
                p.q(33, 54, 23, 64)
            }
            p.l(25, 74)
            p.c(25, 85, 75, 85, 75, 74)
            p.l(80, 24)
            p.closeSubpath()
        }
        metal(cup, body)
        clipped(cup) {
            if id == "L02.night.04" {
                for y in [CGFloat(40), 69] {
                    let belt = path { p in
                        p.m(21, y)
                        p.q(50, y + 8, 79, y)
                    }
                    tube(belt, .steel, 4)
                }
            }
            if pattern && b {
                for x in [CGFloat(32), 50, 68] {
                    fill(oval(x, 46, 5, 5), .cream)
                    fill(oval(x - 3, 66, 5, 5), .cream)
                }
            } else if pattern {
                stroke(line(20, 45, 80, 45), .cream, 8)
                stroke(line(20, 63, 80, 63), .cream, 8)
            } else if badge && b {
                fill(radial(50, 55, 20, 5, inner: 9), .snow)
            } else if badge {
                stroke(oval(50, 42, 5, 5), .navy, 4)
                stroke(line(50, 47, 50, 70), .navy, 5)
                stroke(line(41, 52, 59, 52), .navy, 4)
                stroke(line(35, 60, 39, 66, 50, 70, 61, 66, 65, 60), .navy, 5)
            }
        }
        if id == "L07.night.05" {
            let foot = b ? rect(30, 73, 40, 13, 3) : poly(26, 71, 74, 71, 88, 87, 12, 87)
            metal(foot, .teal)
        }
        metal(oval(50, 23, 31, 12))
        fill(oval(50, 23, 27, 9), .ink)
        surface(oval(50, 26, 24, 5), .bark)
        teaSteamReflection()
        stroke(line(31, 25, 42, 24), .cream.fade(0.67), 2)
    }

    func lantern() {
        shadow()
        let hoodChange = id == "L02.night.01"
        let trapezoid = id == "L10.day.01" && b
        let wire = trapezoid ? line(23, 36, 35, 5, 65, 5, 77, 36) : path { p in
            p.m(23, 36)
            p.c(18, -6, 82, -6, 77, 36)
        }
        tube(wire, .brass, 4.5)
        let glass = rect(23, 32, 54, 51, 15)
        gradient(glass, [0xA04B1D, .orange, .cream, .yellow, 0xD55421])
        stroke(glass, .wood, 3)
        fill(oval(50, 61, 11, 15), .cream.fade(0.8))
        lanternLens(glass)
        stroke(line(30, 46, 30, 68), .snow.fade(0.64), 3)
        if id == "L07.day.01" {
            if b {
                let upper = line(31, 59, 50, 43)
                let lower = line(47, 73, 69, 50)
                stroke(upper, .steel, 11)
                stroke(lower, .steel, 11)
                stroke(upper, .snow, 8)
                stroke(lower, .snow, 8)
            } else {
                let star = radial(50, 57, 21, 5, inner: 9)
                fill(star, .snow)
                stroke(star, .steel, 2)
            }
        }
        for x in [CGFloat(17), 83] {
            tube(line(x, 37, x, 78), .steel, 8)
            rivet(x, 40, 3)
        }
        if hoodChange && b {
            metal(rect(27, 17, 46, 15, 3), .navy)
            surface(rect(9, 28, 82, 9, 3), .steel)
        } else {
            metal(oval(50, 33, 32, 18), .navy)
            surface(rect(15, 31, 70, 7, 2), .brass)
        }
        if id == "L02.lantern.01" {
            surface(rect(28, 36, 13, 17, 2), .dark)
            if !b { surface(rect(59, 36, 13, 17, 2), .dark) }
        }
        metal(rect(14, 77, 72, 15, 5), .navy)
        surface(rect(11, 86, 78, 6, 3), .brass)
        rivet(50, 81, 5, .brass)
    }

    func stool() {
        shadow()
        let high = id == "L05.night.02"
        let y: CGFloat = high ? 44 : 22
        if high && !b {
            tube(line(15, 52, 14, 10, 83, 10, 83, 50), .steel, 6)
            fabric(rect(12, 5, 73, 28, 5), .teal)
            stitch(rect(17, 10, 63, 18, 3))
        }
        for x in [CGFloat(20), 8] {
            let bottom = x + 64
            tube(line(x, y + 17, bottom, 88), .steel, 8)
            tube(line(bottom, y + 13, x + 5, 89), .steel, 8)
            rivet(x + 35, (y + 105) / 2)
            surface(rect(bottom - 6, 86, 12, 7, 2), .dark)
            surface(rect(x, 86, 12, 7, 2), .dark)
        }
        if high && b {
            fabric(rect(18, 66, 62, 10, 4), .teal)
        }
        let panel = poly(5, y + 5, 17, y - 11, 92, y - 11, 82, y + 24, 8, y + 24)
        let shade: Ink
        switch id {
        case "L02.day.03": shade = b ? .orange : .green
        case "L05.night.01": shade = b ? .red : .blue
        case "L06.day.02": shade = b ? .blue : .berry
        case "L08.day.02": shade = b ? .green : .yellow
        default: shade = .teal
        }
        fabric(panel, shade)
        clipped(panel) {
            switch id {
            case "L02.day.03":
                if b {
                    weave(panel, .cream, spacing: 23, crossed: false, width: 7)
                } else {
                    stroke(line(46, y - 10, 46, y + 22), .cream, 8)
                    stroke(line(22, y + 6, 70, y + 6), .cream, 8)
                }
            case "L05.night.01":
                if b { fill(oval(47, y + 6, 17, 14), .cream) }
                else { stroke(line(11, y + 6, 86, y + 6), .snow, 8) }
            case "L06.day.02", "L08.day.02":
                if b {
                    stroke(line(20, y - 8, 73, y + 20), .snow, 6)
                    stroke(line(20, y + 20, 73, y - 8), .snow, 6)
                } else {
                    stroke(panel, id == "L08.day.02" ? .blue : .cream, 13)
                }
            default:
                stitch(line(9, y + 15, 84, y + 15))
            }
        }
        if id == "L12.day.03" && !b {
            fabric(rect(10, 4, 79, 34, 13), .orange)
            stitch(rect(16, 9, 67, 24, 9))
        }
        tube(line(9, y + 24, 80, y + 24), .leather, 5)
    }

    func sled() {
        shadow()
        for y in [CGFloat(72), 87] {
            tube(path { p in
                p.m(9, y)
                p.l(78, y)
                p.q(95, y, 93, y - 22)
            }, .steel, 7)
            for x in [CGFloat(20), 63] {
                tube(line(x, y, x + 2, y - 23), .wood, 6)
            }
        }
        for i in 0..<4 {
            let y = 31 + CGFloat(i) * 8
            wood(poly(10, y, 79, y, 85, y + 7, 9, y + 8))
        }
        wood(rect(6, 57, 80, 13, 3), .leather)
        rivet(14, 63)
        rivet(72, 63)
        if id == "L03.day.01" {
            fabric(rect(17, 12, 58, 40, 11), b ? .rust : .blue)
            if b {
                stroke(rect(23, 18, 46, 28, 6), .cream, 4)
            } else {
                stroke(line(46, 19, 46, 45), .snow, 7)
                stroke(line(29, 32, 63, 32), .snow, 7)
            }
        } else if id == "L03.night.03" {
            let marker = b ? rect(24, 50, 37, 21, 3) : oval(42, 60, 14, 14)
            surface(marker, b ? .yellow : .snow)
            stroke(marker, .ink, 2)
        } else if id == "L02.memory.01" {
            let x: CGFloat = b ? 63 : 18
            place(x, b ? 37 : 8, 36, 43) { coil(.brass) }
        }
    }

    func bag() {
        let carry = id == "L09.memory.02"
        let flap = id == "L01.night.05" || id == "L06.memory.01"
        let plaid = id == "L04.night.03"
        let panel = id == "L12.night.02"
        let tint: Ink = plaid ? (b ? .green : .red) : .pine
        shadow()
        if carry && b {
            tube(line(22, 38, 22, 9, 78, 9, 78, 38), .leather, 9)
        } else if !flap {
            for x in [CGFloat(9), 27] {
                tube(path { p in
                    p.m(x + 4, 43)
                    p.c(x + 5, -4, x + 57, -4, x + 59, 43)
                }, .leather, 8)
            }
        }
        let shell = path { p in
            p.m(21, 29)
            p.q(50, 23, 79, 29)
            p.c(92, 30, 96, 70, 93, 82)
            p.q(91, 94, 10, 87)
            p.c(3, 73, 7, 37, 21, 29)
        }
        fabric(shell, tint)
        stroke(shell, tint.dim, 3)
        if plaid { weave(shell, .cream, spacing: 17, crossed: !b, diagonal: b) }
        surface(rect(13, 80, 74, 9, 4), .leather)
        if flap && !b {
            if id == "L06.memory.01" {
                tube(line(18, 19, 84, 19), .green, 18)
            } else {
                fabric(rect(18, 7, 64, 29, 6), .leather)
                stitch(rect(24, 11, 52, 18, 4))
            }
            surface(oval(50, 35, 36, 13), .ink)
            stroke(oval(50, 35, 36, 13), .copper, 4)
            stroke(line(27, 38, 65, 36), .berry, 6)
        } else if panel {
            let face = rect(18, 34, 64, 42, 8)
            fabric(face, b ? .orange : .blue)
            if b {
                fill(radial(50, 55, 19, 10, inner: 13), .cream)
            } else {
                fill(poly(23, 69, 45, 40, 54, 53, 63, 45, 76, 69), .snow)
            }
        } else if !plaid {
            fabric(rect(13, 28, 74, 27, 8), tint.bright)
            stitch(line(18, 48, 81, 48))
            let pair = !flap && !carry
            let tabs = pair && !b ? [CGFloat(30), 70] : pair ? [CGFloat(30)] : [CGFloat(50)]
            for x in tabs {
                surface(rect(x - 7, 34, 14, 38, 4), .leather)
                let buckle = rect(x - 10, 45, 20, 17, 3)
                if id == "L11.day.01" || id == "L02.night.06" {
                    metal(buckle, .brass)
                    rivet(x, 54, 3, .steel)
                } else {
                    tube(buckle, .brass, 4)
                    stroke(line(x, 52, x, 62), .cream, 3)
                }
            }
        }
    }

    func tackle() {
        shadow()
        surface(rect(6, 25, 88, 59, 8), .navy)
        surface(poly(7, 30, 18, 12, 86, 12, 93, 30), .teal)
        tube(line(33, 23, 38, 16, 62, 16, 67, 23), .dark, 6)
        metal(rect(5, 37, 90, 8, 2), .silver)
        stroke(line(12, 76, 88, 76), .blue.bright, 4)
        switch id {
        case "L05.memory.01":
            fill(rect(13, 47, 74, 29, 3), .ink)
            if b {
                surface(rect(14, 48, 72, 26, 3), .blue)
                tube(line(41, 58, 59, 58), .steel, 6)
            } else {
                surface(poly(17, 51, 83, 51, 90, 84, 10, 84), .steel)
                for x in [CGFloat(17), 40, 63] {
                    fill(rect(x, 56, 19, 21, 2), .ink)
                    fill(oval(x + 9, 69, 6, 5), .orange)
                }
                metal(rect(10, 81, 80, 9, 2), .steel)
            }
        case "L08.memory.02":
            turn(b ? 0 : -55, 50, 35) {
                metal(rect(40, 31, 20, 37, 4), .brass)
                fill(rect(45, 53, 10, 8, 2), .ink)
            }
            rivet(50, 34)
        default:
            let triple = id == "L03.day.04"
            let positions: [CGFloat] = triple ? (b ? [22, 78] : [22, 50, 78]) : (b && id == "L11.night.01" ? [50] : [22, 78])
            for x in positions {
                metal(rect(x - 8, 30, 16, 32, 3), .brass)
                rivet(x, 54, 3, .steel)
            }
        }
    }

    func lunchbox() {
        shadow()
        let hinged = id == "L01.memory.02" || id == "L04.memory.02"
        if hinged && !b {
            metal(oval(50, 28, 41, 25), .steel)
            surface(oval(50, 27, 34, 19), .leather)
            stroke(oval(50, 27, 29, 15), .brass, 2)
        }
        let picnic = id == "L04.memory.02"
        metal(rect(6, 53, 88, 34, 16), picnic ? .copper : .teal)
        surface(oval(50, 56, 44, 21), .ink)
        stroke(oval(50, 56, 43, 21), .silver, 3)
        if picnic && !b {
            let lining = oval(50, 56, 37, 16)
            fabric(lining, .berry)
            weave(lining, .bark, spacing: 10, crossed: true, width: 2)
            stitch(oval(50, 56, 35, 14), .cream)
        }
        if id == "L11.memory.01" {
            let x: CGFloat = b ? 28 : 72
            surface(rect(x - 16, 42, 32, 28, 8), .orange)
            tube(line(50, 37, 50, 74), .steel, 5)
            metal(rect(100 - x - 16, 18, 32, 25, 6), .silver)
        } else if !hinged || b {
            let lid = oval(50, 49, 45, 23)
            let colored = id == "L07.night.01"
            surface(lid, colored ? (b ? .yellow : .red) : .silver)
            stroke(oval(50, 49, 37, 17), .snow.fade(0.7), 2)
            if colored {
                if b { surface(rect(24, 43, 52, 13, 3), .red) }
                else { metal(oval(50, 48, 14, 12), .brass) }
            }
        }
        rivet(50, 80)
    }

    func kettle() {
        shadow()
        let right = id == "L10.memory.01" ? !b : b && id == "L04.night.04"
        let folded = id == "L07.night.04" && b
        if !folded {
            tube(path { p in
                p.m(24, 56)
                p.c(12, -9, 88, -9, 76, 56)
            }, .steel, 7)
            tube(line(37, 11, 63, 11), .leather, 10)
        } else {
            tube(line(17, 51, 25, 34, 74, 34, 84, 51), .steel, 6)
        }
        mirror(right) {
            let spout = path { p in
                p.m(36, 58)
                p.q(21, 51, 17, 26)
                p.l(3, 22)
                p.q(4, 66, 31, 76)
                p.closeSubpath()
            }
            metal(spout, .copper)
            fill(oval(10, 24, 7, 3), .ink)
        }
        metal(rect(18, 39, 64, 50, 23), .copper)
        surface(oval(50, 43, 28, 9), .brass)
        metal(rect(43, 32, 14, 11, 3), .dark)
        rivet(26, 54, 4, .steel)
        rivet(74, 54, 4, .steel)
        stroke(line(32, 81, 67, 81), .cream.fade(0.56), 3)
    }

    func flask() {
        shadow(52, 90, 39, 9)
        let body = path { p in
            p.m(15, 82)
            p.l(15, 41)
            if id == "L08.night.06" && !b {
                p.l(37, 21)
                p.l(63, 21)
                p.l(85, 41)
            } else {
                p.c(15, 11, 85, 11, 85, 41)
            }
            p.l(85, 82)
            p.q(85, 91, 50, 91)
            p.q(15, 91, 15, 82)
        }
        metal(body)
        metal(rect(38, 13, 24, 10, 1), .steel)
        if id == "L10.night.06" && !b {
            fill(oval(50, 14, 11, 4), .ink)
            tube(line(63, 19, 74, 12), .steel, 5)
            metal(rect(67, 3, 23, 12, 4), .brass)
        } else {
            metal(rect(33, 5, 34, 13, 4), .brass)
        }
        fabric(rect(15, 44, 70, 34, 6), .leather)
        leatherSeam(line(17, 47, 82, 47), shade: .leather)
        stitch(rect(20, 49, 60, 24, 4))
        stroke(line(37, 65, 47, 53, 54, 62, 59, 58, 65, 65), .cream, 3)
    }

    func shovel() {
        shadow(53, 89, 39, 8)
        wood(rect(43, 15, 14, 54, 4))
        tube(poly(28, 8, 72, 8, 54, 27, 46, 27), .steel, 7)
        tube(line(29, 8, 71, 8), .orange, 10)
        let curve = id == "L11.day.04" && !b
        let blade = path { p in
            p.m(17, 46)
            p.l(83, 46)
            if curve {
                p.c(102, 110, -2, 110, 17, 46)
            } else {
                p.l(91, 91)
                p.l(9, 91)
            }
            p.closeSubpath()
        }
        metal(blade, id == "L07.day.02" ? .orange : .steel)
        for x in [CGFloat(31), 69] {
            tube(line(x, 54, x, 80), .silver, 5)
        }
        if id == "L12.day.05" && !b {
            tube(line(50, 54, 50, 80), .silver, 5)
        }
        rivet(50, 48)
        if !curve { snowCrest(16, 89, 30) }
    }

    func scoop() {
        shadow(48, 87, 42, 9)
        tube(line(49, 60, 63, 19), .wood, 11)
        if id == "L10.night.02" {
            if b {
                tube(line(63, 28, 63, 11), .blue, 10)
                tube(line(41, 10, 84, 10), .blue, 11)
            } else {
                surface(oval(64, 16, 16, 14), .red)
            }
        } else {
            tube(line(61, 29, 69, 10), .leather, 15)
        }
        let fan = id == "L06.memory.02" && !b
        let bowl = fan ? path { p in
            p.m(38, 41)
            p.l(58, 41)
            p.l(91, 80)
            p.q(49, 110, 6, 80)
            p.closeSubpath()
        } : rect(15, 43, 65, 48, 6)
        metal(bowl)
        for row in 0..<3 {
            for col in 0..<(row + 2) {
                let x = 42 + CGFloat(col) * 13 - CGFloat(row) * 6
                fill(oval(x, 54 + CGFloat(row) * 12, 4, 3.5), .navy)
            }
        }
    }

    func rod() {
        shadow(45, 84, 45, 9)
        mirror(id == "L05.night.05" && b) {
            let shaft = path { p in
                p.m(14, 81)
                p.q(56, 21, 95, 14)
            }
            tube(shaft, .navy, 5)
            tube(line(10, 86, 36, 55), .wood, 13)
            for i in 0..<4 {
                let d = CGFloat(i) * 6
                stroke(line(11 + d, 77 - d, 19 + d, 85 - d), .brass, 2)
            }
            tube(oval(41, 65, 14, 14), .steel, 6)
            fill(oval(41, 65, 9, 9), .orange)
            rivet(41, 65)
            stroke(line(50, 57, 91, 20), .steel, 1.8)
            stroke(oval(71, 34, 4, 4), .ink, 3)
            stroke(oval(91, 19, 4, 4), .ink, 3)
        }
    }

    func reel() {
        shadow()
        metal(oval(50, 50, 43, 43), .steel)
        surface(oval(50, 50, 37, 37), .navy)
        stroke(oval(50, 50, 30, 30), .copper, 6)
        let holes = id == "L05.memory.02"
        let count = holes ? (b ? 4 : 3) : 6
        for i in 0..<count {
            turn(CGFloat(i) * 360 / CGFloat(count)) {
                let radius: CGFloat = holes ? 10 : 5
                let aperture = oval(50, 28, radius, radius)
                fill(aperture, .ink)
                stroke(aperture, .ice, 2)
            }
        }
        if !holes {
            turn(b ? 180 : 0) {
                metal(rect(44, 13, 12, 39, 5), .silver)
                surface(oval(50, 14, 12, 11), id == "L11.lantern.03" ? .wood : .orange)
            }
        }
        rivet(50, 50, 9)
    }
}
