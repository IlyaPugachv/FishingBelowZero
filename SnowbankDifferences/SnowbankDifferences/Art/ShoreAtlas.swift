import CoreGraphics
import Foundation

extension FieldDrawing {
    func pineCone() {
        let charred = id == "L07.lantern.03"
        let bark: Ink = charred ? .dark : .rust
        shadow(57, 78, 40, 16)
        turn(-21) {
            surface(oval(50, 49, 31, 41), bark.dim)
            tube(line(46, 83, 39, 93), .wood, 7)
            for row in 0..<6 {
                let n = [2, 3, 4, 5, 4, 3][row]
                let y = 16 + CGFloat(row) * 11.5
                for i in 0..<n {
                    let center = CGFloat(n - 1) / 2
                    let x = 50 + (CGFloat(i) - center) * 14
                    let scale = path { p in
                        p.m(x - 9, y)
                        p.q(x, y - 10, x + 9, y)
                        p.q(x + 10, y + 9, x, y + 14)
                        p.q(x - 8, y + 10, x - 9, y)
                    }
                    surface(scale, bark, edge: 1.2)
                    stroke(line(x - 5, y, x, y - 3, x + 4, y - 1), charred ? .steel : .orange, 1.8)
                }
            }
            snowCrest(30, 20, 25)
        }
    }

    private func splitStem(_ pale: Bool) {
        let shade: Ink = pale ? .snow : .wood
        let stem = path { p in
            p.m(46, 90)
            p.q(51, 72, 43, 53)
            p.q(35, 29, 17, 15)
        }
        let fork = path { p in
            p.m(45, 54)
            p.q(66, 41, 81, 11)
        }
        tube(stem, shade, 12)
        tube(fork, shade, 10)
        tube(line(37, 39, 41, 12), shade, 6)
        tube(line(66, 33, 85, 29), shade, 5)
        for i in 0..<4 {
            let y = 58 + CGFloat(i) * 7
            stroke(line(42, y, 48, y - 2), pale ? .ink : .bark, 3)
        }
        fill(oval(46, 90, 6, 4), .cream)
        stroke(oval(46, 90, 6, 4), .bark, 1.5)
        fill(oval(65, 33, 4, 5), .bark)
    }

    func twig() {
        shadow(51, 84, 37, 10)
        switch id {
        case "L06.day.06":
            for i in 0..<(b ? 3 : 2) {
                place(2 + CGFloat(i) * 32, 6, 32, 91) { splitStem(false) }
            }
        case "L04.lantern.03":
            turn(b ? 180 : 0) { splitStem(false) }
        case "L10.day.06":
            let willow = path { p in
                p.m(23, 88)
                p.c(71, 66, 45, 40, 76, 11)
            }
            tube(willow, .wood, 9)
            tube(line(49, 66, 36, 36), .bark, 5)
            surface(oval(35, 31, 7, 11), .cream)
            surface(oval(75, 13, 6, 10), .cream)
        default:
            splitStem(id == "L08.day.01")
        }
    }

    func reed() {
        shadow(51, 91, 37, 8)
        let twin = id == "L12.night.06"
        let main: CGFloat = twin ? 35 : 52
        let blade = path { p in
            p.m(main, 90)
            p.q(main - 24, 73, 8, 41)
            p.q(main - 3, 62, main, 90)
        }
        surface(blade, .brass)
        let second = path { p in
            p.m(main, 90)
            p.q(58, 60, 94, 37)
            p.q(77, 62, main, 90)
        }
        surface(second, .copper)
        tube(line(main, 90, main - 7, 7), .wood, 5)
        reedHead(main - 5, 25)
        if twin && !b {
            tube(line(main, 90, 75, 15), .wood, 5)
            turn(18, 68, 32) { reedHead(68, 32) }
        }
        snowCrest(main - 19, 92, 48)
    }

    private func reedHead(_ x: CGFloat, _ y: CGFloat) {
        let head = rect(x - 11, y - 18, 22, 38, 11)
        gradient(head, [.bark, .wood, .copper, .leather, .bark], horizontal: true)
        stroke(head, .bark, 1.8)
        stitch(line(x - 4, y - 13, x - 4, y + 11), .cream, 2)
    }

