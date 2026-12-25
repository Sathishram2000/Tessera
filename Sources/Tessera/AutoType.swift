import SwiftUI
import AppKit
import Carbon.HIToolbox

// MARK: - Auto-type: press ⌥⌘\ in any app, pick a login, the app types username ⇥ password.
// Nothing touches the clipboard. Typing into other apps needs Accessibility permission.

final class AutoType: ObservableObject {
    static let shared = AutoType()

    @Published var query = ""
    @Published var index = 0
    private weak var store: Store?
    private var panel: PickerPanel?
    private var keyMonitor: Any?

    func start(_ store: Store) {
        self.store = store
        QuickSave.shared.store = store
        HotKeys.register(.fillLogin, key: kVK_ANSI_Backslash, modifiers: cmdKey | optionKey) { AutoType.shared.toggle() }
        HotKeys.register(.saveLogin, key: kVK_ANSI_S, modifiers: cmdKey | optionKey) { QuickSave.shared.toggle() }
    }

    var results: [Login] {
        let all = store?.vault.logins.sorted { $0.updated > $1.updated } ?? []
        let q = query.trimmingCharacters(in: .whitespaces)
        return q.isEmpty ? all : all.filter { "\($0.site) \($0.username)".localizedCaseInsensitiveContains(q) }
    }

    /// Fills the picker for screenshots without registering shortcuts.
    func preview(_ store: Store) { self.store = store }

    // MARK: Picker

    func toggle() { panel == nil ? show() : close() }

    private func show() {
        let locked = MainActor.assumeIsolated { () -> Bool in   // locked: bring the app up to unlock first
            guard !AppLock.shared.open else { return false }
            AppDelegate.showMainWindow(); AppLock.shared.unlock(); return true
        }
        if locked { return }
        guard let store, store.unlocked else { NSSound.beep(); return }
        query = ""; index = 0
        // A non-activating panel takes keyboard focus while the app you were typing in stays active.
        let p = PickerPanel(contentRect: NSRect(x: 0, y: 0, width: 560, height: 420),
                            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        // Borderless: no system frame, so the window takes the exact rounded shape of its content.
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
        DispatchQueue.main.async { p.invalidateShadow() }   // shadow follows the rounded shape once drawn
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
        guard Paster.requestAccess() else {
            store?.flash("Allow \(appName) in Privacy & Security › Accessibility, then press ⌥⌘\\ again")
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

/// Search, ↑↓ to choose, Return fills, ⌘Return fills and signs in.
struct PickerView: View {
    @EnvironmentObject private var auto: AutoType
    @FocusState private var focused: Bool

    var body: some View {
        let results = auto.results
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                CircleIcon(symbol: "key.fill", tone: .blue, size: 46)
                SearchField(prompt: "Fill a login… type a site", text: $auto.query).focused($focused)
                    .onChange(of: auto.query) { auto.index = 0 }
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(Array(results.enumerated()), id: \.element.id) { i, l in
                            Button { auto.fill(l, submit: false) } label: {
                                PillRow(title: l.site, subtitle: l.username.isEmpty ? "No username" : l.username, selected: i == auto.index, height: 60) {
                                    LetterBadge(text: l.site)
                                } trailing: {
                                    if i == auto.index { Chip(text: "↩ Fill", tone: .lime) }
                                }
                            }
                            .buttonStyle(PressStyle(lift: 1.01))
                            .zIndex(i == auto.index ? 1 : 0)
                            .id(i)
                        }
                    }
                    .padding(.vertical, 12).padding(.horizontal, 4)
                }
                .onChange(of: auto.index) { withAnimation(.ease(0.35)) { proxy.scrollTo(auto.index) } }
                .overlay {
                    if results.isEmpty {
                        Text(auto.query.isEmpty ? "No logins saved yet" : "No matches").font(.ds(16, .medium)).foregroundStyle(DS.muted)
                    }
                }
            }
            HStack(spacing: 16) {
                Text("Types username ⇥ password. Nothing is copied.")
                Spacer()
                Text("⌘↩ fill & sign in")
                Text("esc")
            }
            .font(.ds(11)).foregroundStyle(DS.muted)
        }
        .padding(20)
        .frame(width: 560, height: 420)
        .floatingWindow()
        .scrollIndicators(.never)
        .onAppear { focused = true }
    }
}
