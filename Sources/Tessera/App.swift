import SwiftUI
import AppKit

@main
enum Entry {
    static func main() {
        if CommandLine.arguments.contains("--selftest") { SelfTest.run(); return }
        if let i = CommandLine.arguments.firstIndex(of: "--sync-vector"), i + 1 < CommandLine.arguments.count {
            Sync.writeVector(to: CommandLine.arguments[i + 1]); return
        }
        NSApplication.shared.setActivationPolicy(.regular)
        TesseraApp.main()
    }
}

struct TesseraApp: App {
    @StateObject private var store = Store()
    @StateObject private var ui = UIState()

    var body: some Scene {
        WindowGroup {
            RootView()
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
    @Published var homeFocus: Route = .notes
    @Published var query = ""
    @Published var searching = false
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
            LivingBackground(route: ui.route == .home ? ui.homeFocus : ui.route)

            Group {
                if ui.route == .home {
                    HomeView()
                } else {
                    SectionScaffold(route: ui.route) {
                        if store.count(ui.route) == 0 {
                            EmptySection(route: ui.route)
                        } else {
                            switch ui.route {
                            case .notes: NotesPage()
                            case .cards: CardsPage()
                            case .passwords: PasswordsPage()
                            default: CodesPage()
                            }
                        }
                    }
                }
            }
            .id(ui.route)
            .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.97)), removal: .opacity))
        }
        .ignoresSafeArea()
        // Glass panels are rounded; a system scroll bar on their edge looks broken, so hide them app-wide.
        .scrollIndicators(.never)
        .overlay(alignment: .bottom) { Dock().padding(.bottom, 22) }
        .onChange(of: ui.route) { ui.query = ""; ui.searching = false }
        .onAppear { AutoType.shared.start(store) }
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
                    LivingBackground(route: .home)
                    VStack(spacing: 14) {
                        ProgressView().controlSize(.large)
                        Text("Unlocking your vault…").font(.system(size: 17, weight: .semibold))
                        Text("If macOS asks for Keychain access, choose “Always Allow”.")
                            .font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    .padding(36)
                    .glassPanel(30)
                }
                .ignoresSafeArea()
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.3), value: store.unlocked)
        .overlay(alignment: .bottom) {
            if let t = store.toast {
                Label(t, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 18).padding(.vertical, 11)
                    .glassEffect(.regular, in: .capsule)
                    .padding(.bottom, 100)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: store.toast)
    }
}

/// Editorial header for a section; the page fills the rest above the dock.
struct SectionScaffold<Content: View>: View {
    let route: Route
    @ViewBuilder var content: Content
    @EnvironmentObject private var store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(route.title).font(.system(size: 46, weight: .bold))
                if store.count(route) > 0 {
                    Text("\(store.count(route))").font(.system(size: 46, weight: .light)).foregroundStyle(.tertiary)
                        .contentTransition(.numericText())
                }
            }
            .padding(.horizontal, 48)
            content
        }
        .padding(.top, 52)
        .padding(.bottom, 92)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Dock

