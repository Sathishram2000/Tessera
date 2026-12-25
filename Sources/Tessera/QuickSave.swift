import SwiftUI
import AppKit
import Carbon.HIToolbox

// MARK: - Quick save: press ⌥⌘S on a login page and the app reads the site and email from the screen
// (Accessibility) and saves the login. macOS hides password fields from every app, so the password is
// typed once into the panel — or generated, then typed into the page for you.

final class QuickSave: ObservableObject {
    static let shared = QuickSave()

    struct Target { var site = ""; var username = ""; var passwordField = false }

    @Published var login = Login()
    @Published var target = Target()
    @Published var generated = ""
    weak var store: Store?
    private var panel: PickerPanel?
    private var keyMonitor: Any?

    var existing: Login? {
        store?.vault.logins.first {
            $0.site.caseInsensitiveCompare(login.site) == .orderedSame
                && $0.username.caseInsensitiveCompare(login.username) == .orderedSame
        }
    }
    var canSave: Bool { !login.site.trimmingCharacters(in: .whitespaces).isEmpty && !login.password.isEmpty }
    /// A generated password goes into the page too, when you were standing in its password field.
    var willType: Bool { target.passwordField && !generated.isEmpty && login.password == generated }

    func toggle() { panel == nil ? show() : close() }

