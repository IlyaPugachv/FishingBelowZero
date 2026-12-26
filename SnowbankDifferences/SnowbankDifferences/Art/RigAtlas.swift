import CoreGraphics
import Foundation

extension FieldDrawing {
    func coil(_ color: Ink) {
        let spiral = path { p in
            for i in 0...128 {
                let t = CGFloat(i) / 128
                let angle = t * .pi * 6.5
                let radius = 8 + t * 36
                let x = 50 + radius * cos(angle)
                let y = 50 + radius * sin(angle)
                if i == 0 { p.m(x, y) } else { p.l(x, y) }
            }
        }
        tube(spiral, color, 11)
        stitch(spiral, .cream.fade(0.65), 2)
        tube(line(46, 11, 48, 36), .leather, 7)
        tube(line(52, 11, 54, 35), .leather, 7)
    }

    func rope() {
        shadow()
        let cord: Ink
        switch id {
        case "L11.day.02": cord = .green
        case "L05.day.05": cord = .navy
        default: cord = .brass
        }
        if id == "L02.night.03" {
            place(1, 21, 64, 74) { coil(cord) }
            let tail = path { p in
                p.m(55, 62)
                p.l(68, 51)
                if b {
                    p.l(90, 14)
                } else {
                    p.c(93, 52, 105, 8, 77, 9)
                    p.c(56, 9, 47, 42, 68, 51)
                }
            }
            tube(tail, cord, 10)
            stitch(tail, .cream, 2)
        } else {
            coil(cord)
        }
    }

    private func curvedHook(_ color: Ink) {
        let contour = path { p in
            p.m(38, 21)
            p.l(38, 65)
            p.c(38, 98, 89, 93, 81, 52)
        }
        tube(contour, color, 12)
        tube(oval(38, 15, 11, 10), color, 7)
        surface(poly(72, 60, 82, 35, 89, 60), color)
    }

    func hook() {
        shadow(52, 83, 39, 12)
        switch id {
        case "L04.memory.03":
            for i in 0..<(b ? 3 : 2) {
                place(CGFloat(i) * 30 - 7, 6, 48, 87) { curvedHook(.steel) }
            }
        case "L09.day.06":
            curvedHook(.steel)
            if b {
                tube(path { p in
                    p.m(38, 42)
                    p.c(35, 86, 2, 70, 10, 34)
                }, .steel, 10)
                metal(poly(5, 37, 15, 20, 19, 40))
            }
        case "L05.lantern.03":
            mirror(!b) {
                let mooringHook = path { p in
                    p.m(33, 75)
                    p.l(33, 33)
                    p.c(33, 10, 78, 3, 83, 37)
                }
                tube(mooringHook, .steel, 13)
                metal(poly(73, 31, 83, 50, 93, 30))
                wood(rect(21, 54, 24, 40, 6), .leather)
                for y in [CGFloat(59), 70, 81] {
                    tube(line(22, y, 44, y + 3), .copper, 5)
                }
                rivet(33, 89)
            }
        case "L11.night.05":
            mirror(!b) {
                place(-18, 0, 115, 100) { curvedHook(.steel) }
            }
        default:
            turn(-23) {
                place(-10, 1, 112, 98) { curvedHook(.red) }
            }
        }
    }

    private func floatBody(_ hue: Ink) {
        tube(line(50, 8, 50, 91), .bark, 6)
        let pear = id == "L01.day.04" && b
        let shape = pear ? path { p in
            p.m(50, 8)
            p.c(57, 8, 83, 53, 83, 66)
            p.c(83, 99, 17, 99, 17, 66)
            p.c(17, 53, 41, 8, 50, 8)
        } : oval(50, 51, 35, 31)
        metal(shape, hue)
        clipped(shape) {
            fill(rect(10, 50, 80, 46), .cream.fade(0.82))
            if id == "L10.night.05" && b {
                for x in [CGFloat(29), 50, 71] {
                    fill(oval(x, 41, 7, 7), .snow)
                }
            } else {
                let height: CGFloat = id == "L10.night.05" ? 9 : 5
                stroke(line(14, 43, 86, 43), .snow, height)
            }
            stroke(line(17, 55, 83, 55), .ink, 5)
        }
        if id == "L06.night.05" {
            let tip = b ? poly(30, 25, 50, 2, 70, 25) : oval(50, 15, 16, 13)
            surface(tip, .yellow)
        } else if id == "L06.day.05" {
            metal(rect(34, 69, 32, 24, 7), .dark)
            tube(line(44, 85, 56, 85), .steel, 3)
        } else {
            fill(oval(50, 89, 4, 6), .steel)
        }
    }

