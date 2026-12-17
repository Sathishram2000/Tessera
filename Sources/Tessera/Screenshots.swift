import SwiftUI
import AppKit

/// `Tessera --screenshots <dir>`: renders each section with a made-up vault into PNGs for the README.
/// Never reads or writes the real vault or the Keychain.
enum Screenshots {
    static func run(to dir: String) {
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

        let size = NSSize(width: 1320, height: 840)
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -10000, y: -10000), size: size),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .aqua)
        let host = NSHostingView(rootView: RootView().environmentObject(store).environmentObject(ui))
        host.frame = NSRect(origin: .zero, size: size)
        window.contentView = host
        window.orderFrontRegardless()

        for route in Route.allCases {
            ui.route = route
            RunLoop.main.run(until: Date().addingTimeInterval(1.2))   // let layout and transitions settle
            host.layoutSubtreeIfNeeded()
            guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { continue }
            host.cacheDisplay(in: host.bounds, to: rep)
            let path = (dir as NSString).appendingPathComponent("\(route.rawValue).png")
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            print("wrote \(path)")
        }
    }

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
