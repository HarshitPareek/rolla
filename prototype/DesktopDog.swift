// DesktopDog.swift — a tiny desktop pet for macOS.
//
// Run it (in Terminal, from this folder):
//     swift DesktopDog.swift            -> looks for pictures in ./frames
//     swift DesktopDog.swift /path/to/frames
//
// Pictures it looks for (PNG with a transparent background, dog FACING RIGHT):
//     walk_0.png, walk_1.png, ...   (walking animation)
//     idle_0.png, idle_1.png, ...   (sitting / standing still)
//     sleep_0.png, ...              (sleeping)
//     happy_0.png, ...              (shown when you click the dog)
// Only "walk" is really needed; missing sets fall back to idle/walk.
// With no pictures at all it uses an emoji dog, so you can test right away.
//
// Controls: click = pet the dog, drag = pick it up (it falls back down),
//           right-click = Quit.

import AppKit

// ===== Settings you can change =====
let petSize: CGFloat = 96          // size of the dog on screen (frames are 96x96)
let walkSpeed: CGFloat = 3         // how far it moves each tick while walking
let ticksPerSecond: Double = 10    // animation speed (frames per second)
let drawingsFaceRight = true       // set to false if your drawings face left

enum Mode: String, CaseIterable { case walk, idle, sleep, happy }

// ===== Loading the pictures =====
let framesFolder: String = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : FileManager.default.currentDirectoryPath + "/frames"

func loadFrames(_ name: String) -> [NSImage] {
    var result: [NSImage] = []
    var i = 0
    while let img = NSImage(contentsOfFile: "\(framesFolder)/\(name)_\(i).png") {
        result.append(img)
        i += 1
    }
    return result
}

func emojiImage(_ emoji: String) -> NSImage {
    let side: CGFloat = 64
    return NSImage(size: NSSize(width: side, height: side), flipped: false) { _ in
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: side * 0.8)]
        (emoji as NSString).draw(at: NSPoint(x: side * 0.05, y: side * 0.05), withAttributes: attrs)
        return true
    }
}

// Makes a left-right mirror copy, so one set of drawings works in both directions.
func mirrored(_ img: NSImage) -> NSImage {
    NSImage(size: img.size, flipped: false) { rect in
        let t = NSAffineTransform()
        t.translateX(by: rect.width, yBy: 0)
        t.scaleX(by: -1, yBy: 1)
        t.concat()
        img.draw(in: rect)
        return true
    }
}

struct Sprites {
    var right: [Mode: [NSImage]] = [:]
    var left: [Mode: [NSImage]] = [:]

    func frames(_ mode: Mode, facingRight: Bool) -> [NSImage] {
        let set = facingRight ? right : left
        return set[mode] ?? set[.idle] ?? set[.walk] ?? Array(set.values.first ?? [])
    }
}

func buildSprites() -> Sprites {
    var raw: [Mode: [NSImage]] = [:]
    for mode in Mode.allCases {
        let frames = loadFrames(mode.rawValue)
        if !frames.isEmpty { raw[mode] = frames }
    }
    var faceRight = drawingsFaceRight
    if raw.isEmpty {
        print("No pictures found in \(framesFolder) — using an emoji dog for now.")
        raw[.walk] = [emojiImage("🐕")]
        raw[.idle] = [emojiImage("🐕")]
        raw[.sleep] = [emojiImage("💤")]
        raw[.happy] = [emojiImage("🐶")]
        faceRight = false   // Apple's dog emoji faces left
    } else {
        print("Loaded pictures: " + raw.map { "\($0.key.rawValue) (\($0.value.count))" }.joined(separator: ", "))
    }
    var s = Sprites()
    for (mode, frames) in raw {
        let flipped = frames.map(mirrored)
        s.right[mode] = faceRight ? frames : flipped
        s.left[mode] = faceRight ? flipped : frames
    }
    return s
}

