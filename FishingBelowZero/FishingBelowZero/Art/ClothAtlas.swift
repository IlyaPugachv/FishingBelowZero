import CoreGraphics
import Foundation

extension FieldDrawing {
    func redChar() {
        mirror(id == "L12.night.04") {
            fish(perch: false)
        }
    }

    func scarletPerch() {
        fish(perch: true)
    }

    private func fish(perch: Bool) {
        shadow(52, 83, 47, 13)
        let tail = path { p in
            p.m(29, 48)
            p.q(19, 23, 3, 19)
            p.q(4, 39, 11, 55)
            p.q(4, 70, 2, 88)
            p.q(21, 82, 30, 60)
            p.closeSubpath()
        }
        giltFin(tail)
        for edge: CGFloat in [28, 38, 72, 81] {
            stroke(line(8, edge, 24, 55), .cream.fade(0.56), 1.4)
        }
        let dorsal = path { p in
            p.m(32, 36)
            if perch {
                p.l(28, 11)
                p.q(37, 17, 40, 4)
                p.q(47, 15, 54, 3)
                p.q(64, 10, 70, 29)
            } else {
                p.q(40, 22, 36, 7)
                p.q(54, 4, 63, 26)
            }
            p.closeSubpath()
        }
        giltFin(dorsal)
        giltFin(poly(33, 65, 27, 90, 43, 82, 48, 69))
        let body = path { p in
            p.m(19, 46)
            if perch {
                p.c(36, 12, 57, 8, 77, 21)
            } else {
                p.c(33, 34, 49, 9, 77, 23)
            }
            p.q(90, 29, 98, 46)
            p.c(97, 77, 71, 88, 52, 79)
            p.q(33, 73, 19, 62)
            p.q(22, 55, 19, 46)
            p.closeSubpath()
        }
        let back: Ink = perch ? 0x740838 : 0xA20739
        gradient(body, [back, 0xFF3B29, 0xFA122F, 0xFF8335, 0xFFE7AC])
        clipped(body) {
            let belly = path { p in
                p.m(19, 59)
                p.q(63, 88, 98, 46)
                p.l(100, 92)
                p.l(19, 92)
                p.closeSubpath()
            }
            gradient(belly, [0xFFA445, 0xFFF2C7, 0xFFB163])
            for row in 0..<4 {
                for column in 0..<6 {
                    let x = CGFloat(column * 8 + (row.isMultiple(of: 2) ? 20 : 24))
                    let y = CGFloat(row * 10 + 22)
                    let scale = path { p in
                        p.m(x + 4, y)
                        p.q(x - 3, y + 6, x + 3, y + 11)
                    }
                    stroke(scale, .berry.fade(0.48), 2)
                    stroke(scale, .cream.fade(0.58), 0.94)
                }
            }
            fishMarkings(perch: perch)
            stroke(path { p in
                p.m(33, 40)
                p.q(53, 14, 78, 28)
            }, .snow.fade(0.42), 2.4)
        }
        stroke(body, 0x700B28, 1.7)
        stroke(path { p in
            p.m(73, 29)
            p.q(62, 59, 77, 68)
        }, 0xAC1829, 2.9)
        stroke(path { p in
            p.m(73, 36)
            p.q(66, 59, 78, 66)
        }, 0xFFCC68, 1.6)
        giltFin(path { p in
            p.m(69, 61)
            p.q(53, 66, 50, 93)
            p.q(67, 91, 71, 68)
            p.closeSubpath()
        })
        gradient(oval(81, 41, 8.6, 14), [.cream, .yellow, .copper])
        stroke(oval(81, 41, 8.6, 14), .berry, 1.4)
        fill(oval(82, 41, 6.4, 10.7), .ink)
        fill(oval(84, 36, 2.5, 4), .snow)
        fill(oval(79, 45, 1.2, 1.9), .ice)
        stroke(path { p in
            p.m(86, 56)
            p.q(89, 65, 97, 50)
        }, .berry, 2)
    }

    private func giltFin(_ fin: CGPath) {
        gradient(fin, [0xFFCD35, 0xFA4D0A, 0xC70A32, 0xFF8F0D])
        stroke(fin, 0x932039, 3.2)
        stroke(fin, 0xFFDB58, 1.65)
    }

