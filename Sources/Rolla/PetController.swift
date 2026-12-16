import AppKit

/// The brain: owns the floating window, runs the state machine, movement and
/// cursor reactions each tick.
final class PetController: NSObject {
    // Timing and movement. Speeds are per second, so they don't depend on the tick rate.
    private let tickInterval: TimeInterval = 1.0 / 20
    private let walkSpeed: CGFloat = 30        // points per second
    private let runSpeed: CGFloat = 60         // chasing: 2x walk
    private let fallSpeed: CGFloat = 250       // points per second when dropped
    private let walkFPS = 10.0                 // animation frames per second
    private let runFPS = 20.0                  // 2x walk, so legs keep pace with the 2x speed
    private let stillFPS = 10.0 / 3            // idle, sleep, happy

    // Cursor reactions. Distances are in points.
    private let lookRadius: CGFloat = 300      // idle: turn to face the cursor
    private let wakeRadius: CGFloat = 80       // sleeping: a wiggle this close wakes him
    private let chaseMaxHeight: CGFloat = 150  // cursor at most this far above his floor
    private let chaseMinGap: CGFloat = 60      // only chase if the cursor is farther than this
    private let chaseStopGap: CGFloat = 20     // close enough: stop and be happy
    private let chaseChancePerSecond = 0.3     // "sometimes, not every time"
    private let chaseTimeout: TimeInterval = 6
    private let chaseCooldown: TimeInterval = 15
    private let hoverTime: TimeInterval = 1    // cursor resting on him = petting

    private let sprites: Sprites
    private let settings: Settings
    private let barker: Barker
    private let panel: NSPanel
    private let view: PetView

    private var mode: Mode = .walk
    private var facingRight = true
    private var modeElapsed: TimeInterval = 0   // drives the animation frame
    private var modeTimeLeft: TimeInterval = 6
    private var dragging = false
    private var chasing = false
    private var chaseCooldownLeft: TimeInterval = 0
    private var hoverElapsed: TimeInterval = 0
    private var walkAfterIdle = false           // just woken up: idle briefly, then walk
    private var lastMouse = NSEvent.mouseLocation

    private var petSize: CGFloat { CGFloat(settings.size.rawValue) }

