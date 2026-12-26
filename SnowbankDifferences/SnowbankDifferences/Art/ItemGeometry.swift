import CoreGraphics
import Foundation

enum ItemGeometry {
    static func artwork(_ item: String, id: String?, in box: CGRect) -> CGRect {
        guard box.width > 0, box.height > 0 else { return box }
        let limits = proportions(of: item, id: id)
        let ratio = box.width / box.height
        if ratio > limits.upperBound {
            let width = box.height * limits.upperBound
            return CGRect(
                x: box.midX - width / 2,
                y: box.minY,
                width: width,
                height: box.height
            )
        }
        if ratio < limits.lowerBound {
            let height = box.width / limits.lowerBound
            let bias: CGFloat = restsUpright(item) ? 0.8 : 0.5
            return CGRect(
                x: box.minX,
                y: box.minY + (box.height - height) * bias,
                width: box.width,
                height: height
            )
        }
        return box
    }

    private static func restsUpright(_ item: String) -> Bool {
        switch item {
        case "bucket", "thermos", "mug", "lantern", "stool", "kettle",
             "flask", "post", "boot", "pack", "flag", "reed", "stump":
            return true
        default:
            return false
        }
    }

    private static func proportions(of item: String, id: String?) -> ClosedRange<CGFloat> {
        switch item {
        case "compass", "reel":
            return 0.98...1.02
        case "snowball":
            return 0.93...1.11
        case "ring", "patch", "rope":
            return 0.84...1.28
        case "crate", "tackle", "sled":
            return 1.0...1.65
        case "icehole":
            return 1.05...1.62
        case "thermos":
            return 0.66...0.98
        case "kettle", "bag", "mug", "lunchbox":
            return 0.9...1.36
        case "bucket", "lantern", "flask":
            return 0.73...1.08
        case "stool", "boot", "glove", "hat":
            return 0.78...1.18
        case "mitten", "sock", "cone", "post":
            return 0.65...1.05
        case "carabiner":
            if id == "L09.night.05" || id == "L10.lantern.03" { return 1.0...1.65 }
            return 0.64...1.14
        case "peg", "reed", "twig":
            return 0.4...1.05
        case "float":
            return id == "L05.day.06" ? 1.0...1.68 : 0.68...1.03
        case "footprint", "track":
            if id == "L07.day.03" { return 0.9...1.55 }
            return 0.6...1.12
        case "rod", "driftwood", "log":
            return 0.85...1.58
        case "spoon", "shovel", "strap", "scoop":
            return 0.56...1.2
        default:
            return 0.68...1.43
        }
    }

    static func detail(for id: String, in box: CGRect) -> CGRect {
        regions(for: id, in: box).reduce(CGRect.null) { $0.union($1) }
    }