    private func fishMarkings(perch: Bool) {
        switch id {
        case "L03.night.06" where !b:
            for x: CGFloat in [33, 46, 59] {
                surface(oval(x, 46, 5, 8), .yellow)
            }
        case "L06.night.06":
            for index in 0..<(b ? 2 : 3) {
                let x = CGFloat(index * 13 + 34)
                let band = line(x - 3, 19, x + 1, 62)
                stroke(band, .berry, 8)
                stroke(band, .cream, 5.5)
            }
        case "L07.lantern.02":
            let stripe = b ? line(28, 46, 64, 46) : line(28, 54, 37, 36, 46, 56, 55, 34, 64, 51)
            stroke(stripe, .berry, 9)
            stroke(stripe, .yellow, 5.5)
        case "L09.night.04":
            let spot = oval(49, b ? 64 : 34, 7, 11.5)
            gradient(spot, [.cream, .yellow])
            stroke(spot, .berry, 2)
        case "L10.memory.03":
            place(b ? 50 : 23, 28, 22, 37) {
                let star = radial(50, 50, 49, 5, inner: 23)
                fill(star, .yellow)
                stroke(star, .berry, 6)
                stroke(star, .cream, 2.5)
            }
        default:
            if perch {
                for x: CGFloat in [33, 46, 59] {
                    fill(poly(x - 6, 15, x + 5, 15, x + 1, 66), 0x640C32)
                }
            } else {
                for x: CGFloat in [31, 40, 49, 58] {
                    fill(oval(x, 51 - (x - 31) * 0.43, 2.5, 4), .yellow)
                }
            }
        }
    }

    func hat() {
        shadow(53, 86, 47, 10)
        let earmuffs = id == "L12.day.04"
        let pom = id == "L10.day.04" || id == "L12.night.01"
        let tint: Ink = id == "L04.night.02" ? .green : (id == "L01.night.03" ? .navy : .berry)
        let top: CGFloat = pom ? 23 : 8
        let crown = path { p in
            p.m(12, 69)
            p.q(12, top, 48, top)
            p.q(84, top - 4, 88, 69)
            p.closeSubpath()
        }
        fabric(crown, tint)
        cableKnit(crown, tint)
        clipped(crown) {
            for i in 0..<7 {
                let x = CGFloat(i) * 11 + 16
                stroke(path { p in
                    p.m(50, top)
                    p.q(x, top + 8, x, 70)
                }, .ink.fade(0.35), 2)
            }
        }
        if pom && !b {
            let pile = radial(49, 17, 16, 13, inner: 13)
            surface(pile, .cream)
            stroke(arc(49, 17, 8, 170, 272), .snow, 3)
        }
        let edge: Ink = id == "L01.night.03" ? .cream : tint.bright
        surface(rect(8, 60, 84, 24, 7), edge)
        for i in 0..<12 {
            let x = 14 + CGFloat(i) * 6.5
            stroke(line(x, 64, x, 80), edge.dim.fade(0.64), 2)
        }
        if earmuffs {
            for side in [true, false] {
                mirror(side) {
                    let y: CGFloat = b ? 62 : 28
                    fabric(rect(5, y, 24, 34, 10), .leather)
                    stitch(rect(9, y + 5, 16, 24, 7))
                    rivet(16, 64, 4)
                }
            }
        }
    }