    func bobber() {
        shadow()
        if id == "L05.day.06" {
            place(1, 14, 51, 80) { floatBody(.red) }
            if !b {
                place(48, 4, 51, 80) { floatBody(.orange) }
                stroke(path { p in
                    p.m(26, 85)
                    p.q(55, 101, 75, 77)
                }, .navy, 3)
            }
        } else {
            turn(id == "L06.day.05" && b ? 180 : 0) {
                floatBody(id == "L11.night.06" ? .orange : .red)
            }
        }
    }

    func spoon() {
        shadow(52, 77, 42, 13)
        let orient = id == "L01.memory.01"
        let square = id == "L04.night.06" && b
        let silver = orient || id == "L06.night.03"
        let tint: Ink = silver ? .silver : .wood
        turn(orient ? (b ? 90 : -90) : 26) {
            tube(line(50, 32, 50, 89), tint, 11)
            tube(line(50, 73, 50, 88), tint, 15)
            let bowl = square ? rect(21, 4, 58, 46, 4) : oval(50, 27, 24, 24)
            metal(bowl, tint)
            let interior = square ? rect(28, 11, 44, 32, 3) : oval(50, 27, 18, 18)
            gradient(interior, [tint.dim, tint, tint.bright])
            stroke(line(36, 36, 46, 40, 56, 39), .snow.fade(0.69), 3)
            fill(oval(50, 87, 3.4, 4), .ink)
        }
    }

    func lid() {
        shadow(52, 77, 44, 13)
        let tall = id == "L10.night.03" || id == "L12.night.05"
        if tall {
            let color: Ink = id == "L10.night.03" ? .brass : .steel
            metal(rect(15, 16, 70, 64, 13), color)
            surface(oval(50, 19, 35, 13), color.bright)
            stroke(oval(50, 18, 25, 8), color.dim, 3)
            metal(rect(11, 70, 78, 13, 5), .silver)
        } else {
            metal(oval(50, 57, 46, 31))
            surface(oval(50, 51, 41, 28), id == "L03.night.02" ? .blue : .steel)
            stroke(oval(50, 50, 34, 22), .ice, 2)
            tube(line(35, 48, 35, 34, 65, 34, 65, 48), .dark, 9)
            rivet(35, 48)
            rivet(65, 48)
        }
    }

    func buckle() {
        shadow()
        let shape = id == "L03.day.03" && !b ? oval(50, 50, 43, 40) : rect(8, 10, 84, 78, 9)
        tube(shape, .brass, 13)
        let slots = id == "L09.lantern.03"
        if id == "L01.lantern.02" || slots {
            let x: CGFloat = b ? 50 : 35
            tube(line(x, 13, x, 86), .brass, 10)
            if !b { tube(line(65, 13, 65, 86), .brass, 10) }
        } else {
            tube(line(50, 11, 50, 88), .steel, 9)
            mirror(id == "L07.memory.03" && b) {
                tube(line(50, 50, 88, 42), .silver, 10)
                rivet(50, 49, 7)
            }
        }
    }

