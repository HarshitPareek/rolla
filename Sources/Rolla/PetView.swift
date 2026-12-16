import AppKit

/// Shows the current frame and handles the mouse.
/// A plain layer-backed NSView (not NSImageView) so nearest-neighbour scaling really applies
/// and the pixel art stays sharp on Retina screens.
final class PetView: NSView {
    var onClick: () -> Void = {}
    var onDragStart: () -> Void = {}
    var onDragEnd: () -> Void = {}
    private var grabOffset = NSPoint.zero
    private var moved = false

    var image: CGImage? {
        didSet { layer?.contents = image }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.contentsGravity = .resize
        layer?.magnificationFilter = .nearest
        layer?.minificationFilter = .nearest
    }

    required init?(coder: NSCoder) { fatalError("not used") }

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
        menu.addItem(NSMenuItem(title: "Quit Rolla",
                                action: #selector(NSApplication.terminate(_:)),
                                keyEquivalent: ""))
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}
