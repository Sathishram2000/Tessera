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
        v.notes = [
            Note(title: "Trip budget", body: "Flights 2*240=480\nHotel 3*95=285\nFood 6*30=180\n\nTotal 480+285+180=945", updated: now),
            Note(title: "Wi-Fi at the cabin", body: "Network: PineLodge\nRouter is behind the bookshelf.", updated: now.addingTimeInterval(-86_400)),
            Note(title: "Gift ideas", body: "Mum — pottery class\nSam — climbing shoes", updated: now.addingTimeInterval(-3 * 86_400)),
        ]
        v.cards = [
            Card(nickname: "Travel", holder: "ALEX MORGAN", number: "4242 4242 4242 4242", expiry: "12/29", cvv: "123", style: 0),
            Card(nickname: "Groceries", holder: "ALEX MORGAN", number: "5555 5555 5555 4444", expiry: "08/28", cvv: "456", style: 1),
            Card(nickname: "Backup", holder: "ALEX MORGAN", number: "3782 822463 10005", expiry: "03/27", cvv: "7890", style: 2),
        ]
        v.logins = [
            Login(site: "github.com", username: "alex@example.com", password: "v7#Lq!m2Rz@p9Xw$Tk4e", updated: now),
            Login(site: "mail.example.com", username: "alex@example.com", password: "summer2024", updated: now),
            Login(site: "shop.example.com", username: "alex", password: "summer2024", updated: now),
            Login(site: "bank.example.com", username: "alex.morgan", password: "Gr8&ocean#Lamp!river42", updated: now),
        ]
        v.otps = [
            OTPAccount(issuer: "GitHub", account: "alex@example.com", secret: "JBSWY3DPEHPK3PXP"),
            OTPAccount(issuer: "Example Mail", account: "alex@example.com", secret: "KRSXG5CTMVRXEZLU"),
            OTPAccount(issuer: "Cloud", account: "alex", secret: "GEZDGNBVGY3TQOJQ"),
        ]
        return v
    }()
}