    func post() {
        shadow(54, 90, 36, 9)
        let split = id == "L08.lantern.02"
        let trunk = path { p in
            p.m(22, 16)
            p.l(77, 16)
            if split {
                p.l(77, 28)
                p.l(b ? 42 : 53, 36)
                p.l(77, 44)
                if !b {
                    p.l(77, 56)
                    p.l(53, 64)
                    p.l(77, 72)
                }
            }
            p.l(77, 84)
            p.l(28, 91)
            p.closeSubpath()
        }
        surface(trunk, .wood)
        clipped(trunk) {
            fill(rect(64, 14, 20, 82), .ink.fade(0.25))
            for i in 0..<4 {
                let x = 29 + CGFloat(i) * 10
                stroke(line(x, 16, x + 3, 37, x, 69, x + 3, 90), .bark, 1.8)
            }
            stroke(oval(42, 69, 5, 9), .bark, 2)
        }
        if id == "L05.day.02" && b {
            surface(oval(50, 18, 32, 16), .wood)
        } else {
            wood(rect(18, 11, 64, 13, 3), .brass)
        }
        if id == "L05.day.01" && !b {
            tube(oval(50, 53, 24, 20), .brass, 10)
            rivet(50, 32, 6)
        } else if id == "L09.lantern.02" {
            tube(line(8, 37, 92, 37), .steel, 8)
            let y: CGFloat = b ? 73 : 33
            tube(oval(50, y, 34, 9), .brass, 8)
            stitch(oval(50, y, 34, 9), .cream)
        }
        snowCrest(19, 89, 51)
    }

    private func stake(_ hook: Bool) {
        let point = poly(30, 16, 70, 16, 65, 76, 50, 96, 35, 76)
        metal(point, .steel)
        stroke(line(44, 25, 44, 72), .ice, 4)
        if hook {
            tube(path { p in
                p.m(50, 36)
                p.c(52, 1, 8, 2, 12, 31)
            }, .steel, 15)
        } else if id == "L07.lantern.01" && b {
            surface(oval(50, 17, 33, 15), .wood)
        } else {
            metal(rect(10, 7, 80, 20, 2), id == "L07.lantern.01" ? .wood : .brass)
        }
    }

    func peg() {
        shadow(53, 82, 40, 12)
        if id == "L09.day.05" {
            for i in 0..<(b ? 3 : 2) {
                place(CGFloat(i) * 33, 3, 33, 94) { stake(false) }
            }
        } else {
            stake(id == "L02.lantern.02" && !b)
        }
    }

    func ring() {
        shadow(54, 85, 42, 13)
        let rim: CGPath
        switch id {
        case "L01.lantern.01" where b:
            rim = arc(50, 49, 37, 44, 316)
        case "L08.memory.03" where !b:
            rim = path { p in
                p.m(22, 12)
                p.l(22, 86)
                p.c(107, 86, 107, 12, 22, 12)
            }
        case "L11.memory.02" where !b:
            rim = radial(50, 49, 39, 6, offset: 0)
        default:
            rim = oval(50, 49, 37, 37)
        }
        let iron = id == "L05.lantern.02"
        tube(rim, iron ? .dark : .brass, 15)
        stroke(arc(50, 49, 38, 205, 235), .snow.fade(0.5), 3)
    }

    func compass() {
        shadow()
        let angular = id == "L03.lantern.02" && b
        let caseShape = angular ? radial(50, 50, 48, 8, offset: 22.5) : oval(50, 50, 46, 46)
        metal(caseShape, .brass)
        surface(oval(50, 50, 38, 38), .ink)
        for i in 0..<16 {
            turn(CGFloat(i) * 22.5) {
                let cardinal = i.isMultiple(of: 4)
                stroke(line(50, 15, 50, cardinal ? 23 : 19), .cream, cardinal ? 4 : 2)
            }
        }
        let angle: CGFloat
        switch id {
        case "L12.memory.03": angle = b ? 135 : -45
        case "L10.lantern.02": angle = b ? 90 : 0
        default: angle = 20
        }
        turn(angle) {
            surface(poly(50, 15, 60, 53, 40, 53), .orange)
            surface(poly(50, 78, 40, 50, 60, 50), .ice)
        }
        rivet(50, 50, 5)
        stroke(arc(50, 50, 34, 211, 251), .snow.fade(0.59), 2.5)
    }

