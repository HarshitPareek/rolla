// Makes an .iconset folder (for `iconutil`) from one pixel-art PNG, using
// nearest-neighbour scaling so the pixels stay crisp.
// Usage: swift scripts/make_iconset.swift <source.png> <output.iconset>
import AppKit

let args = CommandLine.arguments
guard args.count == 3,
      let source = NSImage(contentsOfFile: args[1])?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    print("usage: make_iconset.swift <source.png> <output.iconset>")
    exit(1)
}
let outDir = URL(fileURLWithPath: args[2])
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

func render(_ size: Int) -> Data {
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .none
    // Whole-number upscale when the icon is bigger than the sprite; otherwise shrink to fit.
    let scale = size >= source.width ? CGFloat(size / source.width) : CGFloat(size) / CGFloat(source.width)
    let side = CGFloat(source.width) * scale
    let origin = (CGFloat(size) - side) / 2
    ctx.draw(source, in: CGRect(x: origin, y: origin, width: side, height: side))
    return NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
}

for base in [16, 32, 128, 256, 512] {
    try render(base).write(to: outDir.appendingPathComponent("icon_\(base)x\(base).png"))
    try render(base * 2).write(to: outDir.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