    init(sprites: Sprites, settings: Settings, barker: Barker, menu: NSMenu) {
        self.sprites = sprites
        self.settings = settings
        self.barker = barker
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        let petSize = CGFloat(settings.size.rawValue)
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

        view.onClick = { [weak self] in self?.petted() }
        view.onDragStart = { [weak self] in self?.dragging = true }
        view.onDragEnd = { [weak self] in self?.dragging = false }
        view.menu = menu

        panel.contentView = view
        applySettings()

        let timer = Timer(timeInterval: tickInterval, target: self,
                          selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        draw()
    }

    /// Call after visibility or size changed in Settings.
    func applySettings() {
        if settings.isVisible {
            panel.orderFrontRegardless()
        } else {
            panel.orderOut(nil)
        }
        // Resize around the bottom-left corner so he stays on his floor, then keep him on screen.
        var frame = panel.frame
        frame.size = NSSize(width: petSize, height: petSize)
        let screen = panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? frame
        frame.origin.x = min(max(frame.origin.x, screen.minX), screen.maxX - petSize)
        panel.setFrame(frame, display: true)
    }

    @objc private func tick() {
        guard settings.isVisible else { return }   // hidden: do nothing, saves CPU
        let dt = tickInterval
        if !dragging { move(dt) }
        if settings.isPaused { return }            // frozen: no walking, no new moods, no animation
        modeElapsed += dt
        if !dragging {
            reactToCursor(dt)
            modeTimeLeft -= dt
            if modeTimeLeft <= 0 { modeEnded() }
        }
        draw()
    }

    private var floor: NSRect {
        panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
    }

    private func move(_ dt: TimeInterval) {
        let floor = self.floor
        var o = panel.frame.origin
        // "Gravity": after being dropped, fall back to the bottom of the screen (top of the Dock).
        // This still runs when paused, so a dropped dog never hangs in mid-air.
        o.y = o.y > floor.minY ? max(floor.minY, o.y - fallSpeed * dt) : floor.minY

        if mode == .walk && !settings.isPaused && o.y == floor.minY {
            o.x += (facingRight ? 1 : -1) * (chasing ? runSpeed : walkSpeed) * dt
            if o.x <= floor.minX { o.x = floor.minX; facingRight = true }                       // left edge: turn
            if o.x + petSize >= floor.maxX { o.x = floor.maxX - petSize; facingRight = false }  // right edge: turn
        }
        if o != panel.frame.origin { panel.setFrameOrigin(o) }
    }

    // MARK: Cursor reactions (NSEvent.mouseLocation needs no permission)

    private func reactToCursor(_ dt: TimeInterval) {
        let mouse = NSEvent.mouseLocation
        defer { lastMouse = mouse }
        let frame = panel.frame
        let dx = mouse.x - frame.midX
        let gap = abs(dx) - frame.width / 2            // horizontal distance from his nearest side
        let distance = hypot(dx, mouse.y - frame.midY)
        chaseCooldownLeft = max(0, chaseCooldownLeft - dt)

        // Hover = pet: cursor resting on him for ~1 s makes him happy (no bark).
        if frame.contains(mouse) {
            let wasBelow = hoverElapsed < hoverTime
            hoverElapsed += dt
            if wasBelow && hoverElapsed >= hoverTime {
                setMode(.happy, seconds: 2)
                return
            }
        } else {
            hoverElapsed = 0
        }

        // Wakes up: a cursor wiggle close by while he sleeps.
        if mode == .sleep {
            let wiggled = hypot(mouse.x - lastMouse.x, mouse.y - lastMouse.y) > 2
            if wiggled && distance < wakeRadius {
                setMode(.idle, seconds: 1.5)
                walkAfterIdle = true
            }
            return
        }

        // Chasing: run toward the cursor until close, or give up.
        if chasing {
            if !settings.followCursor || modeElapsed >= chaseTimeout {
                setMode(.idle, seconds: 2)               // gave up (or Follow Cursor turned off)
            } else if gap <= chaseStopGap {
                setMode(.happy, seconds: 2)              // caught it
            } else {
                facingRight = dx > 0
            }
            return
        }

        // Maybe start a chase: cursor at his level on his screen, not too close.
        let onHisScreen = panel.screen?.frame.contains(mouse) ?? false
        let atHisLevel = mouse.y >= floor.minY && mouse.y <= floor.minY + chaseMaxHeight
        if settings.followCursor, chaseCooldownLeft == 0, mode == .walk || mode == .idle,
           onHisScreen, atHisLevel, gap > chaseMinGap,
           Double.random(in: 0..<1) < chaseChancePerSecond * dt {
            setMode(.walk, seconds: chaseTimeout + 1)
            chasing = true
            facingRight = dx > 0
            return
        }

        // Looks at it: when lying idle and the cursor is near, face toward it.
        if mode == .idle && distance < lookRadius && abs(dx) > 10 {
            facingRight = dx > 0
        }
    }

    // MARK: Moods

    /// A click (not a drag): bark and look happy for ~2 seconds.
    private func petted() {
        if settings.barkSound { barker.bark() }
        setMode(.happy, seconds: 2)
        draw()   // show the happy face right away, even when paused
    }

    private func modeEnded() {
        if walkAfterIdle {
            setMode(.walk, seconds: Double.random(in: 3...8))
        } else {
            pickRandomMode()
        }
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

    /// Every mood change goes through here. It also ends a chase (and starts its cooldown).
    private func setMode(_ newMode: Mode, seconds: TimeInterval) {
        if chasing {
            chasing = false
            chaseCooldownLeft = chaseCooldown
        }
        walkAfterIdle = false
        mode = newMode
        modeTimeLeft = seconds
        modeElapsed = 0
    }

    private func draw() {
        let shown: Mode = dragging ? .idle : mode
        let frames = sprites.frames(shown, facingRight: facingRight)
        guard !frames.isEmpty else { return }
        let fps = shown == .walk ? (chasing ? runFPS : walkFPS) : stillFPS
        let image = frames[Int(modeElapsed * fps) % frames.count]
        if view.image !== image { view.image = image }   // only touch the layer when the frame changes
    }
}