    func stone() {
        shadow(53, 78, 46, 17)
        let heart = id == "L08.day.06" && !b
        let rock = heart ? path { p in
            p.m(50, 89)
            p.c(45, 80, 5, 61, 6, 33)
            p.c(7, 7, 36, 4, 50, 26)
            p.c(70, 1, 96, 13, 94, 37)
            p.q(94, 61, 50, 89)
        } : oval(50, 51, 32, 43)
        surface(rock, .steel)
        clipped(rock) {
            fill(poly(1, 43, 40, 47, 74, 25, 99, 14, 88, 7, 19, 3), .ice.fade(0.35))
            stroke(path { p in
                p.m(4, 60)
                p.c(42, 48, 51, 68, 91, 44)
            }, .cream.fade(0.64), 4)
            for i in 0..<8 {
                let x = 29 + CGFloat((i * 13) % 46)
                let y = 23 + CGFloat((i * 23) % 52)
                fill(oval(x, y, 2, 1), .navy.fade(0.47))
            }
        }
    }

    private func impression(_ shape: CGPath) {
        fill(shape, .ice)
        group {
            c.translateBy(x: 1, y: 3)
            stroke(shape, .snow, 4)
        }
        gradient(shape, [.navy, .steel, .ice])
        stroke(shape, Ink.navy.fade(0.55), 2)
    }

    private func bootTrack(heelOnly: Bool) {
        if !heelOnly {
            let toe = path { p in
                p.m(25, 48)
                p.c(11, -9, 86, -11, 76, 45)
                p.l(68, 56)
                p.l(32, 56)
                p.closeSubpath()
            }
            impression(toe)
            for i in 0..<3 {
                let y = 17 + CGFloat(i) * 12
                stroke(line(29, y, 48, y + 8, 70, y), .navy, 4)
            }
        }
        let heel = heelOnly ? rect(17, 16, 66, 68, 16) : rect(30, 63, 40, 28, 8)
        impression(heel)
        let frame = heel.boundingBoxOfPath
        for i in 1...3 {
            let x = frame.minX + CGFloat(i) * frame.width / 4
            stroke(line(x, frame.minY + 6, x, frame.maxY - 5), .navy, heelOnly ? 8 : 4)
        }
    }

    func footprint() {
        if id == "L07.day.03" {
            for i in 0..<(b ? 2 : 3) {
                place(1 + CGFloat(i) * 31, i.isMultiple(of: 2) ? 6 : 41, 35, 52) {
                    turn(13) { bootTrack(heelOnly: false) }
                }
            }
        } else {
            turn(-13) { bootTrack(heelOnly: id == "L12.day.01") }
        }
    }

    func snowball() {
        shadow(54, 81, 46, 17)
        let clump = id == "L04.night.05"
        let outline = clump ? path { p in
            p.m(7, 61)
            p.q(8, 30, 29, 31)
            p.q(49, 0, 68, 25)
            p.q(89, 24, 90, 52)
            p.q(99, 80, 73, 85)
            p.q(20, 98, 7, 61)
        } : oval(50, 50, 40, 40)
        gradient(outline, [.snow, .ice, 0x8AB6D5, .steel])
        stroke(outline, .steel, 1.8)
        clipped(outline) {
            fill(oval(36, 33, 29, 28), .snow.fade(0.58))
            fill(poly(32, 60, 70, 43, 69, 60, 40, 74), .snow.fade(0.32))
            for i in 0...13 {
                let x = 18 + CGFloat((i * 21) % 61)
                let y = 18 + CGFloat((i * 37) % 58)
                fill(oval(x, y, 2.4, 1.7), .snow.fade(0.9))
            }
        }
    }

    private func logEnd(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ h: CGFloat) {
        surface(oval(x, y, r, h), .brass)
        for i in 1...3 {
            let factor = CGFloat(i) * 0.25
            stroke(oval(x + 1, y, r * factor, h * factor), .bark.fade(0.66), 1.5)
        }
        stroke(line(x, y, x + r * 0.75, y + h * 0.49), .bark, 2)
    }

    func logPile() {
        shadow()
        if id == "L04.night.01" {
            for x in [CGFloat(12), 72] {
                wood(rect(x, 41, 18, 45, 5))
                logEnd(x + 9, 82, 10, 8)
            }
            let count = b ? 2 : 3
            let depth = 46 / CGFloat(count)
            for i in 0..<count {
                let y = 14 + CGFloat(i) * depth
                wood(rect(5, y, 90, depth - 1, 3), .wood)
                rivet(19, y + depth / 2, 2, .steel)
                rivet(82, y + depth / 2, 2, .steel)
            }
        } else {
            turn(-18) {
                wood(rect(8, 20, 85, 59, 16), .bark)
                logEnd(79, 49, 15, 29)
                snowCrest(15, 24, 54)
                wood(poly(33, 29, 24, 10, 36, 9, 43, 28), .wood)
            }
        }
    }

