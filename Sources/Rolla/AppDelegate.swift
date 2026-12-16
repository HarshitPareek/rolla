import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: PetController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Frames ship inside the app: Rolla.app/Contents/Resources/frames
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("frames"),
              let sprites = Sprites(folder: folder) else {
            fatalError("No sprite frames found in the app bundle. Build with scripts/build_app.sh.")
        }
        controller = PetController(sprites: sprites)
    }
}