    func scarf() {
        shadow(51, 83, 46, 12)
        let pattern = id == "L04.day.03"
        let knotted = id == "L08.night.05"
        let striped = id == "L10.night.01"
        let color: Ink = striped ? .yellow : (pattern ? (b ? .orange : .pine) : .red)
        let wool = path { p in
            p.m(9, 79)
            p.q(5, 20, 32, 19)
            p.c(52, 16, 70, 27, 79, 10)
            p.l(93, 38)
            p.q(89, 49, 82, 50)
            p.l(88, 80)
            p.l(59, 84)
            p.l(55, 53)
            p.q(36, 43, 38, 81)
            p.closeSubpath()
        }
        fabric(wool, color)
        stroke(path { p in
            p.m(44, 49)
            p.q(70, 62, 83, 49)
        }, color.dim, 3)
        stitch(line(13, 74, 34, 76), .cream)
        stitch(line(63, 78, 84, 75), .cream)
        if id == "L01.night.06" && !b {
            for i in 0...4 {
                let x = CGFloat(i) * 6
                tube(line(11 + x, 81, 8 + x, 92), .cream, 4)
                tube(line(61 + x, 83, 65 + x, 94), .cream, 4)
            }
        } else if pattern {
            let motif = b ? line(22, 35, 75, 35) : line(25, 26, 48, 47, 75, 29)
            stroke(motif, .cream, 8)
        } else if knotted {
            let x: CGFloat = b ? 24 : 72
            fabric(oval(x, 61, 18, 15), .orange)
            tube(line(x - 9, 49, x + 7, 72), .rust, 8)
        } else if striped {
            clipped(wool) {
                for i in 0..<(b ? 2 : 3) {
                    let x = 25 + CGFloat(i) * 18
                    stroke(line(x, 20, x + 7, 53), .navy, 8)
                }
            }
        }
    }

    func blanket() {
        shadow()
        if id == "L12.memory.01" {
            let roll = rect(7, 17, 85, 65, 23)
            fabric(roll, .red)
            clipped(roll) {
                if b {
                    for x in [CGFloat(23), 48, 73] {
                        stroke(line(x - 8, 41, x + 7, 57), .snow, 5)
                        stroke(line(x - 8, 57, x + 7, 41), .snow, 5)
                    }
                } else {
                    for x in [CGFloat(1), 35, 68] {
                        stroke(line(x, 12, x + 30, 84), .snow, 10)
                    }
                }
            }
            surface(oval(81, 49, 14, 30), .berry)
            stroke(oval(82, 49, 8, 18), .cream, 3)
            return
        }
        fabric(rect(8, 56, 84, 29, 11), .navy)
        fabric(rect(7, 42, 84, 29, 9), .blue)
        let fold = rect(6, 17, 88, 42, 10)
        fabric(fold, id == "L09.night.01" ? .rust : .teal)
        stitch(line(13, 65, 85, 65))
        stitch(line(13, 78, 85, 78))
        switch id {
        case "L03.day.05":
            if !b { weave(fold, .cream, spacing: 15, crossed: false, diagonal: false, width: 7) }
        case "L04.memory.01":
            weave(fold, .cream, spacing: b ? 20 : 19, crossed: true, diagonal: !b, width: b ? 7 : 3)
        case "L07.memory.01":
            let y: CGFloat = b ? 63 : 10
            fabric(rect(10, y, 82, 22, 5), .yellow)
            for x in [CGFloat(19), 27, 74, 82] {
                stroke(line(x, y + 3, x, y + 19), .rust, 4)
            }
        case "L08.night.01":
            for i in 0..<(b ? 2 : 3) {
                let x = 27 + CGFloat(i) * 23
                stroke(line(x, 19, x, 56), .cream, 10)
            }
        case "L09.night.01":
            if b {
                stroke(line(33, 22, 67, 53), .cream, 10)
                stroke(line(33, 53, 67, 22), .cream, 10)
            } else {
                fabric(oval(50, 38, 19, 17), .cream)
                stitch(oval(50, 38, 15, 13), .leather)
            }
        default:
            stitch(rect(12, 23, 76, 30, 7))
        }
    }

    func cushion() {
        shadow(49, 83, 46, 13)
        let tied = id == "L09.day.04"
        if tied {
            mirror(b) {
                fabric(poly(68, 42, 96, 22, 90, 46, 96, 59, 73, 56), .copper)
                tube(line(79, 39, 80, 57), .brass, 6)
            }
        }
        let shape = path { p in
            p.m(16, 15)
            p.q(47, 6, 84, 15)
            p.q(77, 45, 85, 81)
            p.q(58, 93, 15, 81)
            p.q(23, 44, 16, 15)
        }
        fabric(shape, tied ? .teal : .brass)
        stitch(rect(23, 20, 54, 53, 7))
        for x in [CGFloat(31), 66] {
            for y in [CGFloat(31), 63] {
                fill(oval(x, y, 7, 4), .ink.fade(0.23))
                rivet(x, y, 2, .leather)
            }
        }
    }