    private func show() {
        let locked = MainActor.assumeIsolated { () -> Bool in   // locked: bring the app up to unlock first
            guard !AppLock.shared.open else { return false }
            AppDelegate.showMainWindow(); AppLock.shared.unlock(); return true
        }
        if locked { return }
        guard let store, store.unlocked else { NSSound.beep(); return }
        AutoType.shared.close()
        let trusted = Paster.requestAccess()
        let front = NSWorkspace.shared.frontmostApplication
        target = Target(site: front?.localizedName ?? "")
        login = Login(site: target.site)
        generated = ""
        // Read the page in the background: browsers build their accessibility view only once asked, so it can take
        // a moment. Fill in whatever you haven't typed over yet.
        if trusted, let front {
            let placeholder = target.site
            DispatchQueue.global(qos: .userInitiated).async {
                let t = Self.capture(front)
                DispatchQueue.main.async {
                    guard self.panel != nil else { return }
                    if self.login.site == placeholder { self.login.site = t.site }
                    if self.login.username.isEmpty { self.login.username = t.username }
                    self.target = t
                }
            }
        }

        let p = PickerPanel(contentRect: NSRect(x: 0, y: 0, width: 480, height: 560),
                            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        p.isMovableByWindowBackground = true
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.contentView = NSHostingView(rootView: QuickSaveView().environmentObject(self))
        p.onResign = { [weak self] in self?.close() }
        p.center()
        p.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { p.invalidateShadow() }
        panel = p
        if !trusted { store.flash("Allow \(appName) in Privacy & Security › Accessibility so ⌥⌘S can read the page") }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self, e.window === self.panel else { return e }
            switch Int(e.keyCode) {
            case kVK_Escape: self.close(); return nil
            case kVK_Return, kVK_ANSI_KeypadEnter: self.save(); return nil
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

    func generate() { login.password = Strength.generate(); generated = login.password }

    func save() {
        guard canSave, let store else { NSSound.beep(); return }
        var l = login
        l.site = l.site.trimmingCharacters(in: .whitespaces)
        let old = existing
        if let old { l.id = old.id }   // same site + username updates instead of duplicating
        l.updated = .now
        let typeIt = willType, password = l.password
        store.upsert(l, in: \.logins)
        close()
        store.flash(old == nil ? "Saved \(l.site)" : "Updated \(l.site)")
        guard typeIt else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            AutoType.waitForModifiersReleased()
            Thread.sleep(forTimeInterval: 0.15)   // focus settles back in the page's password field
            AutoType.type(password)
        }
    }

    // MARK: Reading the screen (Accessibility)

    static func capture(_ app: NSRunningApplication) -> Target {
        var t = Target(site: app.localizedName ?? "")
        let root = AXUIElementCreateApplication(app.processIdentifier)
        // Chromium browsers (Chrome, Opera, Edge, Brave, Arc) only expose the page to assistive apps when asked,
        // and build that view asynchronously — so ask, then retry for up to ~1.2 s.
        AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        var focused: AXUIElement?
        var web: AXUIElement?
        for attempt in 0..<8 {
            if attempt > 0 { Thread.sleep(forTimeInterval: 0.15) }
            focused = element(root, kAXFocusedUIElementAttribute)
            web = nil
            var node = focused
            while let n = node, web == nil {   // walk up from the focused field to its page
                if string(n, kAXRoleAttribute) == "AXWebArea" { web = n }
                node = element(n, kAXParentAttribute)
            }
            if web == nil, let win = element(root, kAXFocusedWindowAttribute) {
                web = find(win) { string($0, kAXRoleAttribute) == "AXWebArea" }
            }
            if web != nil { break }
        }
        if let f = focused {
            t.passwordField = string(f, kAXSubroleAttribute) == "AXSecureTextField"
            if !t.passwordField, isTextField(f) { t.username = string(f, kAXValueAttribute) ?? "" }
        }
        var host: String?
        if let web {
            if let url = value(web, "AXURL"), CFGetTypeID(url) == CFURLGetTypeID() { host = (url as! URL).host }
            if t.username.isEmpty {
                // the username is the filled-in field just before the password field (email, phone or name)
                let fields = inOrder(web).filter { isTextField($0) || isSecure($0) }
                let pw = fields.firstIndex(where: isSecure) ?? fields.count
                t.username = fields[..<pw].reversed().compactMap { f -> String? in
                    let v = (string(f, kAXValueAttribute) ?? "").trimmingCharacters(in: .whitespaces)
                    return v.isEmpty ? nil : v
                }.first ?? ""
            }
        }
        if host == nil, let win = element(root, kAXFocusedWindowAttribute) {
            // no URL from the page: read the browser's address bar
            for f in inOrder(win, budget: 1500) where isTextField(f) {
                let v = (string(f, kAXValueAttribute) ?? "").trimmingCharacters(in: .whitespaces)
                guard !v.isEmpty, !v.contains(" "), v.contains(".") else { continue }
                if let h = URL(string: v.contains("://") ? v : "https://" + v)?.host, h.contains(".") { host = h; break }
            }
        }
        if let host { t.site = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host }
        return t
    }

    private static func isSecure(_ e: AXUIElement) -> Bool { string(e, kAXSubroleAttribute) == "AXSecureTextField" }
    private static func isTextField(_ e: AXUIElement) -> Bool {
        ["AXTextField", "AXComboBox"].contains(string(e, kAXRoleAttribute) ?? "") && !isSecure(e)
    }

    /// Depth-first in document order (so "the field before the password" means what you see), capped for huge pages.
    private static func inOrder(_ root: AXUIElement, budget: Int = 4000) -> [AXUIElement] {
        var out: [AXUIElement] = [], stack = [root]
        while let n = stack.popLast(), out.count < budget {
            out.append(n)
            if let kids = value(n, kAXChildrenAttribute) as? [AXUIElement] { stack.append(contentsOf: kids.reversed()) }
        }
        return out
    }

    private static func value(_ e: AXUIElement, _ name: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
    }
    private static func string(_ e: AXUIElement, _ name: String) -> String? { value(e, name) as? String }
    private static func element(_ e: AXUIElement, _ name: String) -> AXUIElement? {
        guard let v = value(e, name), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        return (v as! AXUIElement)
    }

    /// Breadth-first, capped so a huge page can't stall the shortcut.
    private static func find(_ root: AXUIElement, budget: Int = 3000, where match: (AXUIElement) -> Bool) -> AXUIElement? {
        var queue = [root], seen = 0
        while !queue.isEmpty, seen < budget {
            let n = queue.removeFirst(); seen += 1
            if match(n) { return n }
            if let kids = value(n, kAXChildrenAttribute) as? [AXUIElement] { queue += kids }
        }
        return nil
    }
}

/// Site, username, password; Return saves.
struct QuickSaveView: View {
    @EnvironmentObject private var qs: QuickSave
    @State private var show = false
    @FocusState private var focus: Int?

    var body: some View {
        let isNew = qs.existing == nil
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                LetterBadge(text: qs.login.site, tone: .blue).frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isNew ? "Save Login" : "Update Login").font(.ds(22, .bold))
                    Text(isNew ? "Read from the page you were on" : "Already saved. This replaces its password.")
                        .font(.ds(12)).foregroundStyle(DS.muted)
                }
            }
            Field(label: "Website or app", text: $qs.login.site, prompt: "example.com").focused($focus, equals: 0)
            Field(label: "Username or email", text: $qs.login.username, prompt: "you@example.com").focused($focus, equals: 1)
            Field(label: "Password", text: $qs.login.password, prompt: "Type it once", mono: show, secure: !show) {
                RevealButton(show: $show)
            }
            .focused($focus, equals: 2)
            HStack {
                StrengthMeter(score: Strength.score(qs.login.password)).opacity(qs.login.password.isEmpty ? 0 : 1)
                Spacer()
                Button("Generate") { qs.generate(); show = true }.buttonStyle(.pill(.lime, height: 38))
            }
            Spacer(minLength: 0)
            ActionBar(title: qs.willType ? "Save & Fill" : "Save Login", leadingSymbol: "xmark", leadingLabel: "Cancel (esc)",
                      leadingAction: { qs.close() }, action: { qs.save() })
                .disabled(!qs.canSave)
            Text(qs.willType ? "Also types it into the page's password field" : "Saved only in this Mac's vault")
                .font(.ds(11)).foregroundStyle(DS.muted).frame(maxWidth: .infinity)
        }
        .padding(22)
        .frame(width: 480, height: 560)
        .floatingWindow(DS.sheet)
        .onAppear {
            // Jump to the first thing still missing.
            focus = qs.login.site.isEmpty ? 0 : qs.login.username.isEmpty && !qs.target.passwordField ? 1 : 2
        }
    }
}
