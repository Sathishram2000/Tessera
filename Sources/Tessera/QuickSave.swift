import SwiftUI
import AppKit
import Carbon.HIToolbox

// MARK: - Quick save: press ⌥⌘S on a login page, Tessera reads the site and email from the screen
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
        guard let store, store.unlocked else { NSSound.beep(); return }
        AutoType.shared.close()
        let trusted = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        target = trusted ? Self.capture() : Target(site: NSWorkspace.shared.frontmostApplication?.localizedName ?? "")
        login = Login(site: target.site, username: target.username)
        generated = ""

        let p = PickerPanel(contentRect: NSRect(x: 0, y: 0, width: 480, height: 400),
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
        if !trusted { store.flash("Allow Tessera in Privacy & Security › Accessibility so ⌥⌘S can read the page") }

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

    static func capture() -> Target {
        var t = Target()
        guard let app = NSWorkspace.shared.frontmostApplication else { return t }
        t.site = app.localizedName ?? ""
        let root = AXUIElementCreateApplication(app.processIdentifier)
        // Chromium browsers (Chrome, Edge, Brave, Arc) only expose the page to assistive apps when asked.
        AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, kCFBooleanTrue)

        let focused = element(root, kAXFocusedUIElementAttribute)
        if let f = focused {
            t.passwordField = string(f, kAXSubroleAttribute) == "AXSecureTextField"
            if !t.passwordField, ["AXTextField", "AXComboBox"].contains(string(f, kAXRoleAttribute) ?? "") {
                t.username = string(f, kAXValueAttribute) ?? ""
            }
        }
        // The page: walk up from the focused field, else search the front window.
        var web: AXUIElement?
        var node = focused
        while let n = node, web == nil {
            if string(n, kAXRoleAttribute) == "AXWebArea" { web = n }
            node = element(n, kAXParentAttribute)
        }
        if web == nil, let win = element(root, kAXFocusedWindowAttribute) {
            web = find(win) { string($0, kAXRoleAttribute) == "AXWebArea" }
        }
        if let web {
            if let url = value(web, "AXURL"), CFGetTypeID(url) == CFURLGetTypeID(), let host = (url as! URL).host {
                t.site = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
            }
            if t.username.isEmpty,   // standing in the password field: the email is usually the field above it
               let field = find(web, where: { string($0, kAXRoleAttribute) == "AXTextField"
                                               && string($0, kAXSubroleAttribute) != "AXSecureTextField"
                                               && (string($0, kAXValueAttribute) ?? "").contains("@") }) {
                t.username = string(field, kAXValueAttribute) ?? ""
            }
        }
        return t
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

/// Glass panel matching the auto-type picker: site, username, password, Return saves.
struct QuickSaveView: View {
    @EnvironmentObject private var qs: QuickSave
    @State private var show = false
    @FocusState private var focus: Int?
    private let tint = Route.passwords.tint

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Monogram(name: qs.login.site.isEmpty ? "?" : qs.login.site, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(qs.existing == nil ? "Save login" : "Update login").font(.system(size: 18, weight: .semibold))
                    Text(qs.existing == nil ? "Read from the page you were on" : "You already have this one — saving replaces its password")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }

            GlassField(label: "Website or app", text: $qs.login.site, prompt: "example.com", tint: tint)
                .focused($focus, equals: 0)
            GlassField(label: "Username or email", text: $qs.login.username, prompt: "you@example.com", tint: tint)
                .focused($focus, equals: 1)
            GlassField(label: "Password", text: $qs.login.password, prompt: "Type it once", mono: show, secure: !show, tint: tint) {
                Button { show.toggle() } label: { Image(systemName: show ? "eye.slash" : "eye") }.buttonStyle(.borderless)
            }
            .focused($focus, equals: 2)

            HStack {
                StrengthBar(score: Strength.score(qs.login.password)).opacity(qs.login.password.isEmpty ? 0 : 1)
                Spacer()
                Button("Generate", systemImage: "wand.and.stars") { qs.generate(); show = true }.buttonStyle(.glass)
            }

            Spacer(minLength: 0)
            HStack(spacing: 14) {
                Label(qs.willType ? "Also types it into the page's password field" : "Saved only in this Mac's vault",
                      systemImage: "lock.fill")
                Spacer()
                Text("esc")
                Button(qs.willType ? "Save & Fill" : "Save") { qs.save() }
                    .buttonStyle(.glassProminent).tint(tint).disabled(!qs.canSave)
            }
            .font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .padding(22)
        .frame(width: 480, height: 400)
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.18), lineWidth: 1))
        .onAppear {
            // Jump to the first thing still missing.
            focus = qs.login.site.isEmpty ? 0 : qs.login.username.isEmpty && !qs.target.passwordField ? 1 : 2
        }
    }
}
