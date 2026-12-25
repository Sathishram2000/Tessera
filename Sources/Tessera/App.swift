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
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @StateObject private var ui = UIState()
    @ObservedObject private var lock = AppLock.shared

    var body: some Scene {
        WindowGroup {
            Group {
                // the vault isn't even in the view tree until Touch ID / the password lets you in
                if lock.open { RootView() } else { LockView(lock: lock) }
            }
                .environmentObject(delegate.store)
                .environmentObject(delegate.clips)
                .environmentObject(ui)
                .frame(minWidth: 1120, minHeight: 680)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1320, height: 840)
        .commands {
            CommandGroup(replacing: .appSettings) { Button("Settings…") { AppDelegate.showSettings() }.keyboardShortcut(",") }
        }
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

/// A delete waiting for a yes.
struct Confirm {
    let title: String, message: String
    var button = "Delete"
    let action: () -> Void
}

/// Navigation + selection state shared between Home and the sections.
final class UIState: ObservableObject {
    @Published var route: Route = .home
    @Published var query = ""
    @Published var sheet: Sheet?
    @Published var confirm: Confirm?
    @Published var note: UUID?
    @Published var card: UUID?
    @Published var login: UUID?
    @Published var code: UUID?
    @Published var clip: UUID?

    /// Sections further along the strip slide in from the right, earlier ones come back from the left.
    func go(_ r: Route) {
        guard r != route, !covered else { return }
        PageSlide.forward = r.order > route.order
        withAnimation(.ease(0.5)) { route = r }
    }
    /// A sheet or dialog is up, so the page beneath must not react.
    var covered: Bool { sheet != nil || confirm != nil }

    func confirmDelete(_ kind: String, _ name: String, action: @escaping () -> Void) {
        confirm = Confirm(title: "Delete this \(kind)?", message: "“\(name)” will be gone for good.", action: action)
    }

    private func path(_ r: Route) -> ReferenceWritableKeyPath<UIState, UUID?> {
        switch r {
        case .notes: \.note
        case .cards: \.card
        case .passwords: \.login
        case .clips: \.clip
        default: \.code
        }
    }
    func selected(in r: Route) -> UUID? { self[keyPath: path(r)] }
    func select(_ id: UUID, in r: Route) {
        guard selected(in: r) != id else { return }
        PageSlide.forward = true
        withAnimation(.ease(0.5)) { self[keyPath: path(r)] = id }
    }
}

extension Store {
    func newNote(_ ui: UIState) {
        let n = Note()
        upsert(n, in: \.notes)
        ui.note = n.id
        ui.go(.notes)
    }

    /// Vault items in a section; Home counts them all. Clips aren't part of the vault.
    func count(_ r: Route) -> Int {
        switch r {
        case .home: vault.notes.count + vault.cards.count + vault.logins.count + vault.otps.count
        case .notes: vault.notes.count
        case .cards: vault.cards.count
        case .passwords: vault.logins.count
        case .codes: vault.otps.count
        case .clips: 0
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        ZStack {
            DS.background
            VStack(spacing: 0) {
                TopBar().padding(.horizontal, 26).padding(.top, 40).padding(.bottom, 18).enter(0, 0.5, y: -16)
                ZStack {
                    Group {
                        if ui.route == .home { HomePage() } else { SectionPage(route: ui.route) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(DS.background)
                    .id(ui.route)
                    .transition(.page)
                    .zIndex(Double(ui.route.order))   // the deeper page always lies on top
                }
                .clipped()
            }
            .blur(radius: ui.covered ? 4 : 0)
            .disabled(ui.covered)   // also takes the keyboard away from it
            .accessibilityHidden(ui.covered)
            .animation(.easeOut(duration: 0.25), value: ui.covered)

            SheetHost(item: ui.sheet, close: { ui.sheet = nil }) { sheet($0) }
            ConfirmHost(confirm: $ui.confirm)
        }
        .ignoresSafeArea()
        .foregroundStyle(DS.text)
        .scrollIndicators(.never)
        .respectReduceMotion()
        .onChange(of: ui.route) { old, _ in ui.query = ""; if old == .notes { dropIfBlank(ui.note) } }
        .onChange(of: ui.note) { old, _ in dropIfBlank(old) }
        .onAppear { store.load() }
        .overlay {
            if !store.unlocked {
                VStack(spacing: 16) {
                    CircleIcon(symbol: "lock.open", tone: .blue, size: 92).pulse(DS.blue, reach: 20)
                    Text("Unlocking your vault…").font(.ds(32, .bold))
                    Text("If macOS asks for Keychain access, choose “Always Allow”.").font(.ds(14)).foregroundStyle(DS.muted)
                    ProgressView().controlSize(.small)
                }
                .foregroundStyle(DS.text)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DS.background)
                .ignoresSafeArea()
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.3), value: store.unlocked)
        .overlay(alignment: .top) {
            if let t = store.toast {
                HStack(spacing: 12) {
                    CircleIcon(symbol: "checkmark", tone: .lime, size: 36)
                    Text(t).font(.ds(15, .bold)).foregroundStyle(DS.lime).lineLimit(2)
                }
                .padding(.leading, 7).padding(.trailing, 22).frame(minHeight: 50)
                .background(Color(hex: "#1F2A00")!, in: Capsule(style: .circular))
                .overlay { Capsule(style: .circular).strokeBorder(Color(hex: "#4A5D00")!) }
                .shadow(color: .black.opacity(0.25), radius: 14, y: 8)
                .padding(.top, 20)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(DS.spring, value: store.toast)
    }

    @ViewBuilder private func sheet(_ s: Sheet) -> some View {
        switch s {
        case .card(let c): CardForm(card: c) { store.upsert($0, in: \.cards); ui.card = $0.id }
        case .login(let l): LoginForm(login: l) { store.upsert($0, in: \.logins); ui.login = $0.id }
        case .code: CodeForm { store.upsert($0, in: \.otps); ui.code = $0.id }
        case .sync: SyncSheet()
        }
    }

    /// A note left completely blank is never useful.
    private func dropIfBlank(_ id: UUID?) {
        guard let id, let n = store.vault.notes.first(where: { $0.id == id }),
              n.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              n.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        store.delete(n, in: \.notes)
    }
}
