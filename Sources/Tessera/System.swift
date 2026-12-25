import AppKit
import Carbon.HIToolbox

/// The app's visible name. The bundle id, vault folder and Keychain item keep the original "tessera" spelling,
/// so existing vaults still open.
let appName = "Tessara"

/// Every global shortcut goes through one Carbon handler. Needs no special permission.
enum HotKeys {
    enum ID: UInt32 { case fillLogin = 1, saveLogin, clipboard }

    private static var refs: [ID: EventHotKeyRef] = [:]
    private static var actions: [ID: () -> Void] = [:]
    private static var installed = false

    static func register(_ id: ID, key: Int, modifiers: Int, action: @escaping () -> Void) {
        if !installed {
            installed = true
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
                var hk = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                  nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
                if let id = ID(rawValue: hk.id) { DispatchQueue.main.async { HotKeys.actions[id]?() } }
                return noErr
            }, 1, &spec, nil, nil)
        }
        if let old = refs.removeValue(forKey: id) { UnregisterEventHotKey(old) }
        actions[id] = action
        var ref: EventHotKeyRef?
        RegisterEventHotKey(UInt32(key), UInt32(modifiers), EventHotKeyID(signature: OSType(0x5453_5241), id: id.rawValue),
                            GetApplicationEventTarget(), 0, &ref)
        refs[id] = ref
    }
}

/// The choices for opening the clipboard window.
enum Shortcut: String, CaseIterable, Identifiable {
    case shiftCmdV, ctrlOptV, optSpace
    var id: String { rawValue }
    static var current: Shortcut {
        Shortcut(rawValue: UserDefaults.standard.string(forKey: "shortcut") ?? "") ?? .shiftCmdV
    }
    var label: String {
        switch self {
        case .shiftCmdV: "⇧⌘V"
        case .ctrlOptV: "⌃⌥V"
        case .optSpace: "⌥ Space"
        }
    }
    var key: Int { self == .optSpace ? kVK_Space : kVK_ANSI_V }
    var modifiers: Int {
        switch self {
        case .shiftCmdV: cmdKey | shiftKey
        case .ctrlOptV: controlKey | optionKey
        case .optSpace: optionKey
        }
    }
}

enum Paster {
    static var trusted: Bool { AXIsProcessTrusted() }

    /// Asks for Accessibility the first time; macOS shows its own prompt.
    @discardableResult static func requestAccess() -> Bool {
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    /// Sends ⌘V to whatever app is frontmost (needs Accessibility permission).
    static func pressCmdV() {
        let src = CGEventSource(stateID: .combinedSessionState)
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: down)
            e?.flags = .maskCommand
            e?.post(tap: .cghidEventTap)
        }
    }
}

enum AppInfo {
    private static var cache: [String: (name: String, icon: NSImage)] = [:]

    static func lookup(_ bundleID: String?) -> (name: String, icon: NSImage)? {
        guard let bundleID else { return nil }
        if let hit = cache[bundleID] { return hit }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let info = (FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""),
                    NSWorkspace.shared.icon(forFile: url.path))
        cache[bundleID] = info
        return info
    }
}