    private func cutStump(_ mark: Bool) {
        let trunk = path { p in
            p.m(18, 21)
            p.l(83, 21)
            p.q(77, 68, 95, 78)
            p.l(78, 89)
            p.l(55, 81)
            p.l(29, 92)
            p.l(5, 81)
            p.q(21, 64, 18, 21)
        }
        wood(trunk, .wood)
        for i in 0..<6 {
            let x = 22 + CGFloat(i) * 11
            stroke(line(x, 33, x + 3, 62, x - 3, 77), .bark, 3)
        }
        logEnd(50, 26, 34, 20)
        if mark {
            if b {
                stroke(oval(50, 26, 21, 13), .ink, 6)
            } else {
                stroke(line(31, 15, 69, 37), .ink, 6)
                stroke(line(69, 15, 31, 37), .ink, 6)
            }
        }
        snowCrest(9, 79, 33)
    }

    func stump() {
        shadow()
        if id == "L04.lantern.01" {
            place(0, 19, 52, 77) { cutStump(false) }
            if !b { place(48, 2, 52, 84) { cutStump(false) } }
        } else {
            cutStump(id == "L08.lantern.01")
        }
    }

    func icehole() {
        let ice = oval(50, 55, 47, 33)
        gradient(ice, [.snow, .ice, .steel, .ice])
        stroke(ice, .snow.fade(0.8), 3)
        let water = oval(50, 52, 41, 28)
        gradient(water, [0x476483, 0x102C48, 0x15344E, 0x21818E])
        stroke(water, .navy, 2)
        clipped(water) {
            let wall = path { p in
                p.m(4, 62)
                p.c(15, 34, 70, 29, 95, 55)
                p.l(93, 10)
                p.l(2, 8)
                p.closeSubpath()
            }
            gradient(wall, [.ice, .blue, .navy])
            for i in 0...7 {
                let x = CGFloat(i) * 10 + 16
                stroke(line(x, 23, x + 2, 37 + CGFloat(i % 3) * 4), .ice.fade(0.25), 3)
            }
            stroke(oval(47, 61, 19, 6), .ice.fade(0.36), 1.5)
            stroke(line(51, 51, 69, 51), .ice.fade(0.69), 1.6)
            stroke(line(33, 71, 49, 71), .snow.fade(0.45), 2)
        }
        snowCrest(17, 29, 29)
        snowCrest(44, 86, 37)
    }

    func iceblock() {
        shadow()
        let cut = id == "L11.lantern.01"
        let slab = path { p in
            p.m(7, 26)
            p.l(20, 12)
            p.l(35, 12)
            if cut {
                if b { p.c(33, 58, 67, 58, 67, 12) }
                else { p.l(50, 43) }
            }
            p.l(68, 12)
            p.l(85, 13)
            p.l(94, 35)
            p.l(90, 78)
            p.l(70, 90)
            p.l(10, 79)
            p.closeSubpath()
        }
        gradient(slab, [.ice, 0x6CBEE5, .blue, .navy])
        stroke(slab, .steel, 2)
        clipped(slab) {
            fill(poly(4, 29, 81, 49, 89, 5, 6, 5), .snow.fade(0.62))
            fill(poly(74, 40, 97, 21, 89, 89, 70, 94), .navy.fade(0.61))
            fill(poly(15, 40, 32, 43, 36, 81, 17, 72), .ice.fade(0.36))
            stroke(line(15, 39, 63, 56, 70, 83), .snow.fade(0.75), 2)
            stroke(line(44, 80, 49, 61, 65, 54), .ice, 1.8)
        }
        snowCrest(16, 81, 27)
    }

    private func pineBough(_ radians: CGFloat, _ x: CGFloat, _ y: CGFloat, _ h: CGFloat) {
        turn(radians, x, y) {
            tube(line(x, y, x, y - h), .wood, 5)
            for i in 0..<7 {
                let dy = CGFloat(i) * h / 8
                let s = 17 - CGFloat(i)
                let hue: Ink = i.isMultiple(of: 2) ? .pine : .green
                stroke(line(x, y - dy, x - s, y - dy - 14), hue, 4.5)
                stroke(line(x, y - dy, x + s, y - dy - 14), hue, 4.5)
            }
        }
    }

