import AppKit
import ServiceManagement

/// Starts the app and owns the menu (shown from the menu bar paw and by right-clicking Rolla).
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = Settings()
    private var controller: PetController!
    private var statusItem: NSStatusItem!
    private let menu = NSMenu()

    private var showItem: NSMenuItem!
    private var pauseItem: NSMenuItem!
    private var sizeItems: [NSMenuItem] = []
    private var followItem: NSMenuItem!
    private var windowsItem: NSMenuItem!
    private var barkItem: NSMenuItem!
    private var loginItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Frames ship inside the app: Rolla.app/Contents/Resources/frames
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("frames"),
              let sprites = Sprites(folder: folder) else {
            fatalError("No sprite frames found in the app bundle. Build with scripts/build_app.sh.")
        }
        buildMenu()
        let barker = Barker(folder: Bundle.main.resourceURL?.appendingPathComponent("Sounds"))
        controller = PetController(sprites: sprites, settings: settings, barker: barker, menu: menu)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "Rolla")
        statusItem.menu = menu
    }

    // MARK: Menu

    private func buildMenu() {
        menu.delegate = self   // menuNeedsUpdate refreshes the checkmarks each time it opens

        showItem = addItem("Hide Rolla", #selector(toggleVisible))
        pauseItem = addItem("Pause", #selector(togglePaused))

        let sizeMenu = NSMenu()
        for size in PetSize.allCases {
            let item = NSMenuItem(title: "\(size.title) (\(size.rawValue))", action: #selector(chooseSize(_:)), keyEquivalent: "")
            item.target = self
            item.tag = size.rawValue
            sizeMenu.addItem(item)
            sizeItems.append(item)
        }
        menu.addItem(NSMenuItem(title: "Size", action: nil, keyEquivalent: ""))
        menu.items.last?.submenu = sizeMenu

        menu.addItem(.separator())
        followItem = addItem("Follow Cursor", #selector(toggleFollow))
        windowsItem = addItem("Walk on Windows", #selector(toggleWindows))
        barkItem = addItem("Bark Sound", #selector(toggleBark))
        menu.addItem(.separator())
        loginItem = addItem("Start at Login", #selector(toggleLogin))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Rolla", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func addItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        showItem.title = settings.isVisible ? "Hide Rolla" : "Show Rolla"
        pauseItem.state = settings.isPaused ? .on : .off
        for item in sizeItems { item.state = item.tag == settings.size.rawValue ? .on : .off }
        followItem.state = settings.followCursor ? .on : .off
        windowsItem.state = settings.walkOnWindows ? .on : .off
        barkItem.state = settings.barkSound ? .on : .off
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    // MARK: Actions

    @objc private func toggleVisible() {
        settings.isVisible.toggle()
        controller.applySettings()
    }

    @objc private func togglePaused() { settings.isPaused.toggle() }

    @objc private func chooseSize(_ sender: NSMenuItem) {
        settings.size = PetSize(rawValue: sender.tag) ?? .medium
        controller.applySettings()
    }

    @objc private func toggleFollow() { settings.followCursor.toggle() }    // used from Milestone 3
    @objc private func toggleWindows() { settings.walkOnWindows.toggle() }  // used from Milestone 4
    @objc private func toggleBark() { settings.barkSound.toggle() }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
                if service.status == .requiresApproval {
                    showAlert("Allow Rolla in System Settings",
                              "macOS needs your OK: turn Rolla on under General → Login Items.")
                    SMAppService.openSystemSettingsLoginItems()
                }
            }
        } catch {
            showAlert("Couldn't change Start at Login", error.localizedDescription)
        }
    }

    private func showAlert(_ title: String, _ message: String) {
        NSApp.activate(ignoringOtherApps: true)   // accessory apps must come forward to show a dialog
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }
}
