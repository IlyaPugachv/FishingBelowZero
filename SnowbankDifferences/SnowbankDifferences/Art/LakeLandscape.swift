import Foundation
import SwiftUI
import ImageIO
import UIKit

nonisolated enum LakeArtwork {
    static func resource(_ name: String, folder: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: "png")
            ?? Bundle.main.url(forResource: name, withExtension: "png", subdirectory: folder)
    }

    static func decode(_ name: String, folder: String, maxSide: Int) -> CGImage? {
        guard let url = resource(name, folder: folder),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func checkFiles(in catalog: LakeCatalog) throws {
        for stop in catalog.locations {
            guard let url = resource(stop.background, folder: "Landscapes"),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  CGImageSourceGetCount(source) == 1 else {
                throw LakeFailure.noScenes
            }
        }
        for key in catalog.atlasOrder.keys {
            guard let url = resource(key, folder: "Atlas"),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  CGImageSourceGetCount(source) == 1 else {
                throw LakeFailure.noScenes
            }
        }
    }

    static func unpack(_ order: [String: [String]], using items: Set<String>) throws -> [String: CGImage] {
        var textures: [String: CGImage] = [:]
        for (name, keys) in order where !items.isDisjoint(with: keys) {
            try Task.checkCancellation()
            guard let sheet = decode(name, folder: "Atlas", maxSide: 1280),
                  sheet.width == sheet.height,
                  keys.count == 16 else { throw LakeFailure.noScenes }
            let side = sheet.width / 4
            for (index, key) in keys.enumerated() where items.contains(key) {
                let box = CGRect(
                    x: CGFloat((index % 4) * side), y: CGFloat((index / 4) * side),
                    width: CGFloat(side), height: CGFloat(side)
                ).insetBy(dx: 4, dy: 4)
                guard let tile = sheet.cropping(to: box),
                      let surface = CGContext(
                        data: nil, width: tile.width, height: tile.height,
                        bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                      ) else { throw LakeFailure.noScenes }
                let bounds = CGRect(x: 0, y: 0, width: CGFloat(tile.width), height: CGFloat(tile.height))
                let margin = ceil(bounds.width * 82 / 1024)
                surface.draw(tile, in: bounds.insetBy(dx: margin, dy: margin))
                guard let copy = surface.makeImage() else { throw LakeFailure.noScenes }
                textures[key] = copy
            }
        }
        return textures
    }
}

private actor LandscapeReader {
    private let cache = NSCache<NSString, UIImage>()

    init() {
        cache.totalCostLimit = 32 * 1024 * 1024
    }

    func textures(_ order: [String: [String]], keys: Set<String>) -> [String: CGImage]? {
        try? LakeArtwork.unpack(order, using: keys)
    }

    func small(_ name: String) -> UIImage? {
        if let source = cache.object(forKey: name as NSString) { return source }
        guard !Task.isCancelled,
              let source = LakeArtwork.decode(name, folder: "Landscapes", maxSide: 850) else {
            return nil
        }
        let result = UIImage(cgImage: source)
        cache.setObject(result, forKey: name as NSString, cost: source.bytesPerRow * source.height)
        return result
    }
}

@MainActor
enum LakeImageCache {
    private static let reader = LandscapeReader()
    private static var current: (name: String, image: UIImage)?
    private static var items: [String: CGImage] = [:]
    private static var order: [String: [String]] = [:]

    static func install(_ keyOrder: [String: [String]]) {
        order = keyOrder
    }

    static func texture(for key: String) -> CGImage? {
        items[key]
    }

    static func texturesReady(for task: LakeTask) -> Bool {
        task.common.allSatisfy { items[$0.item] != nil } &&
        task.differences.allSatisfy { items[$0.item] != nil }
    }

    static func completeTextures(for task: LakeTask) async -> Bool {
        if texturesReady(for: task) { return true }
        let needed = Set(task.common.map { $0.item } + task.differences.map { $0.item })
        let missing = needed.subtracting(items.keys)
        let order = self.order
        guard let tiles = await reader.textures(order, keys: missing), !Task.isCancelled else {
            return false
        }
        items.merge(tiles) { _, latest in latest }
        return true
    }

    static func cached(_ name: String) -> UIImage? {
        current?.name == name ? current?.image : nil
    }

    static func miniature(_ name: String) async -> UIImage? {
        await reader.small(name)
    }

    static func prepare(_ name: String, task: LakeTask) async -> Bool {
        let captures = Set(task.common.map { $0.item } + task.differences.map { $0.item })
        let missing = captures.subtracting(items.keys)
        let order = self.order
        let warm = cached(name)?.cgImage
        let preparation = Task.detached(priority: .userInitiated) {
            let picture = warm ?? LakeArtwork.decode(name, folder: "Landscapes", maxSide: 3200)
            let tiles = try? LakeArtwork.unpack(order, using: missing)
            return (picture, tiles)
        }
        let (picture, tiles) = await withTaskCancellationHandler {
            await preparation.value
        } onCancel: {
            preparation.cancel()
        }
        guard let picture, let tiles, !Task.isCancelled else { return false }
        current = (name, UIImage(cgImage: picture))
        items.merge(tiles) { _, latest in latest }
        return true
    }

    static func releaseLandscape() {
        current = nil
    }
}

struct LakeLandscape: View {
    private let key: String
    private let full: Bool
    @State private var small: UIImage?
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(_ key: String, full: Bool = false) {
        self.key = key
        self.full = full
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.deepIce
                if let picture = (full ? LakeImageCache.cached(key) : nil) ?? small {
                    Image(uiImage: picture)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .transition(.opacity)
                }
            }
            .clipped()
        }
        .task(id: key) {
            if full, LakeImageCache.cached(key) != nil { return }
            let picture = await LakeImageCache.miniature(key)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: reduced ? 0.1 : 0.22)) {
                small = picture
            }
        }
        .accessibilityHidden(true)
    }
}