    private func clipBody(_ open: Bool) {
        let shape = path { p in
            p.m(78, 29)
            p.c(80, 1, 15, -3, 18, 32)
            p.l(24, 72)
            p.c(27, 100, 79, 98, 78, 67)
        }
        tube(shape, .brass, 13)
        let x: CGFloat = open ? 41 : 78
        tube(line(78, 67, x, open ? 43 : 29), .silver, 10)
        rivet(78, 67, 6, .steel)
        turn(open ? -57 : 0, 78, 67) {
            metal(rect(68, 44, 20, 16, 3), .steel)
            stroke(line(71, 50, 84, 50), .ink.fade(0.4), 2)
            stroke(line(71, 54, 84, 54), .ink.fade(0.4), 2)
        }
    }

    func carabiner() {
        shadow()
        if id == "L03.memory.02" {
            place(0, 7, 62, 82) {
                turn(17) { clipBody(false) }
            }
            if !b {
                place(34, 23, 63, 74) {
                    turn(-43) { clipBody(false) }
                }
                tube(line(48, 61, 46, 69), .brass, 7)
            }
        } else if id == "L09.night.05" {
            place(2, 6, 47, 87) { clipBody(false) }
            if !b { place(51, 6, 47, 87) { clipBody(false) } }
        } else if id == "L10.lantern.03" {
            tube(oval(50, 49, 40, 33), .brass, 12)
            metal(rect(31, 10, 37, 13, 4), .brass)
        } else {
            clipBody(id == "L12.memory.02" && !b)
        }
    }

    func fieldBox() {
        shadow()
        let hinged = id == "L08.day.03"
        let painted = id == "L09.day.03"
        let small = id == "L01.night.02" || id == "L11.night.03"
        let body: Ink = painted ? (b ? .blue : .yellow) : .wood
        if small {
            let square = id == "L01.night.02"
            let tint: Ink = square ? .brass : .silver
            surface(rect(10, 28, 80, 57, 8), .leather)
            let cover: CGPath
            if b {
                cover = oval(50, 42, 42, 38)
            } else if square {
                cover = rect(9, 4, 82, 76, 2)
            } else {
                cover = poly(23, 5, 76, 5, 92, 23, 92, 63, 76, 80, 23, 80, 8, 63, 8, 23)
            }
            metal(cover, tint)
            stroke(oval(50, 42, 20, 18), tint.dim, 3)
            metal(rect(34, 36, 32, 11, 3), .steel)
            rivet(40, 41)
            rivet(60, 41)
            return
        }
        let base = rect(8, 40, 84, 48, 5)
        surface(base, body)
        stroke(line(10, 78, 89, 78), body.dim, 2)
        if hinged && !b {
            wood(rect(13, 6, 74, 36, 4))
            fabric(rect(18, 11, 64, 25, 3), .berry)
            fabric(poly(8, 55, 14, 38, 86, 38, 92, 55), .berry)
            stroke(line(8, 55, 92, 55), .brass, 3)
        } else if id == "L07.day.04" && !b {
            let arch = path { p in
                p.m(7, 45)
                p.c(7, -4, 93, -4, 93, 45)
                p.closeSubpath()
            }
            wood(arch, .wood)
        } else {
            surface(rect(5, 29, 90, 16, 5), body.bright)
        }
        if painted {
            for x in [CGFloat(10), 76] {
                metal(rect(x, 32, 14, 54, 3), b ? .ice : .dark)
            }
        }
        metal(rect(39, 50, 22, 16, 3), .brass)
        rivet(50, 57, 3, .steel)
    }

