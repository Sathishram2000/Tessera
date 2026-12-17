import SwiftUI
import AppKit

@main
enum Entry {
    static func main() {
        if CommandLine.arguments.contains("--selftest") { SelfTest.run(); return }
        if let i = CommandLine.arguments.firstIndex(of: "--sync-vector"), i + 1 < CommandLine.arguments.count {
            Sync.writeVector(to: CommandLine.arguments[i + 1]); return
        }
        if let i = CommandLine.arguments.firstIndex(of: "--screenshots"), i + 1 < CommandLine.arguments.count {
            Screenshots.run(to: CommandLine.arguments[i + 1]); return
        }
        NSApplication.shared.setActivationPolicy(.regular)
        TesseraApp.main()
    }
}

struct TesseraApp: App {
    @StateObject private var store = Store()
    @StateObject private var ui = UIState()
    @ObservedObject private var lock = AppLock.shared

    var body: some Scene {
        WindowGroup {
            Group {
                // the vault isn't even in the view tree until Touch ID / the password lets you in
                if lock.open { RootView() } else { LockView(lock: lock) }
            }
                .environmentObject(store)
                .environmentObject(ui)
                .frame(minWidth: 1020, minHeight: 680)
        }
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)
        .defaultSize(width: 1320, height: 840)
    }
}

enum Sheet: Identifiable {
    case card(Card), login(Login), code, sync
    var id: String {
        switch self {
        case .card(let c): "card-\(c.id)"
        case .login(let l): "login-\(l.id)"
        case .code: "code"
        case .sync: "sync"
        }
    }
}

/// Navigation + selection state shared between Home and the sections.
final class UIState: ObservableObject {
    @Published var route: Route = .home
    @Published var query = ""
    @Published var sheet: Sheet?
    @Published var note: UUID?
    @Published var card: UUID?
    @Published var login: UUID?
    @Published var code: UUID?

    func go(_ r: Route) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { route = r }
    }
}

extension Store {
    func newNote(_ ui: UIState) {
        let n = Note()
        upsert(n, in: \.notes)
        ui.note = n.id
        ui.go(.notes)
    }

    func count(_ r: Route) -> Int {
        switch r {
        case .home: vault.notes.count + vault.cards.count + vault.logins.count + vault.otps.count
        case .notes: vault.notes.count
        case .cards: vault.cards.count
        case .passwords: vault.logins.count
        case .codes: vault.otps.count
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        ZStack {
            Halftone()
            VStack(alignment: .leading, spacing: 26) {
                TopBar()
                Group {
                    if ui.route == .home { HomePage() } else { SectionPage(route: ui.route) }
                }
                .id(ui.route)
                .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 14)), removal: .opacity))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .padding(.horizontal, 30).padding(.top, 54).padding(.bottom, 26)
        }
        .ignoresSafeArea()
        .scrollIndicators(.never)
        .onChange(of: ui.route) { old, _ in ui.query = ""; if old == .notes { dropIfBlank(ui.note) } }
        .onChange(of: ui.note) { old, _ in dropIfBlank(old) }
        .onAppear { store.load(); AutoType.shared.start(store) }
        .sheet(item: $ui.sheet) { s in
            switch s {
            case .card(let c): CardForm(card: c) { store.upsert($0, in: \.cards); ui.card = $0.id }
            case .login(let l): LoginForm(login: l) { store.upsert($0, in: \.logins); ui.login = $0.id }
            case .code: CodeForm { store.upsert($0, in: \.otps); ui.code = $0.id }
            case .sync: SyncSheet()
            }
        }
        .overlay {
            if !store.unlocked {
                ZStack {
                    Halftone()
                    Panel(tag: "Unlocking", pad: 30) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("UNLOCKING YOUR VAULT…").font(.display(30))
                            ProgressView().controlSize(.small)
                            Bubble(text: "If macOS asks for Keychain access, choose “Always Allow”.")
                        }
                    }
                    .frame(width: 440).fixedSize(horizontal: false, vertical: true)
                }
                .ignoresSafeArea()
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.3), value: store.unlocked)
        .overlay(alignment: .bottom) {
            if let t = store.toast {
                Label(t.uppercased(), systemImage: "checkmark.circle.fill")
                    .font(.display(17)).foregroundStyle(Ink.ink)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .comicBox(Ink.yellow)
                    .padding(.bottom, 30)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: store.toast)
    }

    /// A note left completely blank is never useful.
    private func dropIfBlank(_ id: UUID?) {
        guard let id, let n = store.vault.notes.first(where: { $0.id == id }),
              n.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              n.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        store.delete(n, in: \.notes)
    }
}
