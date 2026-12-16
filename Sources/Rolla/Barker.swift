import AppKit
import AVFoundation

/// Plays a bark: a random `bark*.{m4a,wav,mp3,aiff}` from the app's Sounds folder,
/// or the Mac's built-in "Pop" sound if there are none.
final class Barker {
    static let audioExtensions: Set<String> = ["m4a", "wav", "mp3", "aiff"]

    let barkFiles: [URL]
    private let cooldown: TimeInterval = 0.6
    private var lastBark = Date.distantPast
    private var player: AVAudioPlayer?   // kept alive while it plays
    private let fallback = NSSound(named: "Pop")

    init(folder: URL?) {
        let files = folder.flatMap { try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil) } ?? []
        barkFiles = files.filter {
            $0.lastPathComponent.lowercased().hasPrefix("bark")
                && Barker.audioExtensions.contains($0.pathExtension.lowercased())
        }
    }

    /// Plays one bark unless the last one was less than `cooldown` seconds ago.
    /// Returns whether a sound was started.
    @discardableResult
    func bark() -> Bool {
        guard Date().timeIntervalSince(lastBark) >= cooldown else { return false }
        lastBark = Date()

        if let url = barkFiles.randomElement(), let player = try? AVAudioPlayer(contentsOf: url) {
            player.enableRate = true
            player.rate = Float.random(in: 0.92...1.08)   // ±8% so it doesn't sound robotic
            player.play()
            self.player = player
            return true
        }
        fallback?.stop()
        return fallback?.play() ?? false
    }
}