    func handle() {
        shadow(51, 84, 44, 13)
        let plate = id == "L07.day.05"
        if plate {
            wood(rect(8, 5, 84, 89, 6))
            for x in [CGFloat(16), 84] {
                rivet(x, 13)
                rivet(x, 85)
            }
        }
        let y: CGFloat = plate ? (b ? 79 : 40) : 73
        let height: CGFloat = plate ? 24 : 47
        let grip = path { p in
            p.m(21, y)
            p.l(21, y - height + 12)
            p.q(21, y - height, 33, y - height)
            p.l(67, y - height)
            p.q(79, y - height, 79, y - height + 12)
            p.l(79, y)
        }
        tube(grip, .steel, 10)
        rivet(21, y, 7)
        rivet(79, y, 7)
        if !plate {
            let wrap = rect(19, 13, 62, 28, 8)
            fabric(wrap, b ? .blue : .red)
            if b {
                for x in [CGFloat(31), 50, 69] {
                    fill(oval(x, 27, 6, 6), .cream)
                }
            } else {
                for x in [CGFloat(31), 48, 65] {
                    stroke(line(x - 4, 17, x + 5, 27, x - 4, 37), .cream, 5)
                }
            }
        }
    }

    func bell() {
        shadow()
        tube(oval(50, 15, 11, 10), .brass, 7)
        let body = path { p in
            p.m(9, 69)
            p.c(32, 46, 10, 17, 50, 18)
            p.c(90, 17, 68, 46, 91, 69)
            p.closeSubpath()
        }
        metal(body, .brass)
        stroke(line(24, 55, 76, 55), .bark, 3)
        stroke(line(22, 59, 78, 59), .cream, 2)
        fill(oval(50, 69, 41, 9), .bark)
        tube(line(50, 68, 50, 82), .steel, 5)
        if id == "L10.lantern.01" && b {
            metal(poly(50, 70, 65, 82, 50, 96, 35, 82), .brass)
        } else {
            metal(oval(50, 83, 11, 11), .brass)
        }
        if id == "L05.lantern.01" && !b {
            for i in 0..<4 {
                surface(oval(20 + CGFloat(i) * 20, 69, 11, 9), .brass)
            }
        } else {
            metal(rect(8, 65, 84, 8, 4), .brass)
        }
    }

    func net() {
        shadow(51, 81, 43, 13)
        let pocket = path { p in
            p.m(9, 29)
            p.q(19, 86, 52, 86)
            p.q(78, 85, 89, 30)
            p.closeSubpath()
        }
        fill(pocket, .navy.fade(0.18))
        weave(pocket, .navy, spacing: 15, crossed: true, width: 2)
        stroke(pocket, .steel, 3)
        tube(line(76, 45, 93, 89), .wood, 10)
        tube(oval(49, 31, 41, 20), .steel, 7)
        if id == "L11.lantern.02" {
            for x in [CGFloat(16), 82] {
                surface(oval(x, 40, 11, 10), .orange)
            }
            if !b { surface(oval(49, 50, 12, 11), .orange) }
        }
    }

    func tag() {
        shadow(51, 80, 39, 13)
        switch id {
        case "L03.memory.03":
            let arrow = poly(50, 6, 90, 40, 72, 40, 72, 89, 50, 75, 28, 89, 28, 40, 10, 40)
            let shape = b ? rect(21, 8, 58, 81, 4) : arrow
            fabric(shape, .orange)
            stitch(shape, .bark)
            rivet(50, 54, 6)
        case "L09.lantern.01":
            turn(b ? 180 : 0) {
                let arrow = poly(50, 4, 85, 33, 85, 90, 15, 90, 15, 33)
                fabric(arrow, .red)
                rivet(50, 74, 8)
                stroke(line(30, 42, 50, 25, 70, 42), .cream, 6)
            }
        default:
            let ticket = id == "L05.memory.03"
            if !ticket {
                tube(path { p in
                    p.m(42, 43)
                    p.c(4, 32, 42, -4, 68, 10)
                    p.q(79, 17, 52, 43)
                }, .leather, 6)
            }
            let card = ticket ? rect(15, 9, 70, 82, 4) : poly(17, 49, 36, 28, 64, 28, 83, 49, 83, 91, 17, 91)
            surface(card, ticket ? .red : .orange)
            if ticket {
                stitch(line(17, 65, 82, 65), .cream, 2)
            } else {
                tube(oval(50, 42, 8, 8), .brass, 4)
                fill(oval(50, 42, 5, 5), .ink)
            }
        }
    }
}
