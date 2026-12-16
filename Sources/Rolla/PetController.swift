import AppKit

/// The brain: owns the floating window, runs the state machine, physics (walking, falling,
/// jumping, riding windows) and cursor reactions each tick.
final class PetController: NSObject {
    // Timing and movement. Speeds are per second, so they don't depend on the tick rate.
    // Ticks per second adapt to what he's doing: moving his window is the main CPU cost.
    private let calmTick: TimeInterval = 1.0 / 10   // walking, resting (same as the prototype)
    private let fastTick: TimeInterval = 1.0 / 20   // chasing, jumping, falling: smoother motion
    private let walkSpeed: CGFloat = 30        // points per second
    private let runSpeed: CGFloat = 60         // chasing: 2x walk
    // How long each animation frame stays on screen, in seconds (one number = same for every frame).
    private let walkFrameTimes: [TimeInterval] = [0.1]
    private let runFrameTimes: [TimeInterval] = [0.05]               // 2x walk, legs keep pace with 2x speed
    private let idleFrameTimes: [TimeInterval] = [1.8, 1.8, 0.2, 0.2] // idle_2 = a quick blink
    private let sleepFrameTimes: [TimeInterval] = [0.6]               // slow: the "z" drifts up gently
    private let happyFrameTimes: [TimeInterval] = [0.3]

    // Physics and windows.
    private let gravity: CGFloat = 2500        // points per second², so falls speed up
    private let maxFallSpeed: CGFloat = 1800
    private let scanInterval: TimeInterval = 0.5   // window positions are read this often, never every tick
    private let crouchTime: TimeInterval = 0.25
    private let maxJumpHeight: CGFloat = 250
    private let maxJumpDistance: CGFloat = 200     // sideways
    private let jumpApexAbove: CGFloat = 30        // arc peaks this far above the target edge
    private let jumpChancePerSecond = 0.15
    private let hopOffSpeed = CGVector(dx: 60, dy: 250)   // little hop when jumping down off an edge
    private let rideTrackerFPS: Float = 60                // while a window he's on may be dragged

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
    private var tickTimer: Timer?
    private var tickInterval: TimeInterval = 0

    private var platforms: [Platform] = []      // from the last window scan
    private var ride: (id: CGWindowID, frame: NSRect)?   // window he stands on + its last known frame
    private var stopRideTracker: (() -> Void)?  // set while the fast tracker runs
    private var airborne = false
    private var velocity = CGVector.zero        // only used while airborne
    private var jumpTarget: NSPoint?            // where a planned jump should land (his centre x, edge y)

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
        view.onDragEnd = { [weak self] in self?.dropped() }
        view.menu = menu

        panel.contentView = view
        applySettings()