    static func regions(for id: String, in box: CGRect) -> [CGRect] {
        func area(_ item: String, _ left: CGFloat, _ top: CGFloat, _ right: CGFloat, _ bottom: CGFloat) -> CGRect {
            let frame = artwork(item, id: id, in: box)
            return CGRect(
                x: frame.minX + frame.width * left / 100,
                y: frame.minY + frame.height * top / 100,
                width: frame.width * (right - left) / 100,
                height: frame.height * (bottom - top) / 100
            )
        }

        switch id {
        case "L01.day.01":
            return [area("mitten", 9, 2, 94, 96)]
        case "L01.day.02":
            return [area("crate", 21, 45, 63, 85)]
        case "L01.day.03":
            return [area("thermos", 19, 21, 81, 86)]
        case "L01.day.04":
            return [area("float", 13, 6, 87, 94)]
        case "L01.day.05":
            return [area("footprint", 12, 3, 87, 95)]
        case "L01.day.06":
            return [area("mug", 1, 24, 28, 73), area("mug", 72, 24, 99, 73)]
        case "L01.night.01":
            return [area("thermos", 19, 55, 81, 74)]
        case "L01.night.02":
            return [area("box", 5, 2, 95, 83)]
        case "L01.night.03":
            return [area("hat", 6, 6, 94, 90)]
        case "L01.night.04":
            return [area("reel", 35, 1, 65, 99)]
        case "L01.night.05":
            return [area("bag", 9, 4, 91, 77)]
        case "L01.night.06":
            return [area("scarf", 4, 72, 41, 96), area("scarf", 56, 72, 93, 98)]
        case "L01.lantern.01":
            return [area("ring", 67, 13, 98, 85)]
        case "L01.lantern.02":
            return [area("buckle", 26, 5, 75, 94)]
        case "L01.lantern.03":
            return [area("tag", 12, 2, 87, 94)]
        case "L01.memory.01":
            return [area("spoon", 1, 21, 99, 79)]
        case "L01.memory.02":
            return [area("lunchbox", 2, 1, 98, 76)]
        case "L01.memory.03":
            return [area("sock", 49, 43, 93, 89)]
        case "L02.day.01":
            return [area("flag", 7, 2, 96, 96)]
        case "L02.day.02":
            return [area("pouch", 5, 5, 95, 95)]
        case "L02.day.03":
            return [area("stool", 2, 8, 96, 46)]
        case "L02.day.04":
            return [area("bucket", 8, 1, 92, 80)]
        case "L02.day.05":
            return [area("snowball", 7, 7, 94, 94)]
        case "L02.day.06":
            return [area("thermos", 18, 41, 82, 64)]
        case "L02.night.01":
            return [area("lantern", 6, 12, 94, 41)]
        case "L02.night.02":
            return [area("cushion", 10, 8, 89, 91)]
        case "L02.night.03":
            return [area("rope", 49, 3, 99, 58)]
        case "L02.night.04":
            return [area("mug", 1, 24, 28, 73), area("mug", 72, 24, 99, 73)]
        case "L02.night.05":
            return [area("track", 1, 4, 99, 93)]
        case "L02.night.06":
            return [area("bag", 55, 30, 85, 76)]
        case "L02.lantern.01":
            return [area("lantern", 54, 32, 77, 57)]
        case "L02.lantern.02":
            return [area("peg", 1, 3, 95, 44)]
        case "L02.lantern.03":
            return [area("pennant", 1, 6, 99, 69)]
        case "L02.memory.01":
            return [area("sled", 16, 6, 56, 53), area("sled", 61, 35, 99, 82)]
        case "L02.memory.02":
            return [area("patch", 20, 17, 81, 81)]
        case "L02.memory.03":
            return [area("bell", 5, 2, 95, 97)]
        case "L03.day.01":
            return [area("sled", 13, 9, 78, 55)]
        case "L03.day.02":
            return [area("rope", 1, 2, 99, 99)]
        case "L03.day.03":
            return [area("buckle", 0, 1, 100, 98)]
        case "L03.day.04":
            return [area("tackle", 39, 26, 61, 66)]
        case "L03.day.05":
            return [area("blanket", 4, 14, 95, 61)]
        case "L03.day.06":
            return [area("twig", 9, 4, 92, 96)]
        case "L03.night.01":
            return [area("bucket", 21, 1, 79, 25)]
        case "L03.night.02":
            return [area("lid", 2, 20, 98, 91)]
        case "L03.night.03":
            return [area("sled", 20, 43, 65, 78)]
        case "L03.night.04":
            return [area("flag", 0, 0, 100, 66)]
        case "L03.night.05":
            return [area("strap", 52, 1, 94, 97)]
        case "L03.night.06":
            return [area("glove", 23, 31, 89, 83)]
        case "L03.lantern.01":
            return [area("boot", 0, 1, 100, 98)]
        case "L03.lantern.02":
            return [area("compass", 1, 1, 99, 99)]
        case "L03.lantern.03":
            return [area("hook", 12, 0, 94, 99)]
        case "L03.memory.01":
            return [area("pack", 10, 1, 86, 55)]
        case "L03.memory.02":
            return [area("carabiner", 28, 17, 99, 99)]
        case "L03.memory.03":
            return [area("tag", 7, 3, 93, 93)]
        case "L04.day.01":
            return [area("sprig", 1, 5, 99, 82)]
        case "L04.day.02":
            return [area("cone", 7, 0, 95, 95)]
        case "L04.day.03":
            return [area("scarf", 4, 6, 97, 90)]
        case "L04.day.04":
            return [area("thermos", 20, 0, 80, 27)]
        case "L04.day.05":
            return [area("boot", 8, 52, 42, 82)]
        case "L04.day.06":
            return [area("iceblock", 4, 8, 98, 94)]
        case "L04.night.01":
            return [area("log", 2, 11, 98, 63)]
        case "L04.night.02":
            return [area("hat", 6, 5, 94, 91)]
        case "L04.night.03":
            return [area("bag", 2, 23, 98, 93)]
        case "L04.night.04":
            return [area("kettle", 0, 17, 33, 79), area("kettle", 67, 17, 100, 79)]
        case "L04.night.05":
            return [area("snowball", 3, 10, 97, 96)]
        case "L04.night.06":
            return [area("spoon", 25, 0, 98, 61)]
        case "L04.lantern.01":
            return [area("stump", 50, 4, 99, 81)]
        case "L04.lantern.02":
            return [area("feather", 6, 2, 94, 95)]
        case "L04.lantern.03":
            return [area("twig", 8, 3, 92, 97)]
        case "L04.memory.01":
            return [area("blanket", 3, 14, 97, 62)]
        case "L04.memory.02":
            return [area("lunchbox", 2, 1, 98, 76)]
        case "L04.memory.03":
            return [area("hook", 62, 7, 96, 95)]
        case "L05.day.01":
            return [area("post", 17, 21, 83, 80)]
        case "L05.day.02":
            return [area("post", 15, 0, 85, 38)]
        case "L05.day.03":
            return [area("thermos", 18, 25, 82, 57)]
        case "L05.day.04":
            return [area("bucket", 8, 1, 92, 80)]
        case "L05.day.05":
            return [area("rope", 1, 2, 99, 99)]
        case "L05.day.06":
            return [area("float", 43, 3, 99, 96)]
        case "L05.night.01":
            return [area("stool", 3, 8, 95, 48)]
        case "L05.night.02":
            return [area("stool", 7, 0, 91, 36), area("stool", 14, 61, 85, 81)]
        case "L05.night.03":
            return [area("mug", 15, 8, 99, 88)]
        case "L05.night.04":
            return [area("bag", 55, 29, 85, 77)]
        case "L05.night.05":
            return [area("rod", 2, 5, 98, 95)]
        case "L05.night.06":
            return [area("boot", 57, 46, 92, 83)]
        case "L05.lantern.01":
            return [area("bell", 5, 55, 95, 83)]
        case "L05.lantern.02":
            return [area("ring", 3, 3, 97, 95)]
        case "L05.lantern.03":
            return [area("hook", 2, 2, 98, 97)]
        case "L05.memory.01":
            return [area("tackle", 7, 43, 93, 95)]
        case "L05.memory.02":
            return [area("reel", 15, 14, 85, 86)]
        case "L05.memory.03":
            return [area("tag", 11, 6, 89, 94)]
        case "L06.day.01":
            return [area("reed", 5, 1, 96, 96)]
        case "L06.day.02":
            return [area("stool", 3, 8, 95, 47)]
        case "L06.day.03":
            return [area("lid", 1, 19, 99, 92)]
        case "L06.day.04":
            return [area("shell", 13, 5, 87, 45)]
        case "L06.day.05":
            return [area("float", 11, 0, 89, 100)]
        case "L06.day.06":
            return [area("twig", 66, 5, 99, 93)]
        case "L06.night.01":
            return [area("bucket", 18, 0, 44, 24), area("bucket", 56, 0, 82, 24)]
        case "L06.night.02":
            return [area("crate", 1, 2, 98, 48)]
        case "L06.night.03":
            return [area("spoon", 9, 0, 87, 97)]
        case "L06.night.04":
            return [area("pouch", 21, 32, 79, 87)]
        case "L06.night.05":
            return [area("float", 27, 1, 73, 32)]
        case "L06.night.06":
            return [area("mitten", 9, 51, 71, 65)]
        case "L06.lantern.01":
            return [area("feather", 0, 16, 100, 97)]
        case "L06.lantern.02":
            return [area("driftwood", 2, 7, 99, 92)]
        case "L06.lantern.03":
            return [area("leaf", 45, 1, 99, 80)]
        case "L06.memory.01":
            return [area("bag", 6, 6, 95, 76)]
        case "L06.memory.02":
            return [area("scoop", 2, 38, 96, 99)]
        case "L06.memory.03":
            return [area("pennant", 9, 2, 91, 98)]
        case "L07.day.01":
            return [area("lantern", 25, 32, 75, 81)]
        case "L07.day.02":
            return [area("shovel", 6, 1, 95, 96)]
        case "L07.day.03":
            return [area("footprint", 61, 4, 99, 58)]
        case "L07.day.04":
            return [area("box", 3, 3, 97, 49)]
        case "L07.day.05":
            return [area("handle", 13, 8, 87, 48), area("handle", 13, 47, 87, 86)]
        case "L07.day.06":
            return [area("sprig", 1, 3, 99, 81)]
        case "L07.night.01":
            return [area("lunchbox", 1, 22, 99, 76)]
        case "L07.night.02":
            return [area("spoon", 9, 0, 87, 97)]
        case "L07.night.03":
            return [area("thermos", 0, 28, 81, 88)]
        case "L07.night.04":
            return [area("kettle", 9, 2, 91, 57)]
        case "L07.night.05":
            return [area("mug", 8, 65, 92, 91)]
        case "L07.night.06":
            return [area("towel", 7, 38, 85, 51)]
        case "L07.lantern.01":
            return [area("peg", 4, 0, 96, 36)]
        case "L07.lantern.02":
            return [area("glove", 22, 31, 89, 83)]
        case "L07.lantern.03":
            return [area("cone", 7, 0, 95, 95)]
        case "L07.memory.01":
            return [area("blanket", 6, 6, 94, 36), area("blanket", 6, 59, 96, 90)]
        case "L07.memory.02":
            return [area("patch", 16, 17, 85, 80)]
        case "L07.memory.03":
            return [area("buckle", 7, 33, 97, 59)]
        case "L08.day.01":
            return [area("twig", 10, 4, 92, 96)]
        case "L08.day.02":
            return [area("stool", 3, 8, 95, 47)]
        case "L08.day.03":
            return [area("box", 3, 2, 97, 60)]
        case "L08.day.04":
            return [area("flag", 67, 21, 96, 53)]
        case "L08.day.05":
            return [area("feather", 0, 16, 100, 97)]
        case "L08.day.06":
            return [area("stone", 2, 5, 98, 93)]
        case "L08.night.01":
            return [area("blanket", 67, 15, 79, 61)]
        case "L08.night.02":
            return [area("mug", 17, 11, 83, 87)]
        case "L08.night.03":
            return [area("mitten", 10, 2, 92, 96)]
        case "L08.night.04":
            return [area("pack", 9, 1, 87, 53)]
        case "L08.night.05":
            return [area("scarf", 4, 40, 95, 81)]
        case "L08.night.06":
            return [area("flask", 11, 12, 89, 47)]
        case "L08.lantern.01":
            return [area("stump", 24, 8, 76, 45)]
        case "L08.lantern.02":
            return [area("post", 39, 25, 83, 76)]
        case "L08.lantern.03":
            return [area("leaf", 4, 5, 96, 97)]
        case "L08.memory.01":
            return [area("driftwood", 1, 6, 99, 93)]
        case "L08.memory.02":
            return [area("tackle", 35, 20, 88, 71)]
        case "L08.memory.03":
            return [area("ring", 3, 4, 97, 96)]
        case "L09.day.01":
            return [area("pack", 26, 11, 73, 54)]
        case "L09.day.02":
            return [area("strap", 3, 0, 97, 100)]
        case "L09.day.03":
            return [area("box", 3, 25, 97, 92)]
        case "L09.day.04":
            return [area("cushion", 1, 18, 27, 66), area("cushion", 73, 18, 99, 66)]
        case "L09.day.05":
            return [area("peg", 66, 5, 99, 96)]
        case "L09.day.06":
            return [area("hook", 0, 13, 46, 80)]
        case "L09.night.01":
            return [area("blanket", 20, 14, 80, 60)]
        case "L09.night.02":
            return [area("pennant", 48, 17, 99, 55)]
        case "L09.night.03":
            return [area("thermos", 17, 21, 83, 86)]
        case "L09.night.04":
            return [area("mitten", 20, 18, 67, 52), area("mitten", 20, 63, 67, 97)]
        case "L09.night.05":
            return [area("carabiner", 52, 4, 99, 90)]
        case "L09.night.06":
            return [area("leaf", 5, 4, 96, 97)]
        case "L09.lantern.01":
            return [area("tag", 11, 1, 89, 99)]
        case "L09.lantern.02":
            return [area("post", 10, 18, 90, 47), area("post", 10, 59, 90, 87)]
        case "L09.lantern.03":
            return [area("buckle", 27, 5, 73, 94)]
        case "L09.memory.01":
            return [area("flag", 0, 2, 100, 55)]
        case "L09.memory.02":
            return [area("bag", 6, 0, 94, 49)]
        case "L09.memory.03":
            return [area("patch", 2, 2, 98, 99)]
        case "L10.day.01":
            return [area("lantern", 13, 0, 87, 41)]
        case "L10.day.02":
            return [area("seat", 4, 8, 98, 91)]
        case "L10.day.03":
            return [area("mug", 0, 60, 100, 99)]
        case "L10.day.04":
            return [area("hat", 29, 0, 69, 37)]
        case "L10.day.05":
            return [area("crate", 52, 41, 66, 90)]
        case "L10.day.06":
            return [area("twig", 18, 0, 85, 96)]
        case "L10.night.01":
            return [area("scarf", 56, 14, 80, 59)]
        case "L10.night.02":
            return [area("scoop", 14, 0, 94, 37)]
        case "L10.night.03":
            return [area("lid", 8, 3, 92, 88)]
        case "L10.night.04":
            return [area("bucket", 0, 25, 25, 49), area("bucket", 75, 25, 100, 49)]
        case "L10.night.05":
            return [area("float", 11, 30, 89, 52)]
        case "L10.night.06":
            return [area("flask", 27, 0, 95, 26)]
        case "L10.lantern.01":
            return [area("bell", 31, 66, 69, 100)]
        case "L10.lantern.02":
            return [area("compass", 14, 11, 90, 85)]
        case "L10.lantern.03":
            return [area("carabiner", 3, 7, 97, 91)]
        case "L10.memory.01":
            return [area("kettle", 0, 17, 33, 79), area("kettle", 67, 17, 100, 79)]
        case "L10.memory.02":
            return [area("towel", 7, 3, 87, 87)]
        case "L10.memory.03":
            return [area("glove", 0, 17, 35, 61), area("glove", 56, 69, 97, 99)]
        case "L11.day.01":
            return [area("bag", 55, 29, 85, 77)]
        case "L11.day.02":
            return [area("rope", 1, 2, 99, 99)]
        case "L11.day.03":
            return [area("mug", 17, 11, 83, 87)]
        case "L11.day.04":
            return [area("shovel", 5, 42, 95, 97)]
        case "L11.day.05":
            return [area("pack", 61, 29, 99, 73)]
        case "L11.day.06":
            return [area("boot", 20, 19, 88, 50)]
        case "L11.night.01":
            return [area("tackle", 9, 26, 91, 66)]
        case "L11.night.02":
            return [area("handle", 15, 9, 85, 45)]
        case "L11.night.03":
            return [area("box", 4, 1, 96, 84)]
        case "L11.night.04":
            return [area("thermos", 60, 15, 98, 49), area("thermos", 60, 58, 98, 92)]
        case "L11.night.05":
            return [area("hook", 2, 2, 98, 97)]
        case "L11.night.06":
            return [area("float", 10, 3, 90, 96)]
        case "L11.lantern.01":
            return [area("iceblock", 31, 7, 71, 51)]
        case "L11.lantern.02":
            return [area("net", 32, 34, 66, 65)]
        case "L11.lantern.03":
            return [area("reel", 35, 1, 65, 99)]
        case "L11.memory.01":
            return [area("lunchbox", 7, 14, 93, 74)]
        case "L11.memory.02":
            return [area("ring", 0, 0, 100, 99)]
        case "L11.memory.03":
            return [area("feather", 6, 2, 94, 95)]
        case "L12.day.01":
            return [area("footprint", 6, 7, 94, 93)]
        case "L12.day.02":
            return [area("bucket", 8, 34, 92, 96)]
        case "L12.day.03":
            return [area("stool", 6, 1, 94, 41)]
        case "L12.day.04":
            return [area("hat", 1, 23, 33, 99), area("hat", 67, 23, 99, 99)]
        case "L12.day.05":
            return [area("shovel", 43, 48, 57, 88)]
        case "L12.day.06":
            return [area("sprig", 1, 5, 99, 82)]
        case "L12.night.01":
            return [area("hat", 29, 0, 69, 37)]
        case "L12.night.02":
            return [area("bag", 14, 30, 86, 81)]
        case "L12.night.03":
            return [area("crate", 21, 45, 63, 85)]
        case "L12.night.04":
            return [area("mitten", 9, 2, 94, 96)]
        case "L12.night.05":
            return [area("lid", 8, 3, 92, 88)]
        case "L12.night.06":
            return [area("reed", 31, 7, 85, 93)]
        case "L12.lantern.01":
            return [area("flag", 13, 0, 98, 86)]
        case "L12.lantern.02":
            return [area("strap", 31, 59, 69, 87)]
        case "L12.lantern.03":
            return [area("track", 0, 2, 100, 100)]
        case "L12.memory.01":
            return [area("blanket", 3, 14, 88, 86)]
        case "L12.memory.02":
            return [area("carabiner", 27, 19, 91, 76)]
        case "L12.memory.03":
            return [area("compass", 20, 19, 80, 81)]
        default:
            return [box]
        }
    }
}
