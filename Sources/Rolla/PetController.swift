import AppKit

/// The brain: owns the floating window, runs the state machine and movement each tick.
final class PetController: NSObject {
    private let petSize: CGFloat = 96          // on-screen size in points
    private let walkSpeed: CGFloat = 3         // points moved per tick while walking
    private let ticksPerSecond: Double = 10

    private let sprites: Sprites
    private let panel: NSPanel
    private let view: PetView
    private var mode: Mode = .walk
    private var facingRight = true
    private var tickCount = 0
    private var modeTicksLeft = 60
    private var dragging = false

    init(sprites: Sprites) {
        self.sprites = sprites
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        let frame = NSRect(x: screen.midX, y: screen.minY, width: petSize, height: petSize)
        // A window with no title bar and no background that floats above other windows
        // and never steals keyboard focus.
        panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        view = PetView(frame: NSRect(origin: .zero, size: frame.size))
        super.init()

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]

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

    @objc private func tick() {
        tickCount += 1
        if !dragging {
            move()
            modeTicksLeft -= 1
            if modeTicksLeft <= 0 { pickRandomMode() }
        }
        draw()
    }

    private func move() {
        let floor = panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
        var o = panel.frame.origin
        // "Gravity": after being dropped, fall back to the bottom of the screen (top of the Dock).
        o.y = o.y > floor.minY ? max(floor.minY, o.y - 25) : floor.minY

        if mode == .walk && o.y == floor.minY {
            o.x += (facingRight ? 1 : -1) * walkSpeed
            if o.x <= floor.minX { o.x = floor.minX; facingRight = true }                       // left edge: turn
            if o.x + petSize >= floor.maxX { o.x = floor.maxX - petSize; facingRight = false }  // right edge: turn
        }
        panel.setFrameOrigin(o)
    }

    private func pickRandomMode() {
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

    private func setMode(_ newMode: Mode, seconds: Double) {
        mode = newMode
        modeTicksLeft = Int(seconds * ticksPerSecond)
        tickCount = 0
    }

    private func draw() {
        let shown: Mode = dragging ? .idle : mode
        let frames = sprites.frames(shown, facingRight: facingRight)
        guard !frames.isEmpty else { return }
        let slowdown = shown == .walk ? 1 : 3   // still poses animate more slowly
        view.image = frames[(tickCount / slowdown) % frames.count]
    }
}
