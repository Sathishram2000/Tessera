import SwiftUI
import AppKit
import Carbon.HIToolbox

// MARK: - Auto-type: press ⌥⌘\ in any app, pick a login, Tessera types username ⇥ password.
// Nothing touches the clipboard. Typing into other apps needs Accessibility permission.

final class AutoType: ObservableObject {
    static let shared = AutoType()

    @Published var query = ""
    @Published var index = 0
    private weak var store: Store?
    private var panel: PickerPanel?
    private var keyMonitor: Any?
    private var hotKey: EventHotKeyRef?
    private var saveKey: EventHotKeyRef?

    /// Registers the global shortcut once. Carbon hot keys need no special permission.
    func start(_ store: Store) {
        self.store = store
        QuickSave.shared.store = store
        guard hotKey == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hk = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
            DispatchQueue.main.async { hk.id == 2 ? QuickSave.shared.toggle() : AutoType.shared.toggle() }
            return noErr
        }, 1, &spec, nil, nil)
        // ⌥⌘\ fills a login, ⌥⌘S saves the one on screen.
        RegisterEventHotKey(UInt32(kVK_ANSI_Backslash), UInt32(cmdKey | optionKey),
                            EventHotKeyID(signature: OSType(0x5453_5241), id: 1),
                            GetApplicationEventTarget(), 0, &hotKey)
        RegisterEventHotKey(UInt32(kVK_ANSI_S), UInt32(cmdKey | optionKey),
                            EventHotKeyID(signature: OSType(0x5453_5241), id: 2),
                            GetApplicationEventTarget(), 0, &saveKey)
    }

    var results: [Login] {
        let all = store?.vault.logins.sorted { $0.updated > $1.updated } ?? []
        let q = query.trimmingCharacters(in: .whitespaces)
        return q.isEmpty ? all : all.filter { "\($0.site) \($0.username)".localizedCaseInsensitiveContains(q) }
    }

    // MARK: Picker

    func toggle() { panel == nil ? show() : close() }

    private func show() {
        guard let store, store.unlocked else { NSSound.beep(); return }
        query = ""; index = 0
        // A non-activating panel takes keyboard focus while the app you were typing in stays active.
        let p = PickerPanel(contentRect: NSRect(x: 0, y: 0, width: 560, height: 420),
                            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        // Borderless: no system frame, so the window takes the exact rounded shape of the glass.
        p.isMovableByWindowBackground = true
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.contentView = NSHostingView(rootView: PickerView().environmentObject(self))
        p.onResign = { [weak self] in self?.close() }
        p.center()
        p.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { p.invalidateShadow() }   // shadow follows the rounded glass once drawn
        panel = p

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self, e.window === self.panel else { return e }
            let n = self.results.count
            switch Int(e.keyCode) {
            case kVK_Escape: self.close(); return nil
            case kVK_DownArrow: if n > 0 { self.index = (self.index + 1) % n }; return nil
            case kVK_UpArrow: if n > 0 { self.index = (self.index - 1 + n) % n }; return nil
            case kVK_Return, kVK_ANSI_KeypadEnter:
                let r = self.results
                if r.indices.contains(self.index) { self.fill(r[self.index], submit: e.modifierFlags.contains(.command)) }
                return nil
            default: return e
            }
        }
    }

    func close() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        panel?.onResign = nil
        panel?.close()
        panel = nil
    }

    // MARK: Typing

    func fill(_ login: Login, submit: Bool) {
        close()
        // Ask for Accessibility the first time; macOS shows its own prompt.
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        guard AXIsProcessTrustedWithOptions(opts) else {
            store?.flash("Allow Tessera in Privacy & Security › Accessibility, then press ⌥⌘\\ again")
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            Self.waitForModifiersReleased()
            Thread.sleep(forTimeInterval: 0.15)   // let focus settle back in the field you were in
            if !login.username.isEmpty {
                Self.type(login.username)
                Self.press(kVK_Tab)
            }
            Self.type(login.password)
            if submit { Self.press(kVK_Return) }
        }
    }

    /// ⌥⌘ or ⌘Return may still be held; typing with them down would fire shortcuts instead of letters.
    static func waitForModifiersReleased() {
        let mask: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]
        for _ in 0..<100 where !CGEventSource.flagsState(.combinedSessionState).intersection(mask).isEmpty {
            Thread.sleep(forTimeInterval: 0.01)
        }
    }

    static func type(_ text: String) {
        let src = CGEventSource(stateID: .privateState)
        for ch in text {
            let units = Array(String(ch).utf16)
            for down in [true, false] {
                guard let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down) else { continue }
                e.flags = []
                e.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
                e.post(tap: .cghidEventTap)
            }
            Thread.sleep(forTimeInterval: 0.008)
        }
    }

    static func press(_ key: Int) {
        let src = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(key), keyDown: down)
            e?.flags = []
            e?.post(tap: .cghidEventTap)
        }
        Thread.sleep(forTimeInterval: 0.05)
    }
}

final class PickerPanel: NSPanel {
    var onResign: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override func resignKey() { super.resignKey(); onResign?() }
}

/// Spotlight-style glass picker: search, ↑↓ to choose, Return fills, ⌘Return fills and signs in.
struct PickerView: View {
    @EnvironmentObject private var auto: AutoType
    @FocusState private var focused: Bool

    var body: some View {
        let results = auto.results
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "key.fill").font(.system(size: 18, weight: .semibold)).foregroundStyle(Route.passwords.tint)
                TextField("Fill a login…", text: $auto.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22, weight: .medium))
                    .focused($focused)
                    .onChange(of: auto.query) { auto.index = 0 }
            }
            .padding(.horizontal, 22).frame(height: 64)

            Divider().opacity(0.5)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(Array(results.enumerated()), id: \.element.id) { i, l in
                            let sel = i == auto.index
                            HStack(spacing: 12) {
                                Monogram(name: l.site, size: 32)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(l.site).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                                    Text(l.username.isEmpty ? "No username" : l.username)
                                        .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                if sel {
                                    Text("⏎ fill").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 12).padding(.vertical, 9)
                            .background(sel ? Route.passwords.tint.opacity(0.22) : .clear, in: .rect(cornerRadius: 14))
                            .contentShape(.rect)
                            .onTapGesture { auto.fill(l, submit: false) }
                            .id(i)
                        }
                    }
                    .padding(10)
                }
                .onChange(of: auto.index) { withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(auto.index) } }
                .overlay {
                    if results.isEmpty {
                        Text(auto.query.isEmpty ? "No logins saved yet" : "No matches").foregroundStyle(.secondary)
                    }
                }
            }

            HStack(spacing: 16) {
                Label("Types username ⇥ password — nothing is copied", systemImage: "lock.fill")
                Spacer()
                Text("⌘⏎ fill & sign in")
                Text("esc")
            }
            .font(.system(size: 11)).foregroundStyle(.secondary)
            .padding(.horizontal, 18).frame(height: 34)
        }
        .frame(width: 560, height: 420)
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.18), lineWidth: 1))
        .scrollIndicators(.never)
        .onAppear { focused = true }
    }
}
