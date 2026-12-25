import SwiftUI
import AppKit

/// `Tessera --screenshots <dir>`: renders each section with a made-up vault into PNGs for the README.
/// Never reads or writes the real vault or the Keychain.
enum Screenshots {
    @MainActor static func run(to dir: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        let store = Store()
        store.showDemo(demoVault)
        let ui = UIState()
        ui.note = demoVault.notes.first?.id
        ui.card = demoVault.cards.first?.id
        ui.login = demoVault.logins.first?.id
        ui.code = demoVault.otps.first?.id

        let clips = ClipStore(preview: demoClips, limit: 200)
        ui.clip = demoClips.first?.id

        let root = RootView().environmentObject(store).environmentObject(clips).environmentObject(ui)
        for dark in [false, true] {
            let host = stage(root, size: NSSize(width: 1320, height: 840), dark: dark)
            for route in Route.allCases {
                ui.route = route
                shoot(host, "\(dir)/\(route.rawValue)\(dark ? "-dark" : "").png")
            }
        }
        func window<V: View>(_ v: V, _ name: String, dark: Bool = false) {
            shoot(stage(v.padding(40).background(dark ? Color(white: 0.2) : Color(red: 0.82, green: 0.84, blue: 0.87)), dark: dark), "\(dir)/\(name).png")
        }
        window(ClipPanelView(store: clips, model: ClipPanelModel(), choose: { _, _ in }), "clip-window")
        window(SettingsView(store: clips, onShortcutChange: { _ in }, openPanel: {}, close: {}).clipShape(.rect(cornerRadius: 36)), "settings")
        if CommandLine.arguments.contains("--all") {   // everything else, for checking the design
            window(CardForm(card: demoVault.cards[1], onSave: { _ in }), "form-card")
            window(LoginForm(login: demoVault.logins[5], onSave: { _ in }), "form-key", dark: true)
            window(CodeForm(onSave: { _ in }), "form-code")
            window(SyncSheet().environmentObject(store), "sync")
            window(SyncSheet(receiving: true).environmentObject(store), "sync-receive")
            window(LockView(lock: AppLock.shared).frame(width: 1020, height: 680), "lock")
            AutoType.shared.preview(store); window(PickerView().environmentObject(AutoType.shared), "fill-login")
            QuickSave.shared.login = Login(site: "github.com", username: "maya.chen", password: "v7#Lq!m2Rz@p9Xw$Tk4e")
            window(QuickSaveView().environmentObject(QuickSave.shared), "save-login")
            for r in Route.allCases where r != .home {
                window(EmptySection(route: r).environmentObject(store).environmentObject(ui).frame(width: 640, height: 420).background(DS.background), "empty-\(r.rawValue)")
            }
        }
    }

    private static func stage<V: View>(_ view: V, size: NSSize? = nil, dark: Bool) -> NSView {
        let host = NSHostingView(rootView: view.environment(\.colorScheme, dark ? .dark : .light))
        host.frame = NSRect(origin: .zero, size: size ?? host.fittingSize)
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -10000, y: -10000), size: host.frame.size),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        window.orderFrontRegardless()
        return host
    }

    private static func shoot(_ host: NSView, _ path: String) {
        RunLoop.main.run(until: Date().addingTimeInterval(2.6))   // let layout and transitions settle
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        print("wrote \(path)")
    }

    private static let demoClips: [Clip] = [
        ("Launch day is Friday 🚀 Can you send the final icon by Thursday evening?", "com.apple.MobileSMS", 0.5, false),
        ("#FF6B3D", "com.apple.Notes", 3, false),
        ("https://developer.apple.com/design", "com.apple.Safari", 7, false),
        ("const greet = (name) => `Hello, ${name}! 👋`;", "com.apple.Terminal", 15, false),
        ("hello@example.com", "com.apple.mail", 40, true),
        ("1,299.00", "com.apple.Notes", 120, false),
        ("#5B8CFF", "com.apple.Notes", 180, false),
        ("Thanks so much! I'll review it tonight and get back to you first thing tomorrow.", "com.apple.MobileSMS", 1560, true),
    ].map { Clip(text: $0.0, date: .now.addingTimeInterval(-60 * $0.2), pinned: $0.3, app: $0.1) }

    static let demoVault: Vault = {
        var v = Vault()
        let now = Date()
        let day = 86_400.0
        v.notes = [
            Note(title: "Lisbon trip budget", body: "Flights 2*289=578\nHotel 4*112=448\nTram pass 2*27=54\nFood 5*45=225\n\nTotal 578+448+54+225=1305\nPer person 1305/2=652.5", updated: now),
            Note(title: "Sourdough schedule", body: "Feed starter at 8am\nMix dough 1pm, fold every 30 min\nShape 5pm, fridge overnight\nBake 250°C, 20 min lid on + 25 off", updated: now.addingTimeInterval(-day)),
            Note(title: "Router & Wi-Fi", body: "Network: Maple-House-5G\nAdmin page 192.168.1.1\nGuest network for visitors only", updated: now.addingTimeInterval(-2 * day)),
            Note(title: "Gift ideas", body: "Mum: pottery class\nSam: climbing shoes (size 43)\nNina: noise-cancelling headphones", updated: now.addingTimeInterval(-5 * day)),
            Note(title: "Book list", body: "Project Hail Mary\nThe Pragmatic Programmer\nTomorrow, and Tomorrow, and Tomorrow", updated: now.addingTimeInterval(-9 * day)),
        ]
        v.cards = [
            Card(nickname: "Travel", holder: "MAYA CHEN", number: "4242 4242 4242 4242", expiry: "12/29", cvv: "123", style: 0),
            Card(nickname: "Everyday", holder: "MAYA CHEN", number: "5555 5555 5555 4444", expiry: "08/28", cvv: "456", style: 1),
            Card(nickname: "Business", holder: "MAYA CHEN", number: "3782 822463 10005", expiry: "03/27", cvv: "7890", style: 2),
            Card(nickname: "Groceries", holder: "MAYA CHEN", number: "6011 1111 1111 1117", expiry: "05/30", cvv: "321", style: 3),
        ]
        let shared = "Tide&Lantern!Fox92"   // one strong password on two sites, to show the REUSED stamp
        v.logins = [
            Login(site: "github.com", username: "maya.chen", password: "v7#Lq!m2Rz@p9Xw$Tk4e", updated: now),
            Login(site: "google.com", username: "maya.chen@gmail.com", password: "Gr8&ocean#Lamp!river42", updated: now),
            Login(site: "netflix.com", username: "maya.chen@gmail.com", password: shared, updated: now),
            Login(site: "spotify.com", username: "maya.chen@gmail.com", password: shared, updated: now),
            Login(site: "figma.com", username: "maya@studio.dev", password: "pX9!vQ2#wL7&mR4zK", updated: now),
            Login(site: "dropbox.com", username: "maya@studio.dev", password: "summer2024", updated: now),
            Login(site: "notion.so", username: "maya@studio.dev", password: "Quiet-Harbor-71-Plum!", updated: now),
        ]
        v.otps = [
            OTPAccount(issuer: "GitHub", account: "maya.chen", secret: "JBSWY3DPEHPK3PXP"),
            OTPAccount(issuer: "Google", account: "maya.chen@gmail.com", secret: "KRSXG5CTMVRXEZLU"),
            OTPAccount(issuer: "AWS", account: "maya@studio.dev", secret: "GEZDGNBVGY3TQOJQ"),
            OTPAccount(issuer: "Figma", account: "maya@studio.dev", secret: "MFRGGZDFMZTWQ2LK"),
        ]
        return v
    }()
}