/// Floating Liquid Glass dock: section tabs with a sliding selection, a search orb that
/// morphs into a field, and a tinted add button.
struct Dock: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState
    @Namespace private var ns
    @FocusState private var searchFocused: Bool

    var body: some View {
        GlassEffectContainer(spacing: 14) {
            HStack(spacing: 14) {
                HStack(spacing: 2) {
                    ForEach(Array(Route.allCases.enumerated()), id: \.element) { i, r in tab(r, key: i + 1) }
                }
                .padding(5)
                .glassEffect(.regular.interactive(), in: .capsule)

                if ui.searching {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField(ui.route == .home ? "Search everything" : "Search \(ui.route.title.lowercased())", text: $ui.query)
                            .textFieldStyle(.plain)
                            .focused($searchFocused)
                            .onSubmit {}
                            .onExitCommand { closeSearch() }
                        Button { closeSearch() } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                            .buttonStyle(.plain)
                    }
                    .font(.system(size: 14))
                    .padding(.horizontal, 16)
                    .frame(width: 280, height: 46)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .glassEffectID("search", in: ns)
                    .onAppear { searchFocused = true }
                } else {
                    Button { withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { ui.searching = true } } label: {
                        Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .semibold))
                            .frame(width: 46, height: 46).contentShape(.circle)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .glassEffectID("search", in: ns)
                    .keyboardShortcut("f")
                    .help("Search (⌘F)")
                }

                addButton
            }
        }
    }

    private func tab(_ r: Route, key: Int) -> some View {
        let selected = ui.route == r
        return Button { ui.go(r) } label: {
            HStack(spacing: 7) {
                Image(systemName: r.symbol).font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(selected ? AnyShapeStyle(r.tint) : AnyShapeStyle(.primary.opacity(0.75)))
                if selected {
                    Text(r.title).font(.system(size: 13, weight: .semibold))
                        .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
                }
            }
            .padding(.horizontal, selected ? 16 : 13)
            .frame(height: 36)
            .background {
                if selected {
                    Capsule().fill(r.tint.opacity(0.2))
                        .overlay(Capsule().strokeBorder(r.tint.opacity(0.35), lineWidth: 0.8))
                        .matchedGeometryEffect(id: "selection", in: ns)
                }
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(KeyEquivalent(Character("\(key)")), modifiers: .command)
        .help("\(r.title) (⌘\(key))")
    }

    @ViewBuilder private var addButton: some View {
        let label = Image(systemName: "plus").font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
            .frame(width: 46, height: 46).contentShape(.circle)
        Group {
            switch ui.route {
            case .home:
                Menu {
                    Button("New Note", systemImage: Route.notes.symbol) { store.newNote(ui) }
                    Button("Add Card", systemImage: Route.cards.symbol) { ui.sheet = .card(Card(style: store.vault.cards.count)) }
                    Button("Add Password", systemImage: Route.passwords.symbol) { ui.sheet = .login(Login()) }
                    Button("Add Code", systemImage: Route.codes.symbol) { ui.sheet = .code }
                } label: { label }
                .menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain)
            default:
                Button(action: add) { label }.buttonStyle(.plain).keyboardShortcut("n")
            }
        }
        .glassEffect(.regular.tint(ui.route.tint.opacity(0.85)).interactive(), in: .circle)
        .help("Add")
    }

    private func add() {
        switch ui.route {
        case .notes: store.newNote(ui)
        case .cards: ui.sheet = .card(Card(style: store.vault.cards.count))
        case .passwords: ui.sheet = .login(Login())
        default: ui.sheet = .code
        }
    }

    private func closeSearch() {
        ui.query = ""
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { ui.searching = false }
    }
}

/// An empty section shows its Home object, centred and waiting, instead of empty panels.
struct EmptySection: View {
    let route: Route

    var body: some View {
        VStack(spacing: 30) {
            Group {
                switch route {
                case .notes: PaperObject(w: 380, h: 300)
                case .cards: WalletObject(w: 380, h: 300)
                case .passwords: KeyringObject(w: 380, h: 300)
                default: CodesObject(w: 380, h: 300)
                }
            }
            .modifier(Tilt())
            VStack(spacing: 8) {
                Text(title).font(.system(size: 22, weight: .semibold))
                Text(message).font(.system(size: 14)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).frame(maxWidth: 400)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 30)
    }

    private var title: String {
        switch route {
        case .notes: "Nothing written yet"
        case .cards: "Your wallet is empty"
        case .passwords: "No keys on the ring"
        default: "No codes yet"
        }
    }

    private var message: String {
        switch route {
        case .notes: "Notes are encrypted the moment you type. Press ⌘N or Start writing."
        case .cards: "Cards stay on this Mac — flip one to reveal its number and security code."
        case .passwords: "Save logins and Tessera will flag weak or reused passwords."
        default: "Tap the dial, then paste the otpauth:// link or setup key a site gives you for two-factor sign-in."
        }
    }
}