// ===== The view: shows the picture and handles the mouse =====
final class PetView: NSImageView {
    var onClick: () -> Void = {}
    var onDragStart: () -> Void = {}
    var onDragEnd: () -> Void = {}
    private var grabOffset = NSPoint.zero
    private var moved = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        moved = false
        grabOffset = event.locationInWindow
    }

    override func mouseDragged(with event: NSEvent) {
        guard let win = window else { return }
        if !moved { moved = true; onDragStart() }
        let mouse = NSEvent.mouseLocation   // position on the whole screen
        win.setFrameOrigin(NSPoint(x: mouse.x - grabOffset.x, y: mouse.y - grabOffset.y))
    }

    override func mouseUp(with event: NSEvent) {
        if moved { onDragEnd() } else { onClick() }
    }

    override func rightMouseDown(with event: NSEvent) {
        let menu = NSMenu()
        let quit = NSMenuItem(title: "Quit Desktop Dog",
                              action: #selector(NSApplication.terminate(_:)),
                              keyEquivalent: "")
        quit.target = NSApp
        menu.addItem(quit)
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}

// ===== The brain: decides what the dog does each tick =====
@MainActor
final class PetController: NSObject {
    let sprites: Sprites
    let panel: NSPanel
    let view = PetView()
    var mode: Mode = .walk
    var facingRight = true
    var tickCount = 0
    var modeTicksLeft = 60
    var dragging = false

    init(sprites: Sprites) {
        self.sprites = sprites
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        // A window with no title bar, no background, that floats above other windows.
        panel = NSPanel(contentRect: NSRect(x: screen.midX, y: screen.minY, width: petSize, height: petSize),
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        super.init()

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]

        view.imageScaling = .scaleProportionallyUpOrDown
        view.wantsLayer = true
        view.layer?.magnificationFilter = .nearest   // keeps pixel art sharp, not blurry
        view.onClick = { [weak self] in self?.setMode(.happy, seconds: 2) }
        view.onDragStart = { [weak self] in self?.dragging = true }
        view.onDragEnd = { [weak self] in self?.dragging = false }

        panel.contentView = view
        panel.orderFrontRegardless()

        let timer = Timer(timeInterval: 1 / ticksPerSecond, target: self,
                          selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        draw()
    }

    @objc func tick() {
        tickCount += 1
        if !dragging {
            move()
            modeTicksLeft -= 1
            if modeTicksLeft <= 0 { pickRandomMode() }
        }
        draw()
    }

    func move() {
        let floor = panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
        var o = panel.frame.origin
        // "Gravity": after being dropped, fall back to the bottom of the screen (top of the Dock).
        if o.y > floor.minY { o.y = max(floor.minY, o.y - 25) } else { o.y = floor.minY }

        if mode == .walk && o.y == floor.minY {
            o.x += (facingRight ? 1 : -1) * walkSpeed
            if o.x <= floor.minX { o.x = floor.minX; facingRight = true }          // hit left edge, turn
            if o.x + petSize >= floor.maxX { o.x = floor.maxX - petSize; facingRight = false } // right edge
        }
        panel.setFrameOrigin(o)
    }

    func pickRandomMode() {
        switch Int.random(in: 0..<10) {
        case 0..<5:
            setMode(.walk, seconds: Double.random(in: 3...8))
            if Bool.random() { facingRight.toggle() }
        case 5..<8:
            setMode(.idle, seconds: Double.random(in: 2...5))
        default:
            setMode(.sleep, seconds: Double.random(in: 5...12))
        }
    }

    func setMode(_ newMode: Mode, seconds: Double) {
        mode = newMode
        modeTicksLeft = Int(seconds * ticksPerSecond)
        tickCount = 0
    }

    func draw() {
        let shown: Mode = dragging ? .idle : mode
        let frames = sprites.frames(shown, facingRight: facingRight)
        guard !frames.isEmpty else { return }
        let slowdown = (shown == .walk) ? 1 : 3   // still poses animate more slowly
        view.image = frames[(tickCount / slowdown) % frames.count]
    }
}

// ===== Start the app =====
let app = NSApplication.shared
app.setActivationPolicy(.accessory)   // no Dock icon, just the dog
// Top-level code runs on the main thread; tell Swift 6's concurrency checker so.
let controller = MainActor.assumeIsolated { PetController(sprites: buildSprites()) }
app.run()
