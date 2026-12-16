import CoreGraphics
import Foundation
import ImageIO

enum Mode: String, CaseIterable { case walk, idle, sleep, happy, jump, fall }

/// All animation frames, in both directions. The PNGs face right; left = mirrored copy.
struct Sprites {
    private var right: [Mode: [CGImage]] = [:]
    private var left: [Mode: [CGImage]] = [:]

    /// Loads `<mode>_0.png`, `<mode>_1.png`, … for every mode. Returns nil if no frames exist.
    init?(folder: URL) {
        for mode in Mode.allCases {
            var frames: [CGImage] = []
            while let image = Sprites.load(folder.appendingPathComponent("\(mode.rawValue)_\(frames.count).png")) {
                frames.append(image)
            }
            guard !frames.isEmpty else { continue }
            right[mode] = frames
            left[mode] = frames.compactMap(Sprites.mirrored)
        }
        if right.isEmpty { return nil }
    }

    /// Frames for a mode; missing modes fall back to idle, then walk.
    func frames(_ mode: Mode, facingRight: Bool) -> [CGImage] {
        let set = facingRight ? right : left
        return set[mode] ?? set[.idle] ?? set[.walk] ?? []
    }

    private static func load(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    /// Left-right mirror at the same pixel size (no resampling, so it stays sharp).
    private static func mirrored(_ image: CGImage) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: image.width, height: image.height,
                                  bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.translateBy(x: CGFloat(image.width), y: 0)
        ctx.scaleBy(x: -1, y: 1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return ctx.makeImage()
    }
}
