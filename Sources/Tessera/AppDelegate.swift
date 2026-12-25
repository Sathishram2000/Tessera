import AppKit
import SwiftUI

/// Owns what lives longer than any window: the stores, global shortcuts, the menu bar item, the clipboard and Settings windows.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) static var shared: AppDelegate!
    let store = Store()
    let clips = ClipStore()
    private lazy var clipPanel = ClipPanel(store: clips)
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?

    override init() { super.init(); Self.shared = self }

    func applicationDidFinishLaunching(_ note: Notification) {
        UserDefaults.standard.register(defaults: ["autoPaste": true])
        clips.start()
        AutoType.shared.start(store)
        registerClipboardShortcut()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "circle.grid.cross.fill", accessibilityDescription: appName)
        rebuildMenu()

        // The main window can be dragged by any empty spot.
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeMainNotification, object: nil, queue: .main) { [weak self] n in
            guard let w = n.object as? NSWindow, w !== self?.settingsWindow else { return }
            w.isMovableByWindowBackground = true
        }
        // Started by macOS at login: stay in the menu bar until asked for.
        if let e = NSAppleEventManager.shared().currentAppleEvent, e.eventID == kAEOpenApplication,
           e.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem {
            DispatchQueue.main.async { NSApp.windows.filter(\.canBecomeMain).forEach { $0.close() } }
        }
    }

    /// Closing the window must not stop the clipboard history or the shortcuts.
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { false }

    private func registerClipboardShortcut() {
        let s = Shortcut.current
        HotKeys.register(.clipboard, key: s.key, modifiers: s.modifiers) { [weak self] in self?.clipPanel.toggle() }
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        for (title, action, key) in [("Open Clipboard   \(Shortcut.current.label)", #selector(openClipboard), ""),
                                     ("Open \(appName)", #selector(openMain), ""), ("Settings…", #selector(openSettings), ",")] {
            menu.addItem(withTitle: title, action: action, keyEquivalent: key).target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit \(appName)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    @objc private func openClipboard() { clipPanel.show() }
    @objc private func openMain() { Self.showMainWindow() }
    @objc private func openSettings() { Self.showSettings() }

    static var mainWindow: NSWindow? {
        NSApp.windows.first { $0.canBecomeMain && $0 !== shared.settingsWindow && ($0.isVisible || $0.isMiniaturized) }
    }

    static func showMainWindow() {
        shared.clipPanel.hide()
        NSApp.activate(ignoringOtherApps: true)
        if let w = mainWindow {
            w.deminiaturize(nil)
            w.makeKeyAndOrderFront(nil)
        } else {
            // No window left: ask macOS to reopen the app, which makes SwiftUI create one.
            NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: .init())
        }
    }

    static func showSettings() { shared.presentSettings() }

    private func presentSettings() {
        clipPanel.hide()
        if settingsWindow == nil {
            let view = SettingsView(store: clips, onShortcutChange: { [weak self] _ in
                self?.registerClipboardShortcut()
                self?.rebuildMenu()
            }, openPanel: { [weak self] in
                self?.settingsWindow?.close()
                self?.clipPanel.show()
            }, close: { [weak self] in self?.settingsWindow?.close() })
            let host = NSHostingController(rootView: view)
            host.safeAreaRegions = []   // no room reserved for the hidden title bar
            let w = NSWindow(contentViewController: host)
            w.title = "\(appName) Settings"
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            // Settings draws its own back button.
            for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] { w.standardWindowButton(b)?.isHidden = true }
            w.appearance = NSAppearance(named: .darkAqua)
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