    func sprig() {
        shadow(48, 85, 34, 11)
        tube(line(50, 91, 50, 65), .wood, 8)
        if id == "L07.day.06" {
            pineBough(b ? 24 : -24, 50, 76, 65)
        } else if b && id == "L12.day.06" {
            tube(line(50, 70, 34, 51), .bark, 5)
            pineBough(38, 34, 55, 49)
        } else if b && id == "L04.day.01" {
            pineBough(0, 50, 76, 63)
        } else {
            let angle: CGFloat = id == "L04.day.01" ? 33 : 25
            pineBough(-angle, 50, 75, 62)
            pineBough(angle, 50, 75, 62)
        }
    }

    func feather() {
        let dark = id == "L11.memory.03"
        let right = id == "L08.day.05" || id == "L06.lantern.01"
        let color: Ink = dark ? .dark : .cream
        shadow(52, 70, 43, 14)
        mirror(right && b) {
            turn(right ? 10 : -20) {
                let vane = path { p in
                    p.m(21, 72)
                    p.c(12, 41, 44, 9, 90, 14)
                    p.q(89, 42, 63, 60)
                    p.l(54, 60)
                    p.l(58, 64)
                    p.q(34, 75, 21, 72)
                }
                surface(vane, color)
                clipped(vane) {
                    for i in 0..<9 {
                        let x = 12 + CGFloat(i) * 7
                        let y = 80 - CGFloat(i) * 6
                        stroke(line(x - 5, y - 27, x, y, x + 27, y - 4), .steel.fade(0.66), 1.7)
                    }
                    if id == "L04.lantern.02" {
                        fill(poly(59, 4, 96, 4, 93, 54, 66, 42), .dark)
                    }
                }
                tube(line(10, 86, 72, 29), .steel, 3.5)
            }
        }
    }

    func shell() {
        shadow()
        let shape = path { p in
            p.m(34, 88)
            p.c(4, 58, 3, 11, 35, 11)
            if b {
                p.q(51, 4, 67, 11)
            } else {
                p.q(44, 12, 50, 35)
                p.q(55, 11, 67, 11)
            }
            p.c(98, 11, 95, 58, 66, 88)
            p.closeSubpath()
        }
        surface(shape, .brass)
        clipped(shape) {
            for i in 0...8 {
                let x = 6 + CGFloat(i) * 11
                stroke(line(50, 87, x, 12), .cream, 3)
            }
        }
        metal(oval(50, 84, 18, 6), .copper)
    }

    private func leafBlade(_ color: Ink) {
        let shape = path { p in
            p.m(49, 79)
            p.c(9, 76, 5, 33, 50, 6)
            p.c(94, 36, 92, 72, 49, 79)
        }
        surface(shape, color)
        stroke(line(49, 93, 50, 14), .wood, 4)
        for i in 0..<4 {
            let x = 16 + CGFloat(i) * 3
            let y = 68 - CGFloat(i) * 11
            stroke(line(x + 7, y - 14, 50, y, 93 - x, y - 14), .cream.fade(0.8), 2)
        }
    }

    func leaf() {
        shadow(51, 80, 40, 12)
        if id == "L06.lantern.03" {
            place(0, 14, 55, 81) { leafBlade(.orange) }
            if !b { place(43, 0, 56, 83) { leafBlade(.brass) } }
        } else {
            turn(-28) { leafBlade(id == "L09.night.06" ? .red : .yellow) }
        }
    }

    private func paw() {
        impression(oval(50, 66, 28, 19))
        for i in 0..<4 {
            let y: CGFloat = i == 0 || i == 3 ? 36 : 22
            impression(oval(14 + CGFloat(i) * 24, y, 10, 13))
        }
    }

    func track() {
        if id == "L12.lantern.03" {
            mirror(b) {
                place(55, 66, 37, 33) { paw() }
                place(40, 34, 37, 33) { turn(-20) { paw() } }
                place(4, 6, 37, 33) { turn(-35) { paw() } }
            }
        } else {
            turn(11) { paw() }
        }
    }

    func driftwood() {
        shadow(51, 80, 43, 13)
        mirror(id == "L08.memory.01" && b) {
            let root = path { p in
                p.m(7, 63)
                p.q(19, 22, 32, 44)
                p.q(74, 60, 79, 11)
                p.q(98, 20, 86, 49)
                p.l(97, 47)
                p.q(89, 65, 76, 64)
                p.q(51, 90, 13, 81)
                p.closeSubpath()
            }
            wood(root, .brass)
            stroke(path { p in
                p.m(23, 62)
                p.q(61, 72, 84, 35)
            }, .cream, 4)
            logEnd(19, 65, 13, 21)
            stroke(line(36, 51, 28, 33), .wood, 6)
        }
    }
}