    func boot() {
        shadow()
        mirror(id == "L03.lantern.01" && b) {
            let leather = path { p in
                p.m(82, 14)
                p.l(84, 66)
                p.l(92, 83)
                p.l(7, 83)
                p.c(3, 54, 24, 58, 36, 47)
                p.l(38, 14)
                p.closeSubpath()
            }
            surface(leather, .leather)
            surface(rect(34, 7, 52, 17, 6), .cream)
            fill(oval(60, 9, 21, 5), .bark)
            tube(line(10, 84, 89, 84), .dark, 12)
            for i in 0..<8 {
                fill(rect(12 + CGFloat(i) * 10, 85, 7, 8, 1), .ink)
            }
            leatherSeam(line(64, 25, 65, 53, 77, 68, 77, 77), shade: .leather)
            if id == "L11.day.06" {
                surface(rect(32, 32, 50, 15, 3), .dark)
                let end: CGFloat = b ? 79 : 29
                tube(line(54, 40, end, 28), .brass, 9)
                rivet(54, 40, 4)
            } else {
                for i in 0..<3 {
                    let y = 29 + CGFloat(i) * 10
                    tube(line(33, y, 53, y + 4), .brass, 4)
                }
            }
            if id == "L04.day.05" {
                let toe = b ? rect(12, 57, 26, 21, 1) : oval(25, 67, 13, 11)
                fabric(toe, .yellow)
            } else if id == "L05.night.06" {
                let heel = b ? rect(62, 52, 25, 26) : poly(61, 78, 85, 50, 87, 78)
                metal(heel, .steel)
            } else {
                stroke(line(12, 68, 27, 61), .cream.fade(0.6), 3)
            }
        }
    }

    func strap() {
        shadow(52, 84, 43, 11)
        let dual = id == "L03.night.05"
        let ribbon = id == "L09.day.02"
        let centers: [CGFloat] = dual ? (b ? [29] : [29, 70]) : [50]
        for x in centers {
            turn(ribbon ? 32 : 9, x, 50) {
                let r: CGFloat = dual ? 13 : 21
                let strip = rect(x - r, 7, 2 * r, 83, 5)
                fabric(strip, ribbon ? .teal : .leather)
                stitch(line(x - r + 4, 10, x - r + 4, 86))
                stitch(line(x + r - 4, 10, x + r - 4, 86))
                if id == "L12.lantern.02" {
                    for i in 0..<(b ? 2 : 3) {
                        let y = CGFloat(i) * 25 + 15
                        fill(rect(x - 8, y, 16, 16), .ink)
                        stroke(rect(x - 8, y, 16, 16), .brass, 4)
                    }
                } else if !ribbon {
                    tube(rect(x - r, 13, r * 2, 16, 3), .brass, 5)
                    rivet(x, 58)
                    rivet(x, 71)
                }
            }
        }
    }

    func flag() {
        let moving = id == "L03.night.04" || id == "L09.memory.01"
        let clippedTail = id == "L08.day.04"
        let tiedLow = id == "L12.lantern.01" && b
        let lift: CGFloat = tiedLow ? 41 : 8
        let pole: CGFloat = moving ? 50 : 14
        shadow(pole + 5, 92, 24, 6)
        tube(line(pole, 6, pole, 92), .wood, 6)
        rivet(pole, 6, 4)
        mirror(moving && !b) {
            let end: CGFloat = moving ? 95 : 92
            let trail = id == "L03.night.04"
            let rise: CGFloat = trail ? (b ? 14 : -8) : 0
            let field = path { p in
                p.m(pole + 2, lift)
                p.c(pole + 18, lift - 6, end - 17, lift + 13 + rise, end, lift + 4 + rise)
                if clippedTail {
                    p.l(end - 18, lift + 13)
                    p.l(end, lift + 21)
                    if !b { p.l(end - 18, lift + 30) }
                }
                p.l(end, lift + 39 + rise)
                p.q(end - 21, lift + 47 + rise, pole + 2, lift + 35)
                p.closeSubpath()
            }
            let cloth: Ink = id == "L02.day.01" ? .yellow : (trail ? .berry : .orange)
            fabric(field, cloth)
            if trail {
                clipped(field) {
                    stroke(line(pole + 1, lift + 18, end, lift + 24 + rise), .cream, 5)
                }
            }
            stitch(line(pole + 8, lift + 2, pole + 8, lift + 33))
            stroke(line(pole + 16, lift + 8, pole + 21, lift + 32), .snow.fade(0.35), 4)
        }
        snowCrest(pole - 9, 91, 24)
    }