        scheduleTick(every: calmTick)
        let scanTimer = Timer(timeInterval: scanInterval, target: self, selector: #selector(scanWindows),
                              userInfo: nil, repeats: true)
        RunLoop.main.add(scanTimer, forMode: .common)
        scanWindows()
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
        let area = screenArea
        frame.origin.x = min(max(frame.origin.x, area.minX), area.maxX - petSize)
        panel.setFrame(frame, display: true)
    }

    /// (Re)starts the main timer at a new rate; does nothing if the rate is unchanged.
    private func scheduleTick(every interval: TimeInterval) {
        guard interval != tickInterval else { return }
        tickTimer?.invalidate()
        tickInterval = interval
        let timer = Timer(timeInterval: interval, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    @objc private func tick() {
        let dt = tickInterval
        defer { scheduleTick(every: chasing || airborne ? fastTick : calmTick) }
        guard settings.isVisible else { return }   // hidden: do nothing, saves CPU
        if !dragging { move(dt) }
        if stopRideTracker == nil, ride != nil, !airborne, !dragging, NSEvent.pressedMouseButtons != 0 {
            startRideTracker()                     // a mouse button is down: maybe dragging his window
        }
        if settings.isPaused { return }            // frozen: no walking, no new moods, no animation
        modeElapsed += dt
        if !dragging && !airborne {
            reactToCursor(dt)
            maybeJumpUp(dt)
            modeTimeLeft -= dt
            if modeTimeLeft <= 0 { modeEnded() }
        }
        draw()
    }

    // MARK: Screen, windows and floor

    /// The usable part (no menu bar, no Dock) of the screen he is currently on.
    private var screenArea: NSRect {
        let centre = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(centre) } ?? panel.screen ?? NSScreen.main
        return screen?.visibleFrame ?? .zero
    }

    /// Every ~0.5 s: re-read all window positions. If the window he stands on moved, he moves with it.
    @objc private func scanWindows() {
        guard settings.isVisible else { return }
        platforms = settings.walkOnWindows ? WindowScanner.scan() : []
        if let r = ride, !airborne, !dragging,
           let now = platforms.first(where: { $0.windowID == r.id }) {
            followRide(to: now.windowFrame)
        }
    }

    /// Riding: move him by however much his window moved since we last looked.
    /// Returns that amount.
    @discardableResult
    private func followRide(to now: NSRect) -> CGVector {
        guard let r = ride else { return .zero }
        ride = (r.id, now)
        let delta = CGVector(dx: now.minX - r.frame.minX, dy: now.maxY - r.frame.maxY)
        if delta != .zero {
            var o = panel.frame.origin
            o.x += delta.dx
            o.y += delta.dy
            panel.setFrameOrigin(o)
        }
        return delta
    }

    /// While a mouse button is held and he's on a window, follow that one window ~60 times a second,
    /// in step with the display. Stops as soon as the button is released.
    private func startRideTracker() {
        if #available(macOS 14.0, *) {
            let link = view.displayLink(target: self, selector: #selector(trackRide))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: rideTrackerFPS,
                                                            preferred: rideTrackerFPS)
            link.add(to: .main, forMode: .common)
            stopRideTracker = { link.invalidate() }
        } else {
            let timer = Timer(timeInterval: 1 / Double(rideTrackerFPS), target: self,
                              selector: #selector(trackRide), userInfo: nil, repeats: true)
            RunLoop.main.add(timer, forMode: .common)
            stopRideTracker = { timer.invalidate() }
        }
    }

    @objc private func trackRide() {
        guard settings.isVisible, NSEvent.pressedMouseButtons != 0, !dragging, !airborne,
              let r = ride, let now = WindowScanner.frame(of: r.id) else {
            stopRideTracker?()
            stopRideTracker = nil
            return
        }
        let delta = followRide(to: now)
        if delta != .zero {
            // Move that window's edges too, so his floor matches until the next full scan
            // (otherwise he'd float above or sink into the window).
            platforms = platforms.map { $0.windowID == r.id ? $0.offsetBy(dx: delta.dx, dy: delta.dy) : $0 }
        }
    }

    /// His floor: the highest visible window edge under his centre that is at or below his feet;
    /// otherwise the bottom of the screen (top of the Dock).
    private func floorUnder(x: CGFloat, feetY: CGFloat) -> (y: CGFloat, platform: Platform?) {
        let area = screenArea
        var best: (y: CGFloat, platform: Platform?) = (area.minY, nil)
        for p in platforms where p.contains(x: x) && p.y <= feetY + 1 && p.y > best.y
            && p.y + petSize <= area.maxY {   // not so high that he'd poke into the menu bar
            best = (p.y, p)
        }
        return best
    }

    // MARK: Physics

    private func move(_ dt: TimeInterval) {
        var o = panel.frame.origin
        let floor = floorUnder(x: o.x + petSize / 2, feetY: o.y)

        if airborne || o.y > floor.y + 0.5 {
            // In the air: gravity speeds him up as he falls. Runs even when paused,
            // so he never hangs in mid-air.
            airborne = true
            ride = nil
            velocity.dy = max(velocity.dy - gravity * dt, -maxFallSpeed)
            o.x += velocity.dx * dt
            o.y += velocity.dy * dt
            if velocity.dy <= 0 && o.y <= floor.y {
                o.y = floor.y
                landed(on: floor.platform)
            }
        } else {
            o.y = floor.y
            standOn(floor.platform)
            if mode == .walk && !settings.isPaused { o.x = walk(from: o.x, on: floor.platform, dt) }
        }

        let area = screenArea
        o.x = min(max(o.x, area.minX), area.maxX - petSize)
        if o != panel.frame.origin { panel.setFrameOrigin(o) }
    }

    /// One step of walking. At the end of a window edge he turns around or jumps down.
    private func walk(from x: CGFloat, on platform: Platform?, _ dt: TimeInterval) -> CGFloat {
        let direction: CGFloat = facingRight ? 1 : -1
        var next = x + direction * (chasing ? runSpeed : walkSpeed) * dt

        if let p = platform, !p.contains(x: next + petSize / 2) {
            if chasing || Bool.random() {
                // jump down (a chase always goes over the edge)
                velocity = CGVector(dx: direction * hopOffSpeed.dx, dy: hopOffSpeed.dy)
                airborne = true
            } else {
                facingRight.toggle()
                next = x
            }
        }

        let area = screenArea
        if next <= area.minX { next = area.minX; facingRight = true }                        // screen edge: turn
        if next + petSize >= area.maxX { next = area.maxX - petSize; facingRight = false }
        return next
    }

    /// Remembers which window he's standing on (keeps the newest known frame if it's the same one).
    private func standOn(_ platform: Platform?) {
        guard let p = platform else { ride = nil; return }
        if ride?.id != p.windowID { ride = (p.windowID, p.windowFrame) }
    }

    private func landed(on platform: Platform?) {
        airborne = false
        velocity = .zero
        standOn(platform)
        if mode == .jump { setMode(.walk, seconds: Double.random(in: 2...5)) }   // finished a jump
    }

    /// Released after being dragged: let go of any speed and fall from here.
    private func dropped() {
        dragging = false
        velocity = .zero
    }

    /// Sometimes, when a window edge is a little above him and near, crouch to jump onto it.
    private func maybeJumpUp(_ dt: TimeInterval) {
        guard settings.walkOnWindows, !chasing, mode == .walk || mode == .idle,
              Double.random(in: 0..<1) < jumpChancePerSecond * dt else { return }
        let feet = panel.frame.minY
        let centre = panel.frame.midX
        let margin = petSize / 2 + 10            // land with his whole body on the edge
        let area = screenArea
        let targets: [NSPoint] = platforms.compactMap { p in
            let rise = p.y - feet
            guard rise > 20, rise <= maxJumpHeight, p.width >= 2 * margin,
                  p.y + petSize <= area.maxY else { return nil }
            let x = min(max(centre, p.minX + margin), p.maxX - margin)
            return abs(x - centre) <= maxJumpDistance ? NSPoint(x: x, y: p.y) : nil
        }
        guard let target = targets.randomElement() else { return }
        jumpTarget = target
        if target.x != centre { facingRight = target.x > centre }
        setMode(.jump, seconds: crouchTime)       // crouch first; launch() when it ends
    }

    /// Leaves the crouch in an arc that peaks above the target edge and comes down onto it.
    private func launch() {
        guard let target = jumpTarget else { setMode(.idle, seconds: 1); return }
        jumpTarget = nil
        let rise = target.y - panel.frame.minY
        let apex = max(rise, 0) + jumpApexAbove
        let up = sqrt(2 * gravity * apex)
        let flightTime = up / gravity + sqrt(2 * (apex - rise) / gravity)   // up to the peak, then down to the edge
        velocity = CGVector(dx: (target.x - panel.frame.midX) / flightTime, dy: up)
        airborne = true
        ride = nil
        modeTimeLeft = .infinity                  // stays .jump until he lands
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
        let atHisLevel = mouse.y >= frame.minY && mouse.y <= frame.minY + chaseMaxHeight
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
        if mode == .jump {
            launch()
        } else if walkAfterIdle {
            setMode(.walk, seconds: Double.random(in: 3...8))
        } else {
            pickRandomMode()
        }
    }

    /// 11 pm – 6 am local time: he's sleepy.
    private var isNight: Bool {
        let hour = Calendar.current.component(.hour, from: Date())
        return hour >= 23 || hour < 6
    }

    /// Day: walk 50%, idle 30%, sleep 20% (short naps). Night: walk 20%, idle 20%, sleep 60% (long naps).
    private func pickRandomMode() {
        let night = isNight
        let roll = Int.random(in: 0..<10)
        if roll < (night ? 2 : 5) {
            setMode(.walk, seconds: Double.random(in: 3...8))
            if Bool.random() { facingRight.toggle() }
        } else if roll < (night ? 4 : 8) {
            setMode(.idle, seconds: Double.random(in: 2...5))
        } else {
            setMode(.sleep, seconds: night ? Double.random(in: 20...60) : Double.random(in: 5...12))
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

    // MARK: Drawing

    private func draw() {
        let image: CGImage?
        if dragging {
            image = frame(.idle)
        } else if airborne {
            image = velocity.dy > 0
                ? sprites.frames(.jump, facingRight: facingRight).last    // rising: stretched out
                : sprites.frames(.fall, facingRight: facingRight).first   // coming down: legs out, ears up
        } else if mode == .jump {
            image = sprites.frames(.jump, facingRight: facingRight).first // crouch
        } else {
            image = frame(mode)
        }
        if let image, view.image !== image { view.image = image }   // only touch the layer when the frame changes
    }

    /// The animation frame for `mode` at the current moment, using that mode's frame times.
    private func frame(_ mode: Mode) -> CGImage? {
        let frames = sprites.frames(mode, facingRight: facingRight)
        guard !frames.isEmpty else { return nil }
        let times: [TimeInterval]
        switch mode {
        case .walk: times = chasing ? runFrameTimes : walkFrameTimes
        case .idle: times = idleFrameTimes
        case .sleep: times = sleepFrameTimes
        default: times = happyFrameTimes
        }
        let durations = frames.indices.map { times[min($0, times.count - 1)] }
        var t = modeElapsed.truncatingRemainder(dividingBy: durations.reduce(0, +))
        for (i, d) in durations.enumerated() {
            if t < d { return frames[i] }
            t -= d
        }
        return frames[frames.count - 1]
    }
}
