import AppKit

/// A visible piece of a window's top edge that Rolla can stand on.
/// All values are AppKit screen coordinates (origin at the bottom-left of the main display).
struct Platform {
    let windowID: CGWindowID
    let windowFrame: NSRect   // the whole window, used to follow it when it moves
    let y: CGFloat            // height of the top edge
    let minX: CGFloat
    let maxX: CGFloat

    var width: CGFloat { maxX - minX }
    func contains(x: CGFloat) -> Bool { x >= minX && x <= maxX }
}

enum WindowScanner {
    /// Reads the positions of normal on-screen windows and returns their visible top edges.
    /// Window bounds need no Screen Recording permission (only window titles would, and we never read them).
    static func scan() -> [Platform] {
        guard let mainHeight = NSScreen.screens.first?.frame.height,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                    kCGNullWindowID) as? [[String: Any]] else { return [] }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        var windows: [(id: CGWindowID, frame: NSRect)] = []
        for info in list {   // the list is ordered front to back
            guard (info[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,           // normal windows only
                  ((info[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 0) > 0,  // not invisible
                  (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value != ownPID, // not Rolla himself
                  let id = (info[kCGWindowNumber as String] as? NSNumber)?.uint32Value,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let cg = CGRect(dictionaryRepresentation: bounds as CFDictionary),
                  cg.width > 100 else { continue }
            // CoreGraphics: origin top-left of the main display. AppKit: bottom-left. Flip y.
            windows.append((id, NSRect(x: cg.minX, y: mainHeight - cg.maxY, width: cg.width, height: cg.height)))
        }
        return visibleTopEdges(frontToBack: windows)
    }

    /// Each window's top edge, minus the parts hidden behind windows in front of it.
    static func visibleTopEdges(frontToBack windows: [(id: CGWindowID, frame: NSRect)],
                                minWidth: CGFloat = 20) -> [Platform] {
        var platforms: [Platform] = []
        for (i, window) in windows.enumerated() {
            let y = window.frame.maxY
            var segments = [(window.frame.minX, window.frame.maxX)]
            for front in windows[..<i] where front.frame.minY <= y && y <= front.frame.maxY {
                segments = segments.flatMap { cut($0, from: front.frame.minX, to: front.frame.maxX) }
            }
            for (minX, maxX) in segments where maxX - minX >= minWidth {
                platforms.append(Platform(windowID: window.id, windowFrame: window.frame, y: y, minX: minX, maxX: maxX))
            }
        }
        return platforms
    }

    /// Removes the range a...b from a segment, leaving 0, 1 or 2 pieces.
    private static func cut(_ s: (CGFloat, CGFloat), from a: CGFloat, to b: CGFloat) -> [(CGFloat, CGFloat)] {
        var pieces: [(CGFloat, CGFloat)] = []
        if a > s.0 { pieces.append((s.0, min(s.1, a))) }
        if b < s.1 { pieces.append((max(s.0, b), s.1)) }
        return pieces.filter { $0.1 > $0.0 }
    }
}