    func pennant() {
        let flying = id == "L02.lantern.03"
        let vertical = id == "L06.memory.03"
        shadow()
        if vertical {
            turn(b ? 180 : 0) {
                let cloth = poly(19, 8, 50, 33, 81, 8, 73, 82, 27, 82)
                fabric(cloth, .berry)
                stroke(line(27, 60, 74, 60), .cream, 7)
                tube(line(14, 83, 86, 83), .wood, 6)
                rivet(30, 78)
                rivet(70, 78)
            }
        } else {
            let x: CGFloat = flying ? 50 : 13
            tube(line(x, 6, x, 88), .steel, 6)
            mirror(flying && b) {
                let shape = flying || !b ? poly(x + 2, 9, 95, 36, x + 2, 65) : poly(15, 9, 94, 26, 63, 37, 94, 49, 15, 65)
                fabric(shape, .red)
                stroke(line(x + 11, 19, x + 11, 54), .cream, 6)
                stitch(line(x + 4, 10, x + 4, 61))
            }
        }
    }

    func patch() {
        shadow(53, 78, 42, 17)
        if id == "L09.memory.03" {
            fabric(poly(50, 5, 94, 48, 50, 94, 5, 48), .navy)
            stitch(poly(50, 13, 85, 48, 50, 85, 13, 48))
            return
        }
        fabric(oval(50, 49, 43, 42), .navy)
        stitch(oval(50, 49, 38, 37), .cream, 2.5)
        if id == "L02.memory.02" && b {
            snowflake(50, 49, 27)
        } else if id == "L07.memory.02" && !b {
            fill(poly(20, 67, 40, 26, 52, 48, 63, 31, 81, 67), .ice)
            stroke(line(28, 54, 41, 46, 49, 53, 61, 46, 74, 53), .blue, 3)
        } else {
            spruce()
        }
    }

    private func snowflake(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        for i in 0..<6 {
            turn(CGFloat(i) * 60, x, y) {
                stroke(line(x, y, x, y - r), .snow, 4)
                stroke(line(x - 7, y - r * 0.8, x, y - r * 0.5, x + 7, y - r * 0.8), .snow, 3.5)
            }
        }
    }

    private func spruce() {
        fill(rect(46, 56, 8, 20, 1), .cream)
        fill(poly(50, 21, 65, 41, 58, 41, 71, 53, 62, 53, 76, 65, 24, 65, 38, 53, 29, 53, 42, 41, 35, 41), .snow)
    }

    func pouch() {
        shadow()
        let pocket = id == "L02.day.02"
        if pocket {
            let base = b ? oval(50, 50, 42, 41) : rect(10, 10, 80, 80, 3)
            fabric(base, .rust)
            let flap = b ? path { p in
                p.m(9, 42)
                p.q(50, -22, 91, 42)
                p.q(50, 84, 9, 42)
            } : rect(8, 10, 84, 39, 3)
            fabric(flap, .copper)
            stitch(flap)
            rivet(50, b ? 55 : 42, 6)
        } else {
            let base = path { p in
                p.m(21, 10)
                p.q(50, 16, 78, 10)
                p.l(68, 24)
                p.c(92, 43, 96, 91, 76, 89)
                p.l(24, 89)
                p.c(6, 90, 7, 42, 32, 24)
                p.closeSubpath()
            }
            fabric(base, .berry)
            tube(line(29, 24, 71, 24), .brass, 6)
            tube(line(69, 24, 89, 39), .brass, 4)
            if id == "L06.night.04" {
                if b { place(0, 14, 100, 86) { spruce() } }
                else { snowflake(50, 58, 23) }
            }
        }
    }

    func sock() {
        shadow(49, 87, 47, 10)
        let wool = path { p in
            p.m(42, 9)
            p.l(89, 9)
            p.l(88, 63)
            p.q(89, 84, 60, 85)
            p.l(24, 92)
            p.c(2, 93, -3, 70, 25, 62)
            p.l(42, 54)
            p.closeSubpath()
        }
        fabric(wool, .blue)
        cableKnit(wool, .blue)
        let heel = poly(56, 52, 88, 49, 87, 70, 77, 80, 60, 84)
        surface(heel, .red)
        if b {
            clipped(heel) { checks(.cream, 8) }
        } else {
            weave(heel, .cream, spacing: 13, crossed: false, width: 5)
        }
        fabric(rect(39, 5, 52, 15, 4), .cream)
        stitch(line(25, 64, 34, 88), .cream, 2)
    }

    func towel() {
        shadow(52, 87, 41, 10)
        fabric(rect(17, 15, 71, 74, 6), .steel)
        let face = rect(11, 8, 72, 75, 4)
        fabric(face, .cream)
        stitch(rect(15, 12, 64, 67, 3), .bark)
        if id == "L10.memory.02" && b {
            weave(face, .navy, spacing: 20, crossed: true, width: 5)
        } else {
            let rows = id == "L07.night.06" && !b ? 3 : 2
            for i in 0..<rows {
                let y = 71 - CGFloat(i) * 14
                stroke(line(12, y, 81, y), .navy, 7)
            }
        }
        for i in 0..<11 {
            let x = 14 + CGFloat(i) * 6
            stroke(line(x, 83, x - 1, 91), .copper, 2)
        }
    }

    func pack() {
        shadow()
        let open = id == "L03.memory.01" && !b
        let string = id == "L08.night.04"
        let pocket = id == "L11.day.05"
        tube(oval(51, 22, 16, 14), .leather, 6)
        fabric(rect(17, 20, 63, 70, 17), .pine)
        fabric(rect(7, 50, 18, 33, 6), .leather)
        fabric(rect(72, 50, 20, 33, 6), .leather)
        stitch(rect(26, 51, 43, 30, 7))
        for x in [CGFloat(31), 60] {
            surface(rect(x, 43, 7, 43, 3), .leather)
            metal(rect(x - 2, 60, 11, 10, 2), .brass)
        }
        if open || (string && !b) {
            if open {
                fabric(rect(17, 4, 64, 24, 8), .green)
                stitch(rect(21, 8, 54, 14, 3))
            }
            surface(oval(49, 31, 31, 14), .ink)
            stroke(oval(49, 31, 31, 14), .copper, 4)
        } else if string {
            surface(rect(24, 15, 51, 23, 8), .green)
            tube(oval(38, 25, 12, 9), .cream, 5)
            tube(oval(62, 25, 12, 9), .cream, 5)
            stroke(line(39, 45, 50, 26, 62, 46), .cream, 4)
        } else {
            fabric(rect(15, 16, 67, 34, 10), .green)
            stitch(rect(20, 20, 57, 25, 8))
            if id == "L09.day.01" {
                let port = b ? rect(32, 17, 34, 31, 1) : oval(49, 32, 17, 16)
                surface(port, .navy)
                stroke(port, .yellow, 4)
                stroke(line(40, 30, 48, 23), .ice, 3)
            } else {
                rivet(49, 41, 4)
            }
        }
        if pocket {
            if b {
                fabric(rect(66, 42, 28, 23, 4), .copper)
                rivet(81, 59, 4)
            } else {
                fill(oval(81, 51, 14, 9), .ink)
                tube(line(70, 38, 92, 38), .copper, 10)
            }
        }
    }

    func seat() {
        shadow()
        let cover = poly(8, 20, 87, 13, 94, 78, 13, 87)
        fabric(cover, b ? .blue : .red)
        stitch(poly(15, 26, 81, 20, 87, 71, 19, 79), .cream, 2)
        if b {
            stroke(line(27, 60, 49, 36, 74, 57), .cream, 10)
        } else {
            fill(radial(50, 49, 25, 5, inner: 11), .cream)
        }
        rivet(16, 26)
        rivet(85, 71)
    }
}
