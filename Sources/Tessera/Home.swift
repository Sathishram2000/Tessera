import SwiftUI

// MARK: - Top bar: home, the black strip of sections, search, sync, settings, add

struct TopBar: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState
    @FocusState private var searchFocused: Bool
    @Namespace private var strip

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(Array(Route.allCases.enumerated()), id: \.element) { i, r in
                    let on = ui.route == r
                    Button { ui.go(r) } label: {
                        HStack(spacing: 7) {
                            Glyph(r.symbol, size: 19)
                            if on { Text(r.title).font(.ds(15, .bold)).fixedSize().transition(.opacity) }
                        }
                        .foregroundStyle(on ? DS.ink : .white)
                        .padding(.horizontal, on ? 16 : 0).frame(minWidth: 44).frame(height: 44)
                        .background {
                            Capsule(style: .circular).fill(DS.control.opacity(on ? 0 : 1))
                            if on { Capsule(style: .circular).fill(DS.lime).matchedGeometryEffect(id: "on", in: strip) }
                        }
                    }
                    .buttonStyle(PressStyle(lift: 1.03, down: 0.9))
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                    .help("\(r.title) (⌘\(i + 1))")
                    .accessibilityLabel(r.title)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(5)
            .background(DS.card, in: Capsule(style: .circular))
            Spacer(minLength: 0)
            SearchField(prompt: ui.route == .home ? "Search everything" : "Search \(ui.route.title.lowercased())", text: $ui.query, height: 50)
                .focused($searchFocused)
                .overlay { Capsule(style: .circular).strokeBorder(DS.blue, lineWidth: 2).opacity(searchFocused ? 1 : 0).animation(.ease(0.25), value: searchFocused) }
                .onExitCommand { ui.query = ""; searchFocused = false }
                .frame(maxWidth: searchFocused || !ui.query.isEmpty ? 340 : 230)
                .animation(.ease(0.35), value: searchFocused)
                .background { Button("") { if !ui.covered { searchFocused = true } }.keyboardShortcut("f").opacity(0).accessibilityHidden(true) }
            CircleButton(symbol: "qrcode", label: "Sync with phone", size: 50) { ui.sheet = .sync }
            CircleButton(symbol: "slider.horizontal.3", label: "Settings (⌘,)", size: 50) { AppDelegate.showSettings() }
            AddButton(size: 50)
        }
    }
}

/// Lime plus: adds to the open section, or asks what to add where that isn't clear.
struct AddButton: View {
    var size: CGFloat
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        if ui.route == .home || ui.route == .clips {
            AddMenu { CircleIcon(symbol: "plus", tone: .lime, size: size) }.fixedSize()
        } else {
            CircleButton(symbol: "plus", label: "Add (⌘N)", tone: .lime, size: size) { if !ui.covered { store.add(in: ui.route, ui) } }.keyboardShortcut("n")
        }
    }
}

struct AddMenu<Label: View>: View {
    @ViewBuilder let label: Label
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        Menu {
            Button("New Note", systemImage: "note.text") { store.newNote(ui) }
            Button("Add Card", systemImage: "creditcard") { store.add(in: .cards, ui) }
            Button("Add Key", systemImage: "key") { store.add(in: .passwords, ui) }
            Button("Add Code", systemImage: "lock.rotation") { store.add(in: .codes, ui) }
        } label: { label }
            .menuStyle(.button).menuIndicator(.hidden).buttonStyle(PressStyle())
            .help("Add").accessibilityLabel("Add")
    }
}

extension Store {
    func add(in r: Route, _ ui: UIState) {
        switch r {
        case .notes: newNote(ui)
        case .cards: ui.sheet = .card(Card(style: vault.cards.count))
        case .passwords: ui.sheet = .login(Login())
        default: ui.sheet = .code
        }
    }
}

extension Vault {
    /// Weak or reused keys.
    var issues: [Login] {
        let reused = reusedIDs
        return logins.filter { Strength.isWeak($0.password) || reused.contains($0.id) }
    }
}

// MARK: - Home

struct HomePage: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var clips: ClipStore
    @EnvironmentObject private var ui: UIState

    var body: some View {
        // Explicit column widths from the window, so long text can never push the page off its edges.
        GeometryReader { geo in
            let gap: CGFloat = 26, inner = geo.size.width - 52
            let left = (inner - gap * 2) * 0.38, col = (inner - gap * 2 - left) / 2
            ScrollView {
                Group {
                    if !ui.query.isEmpty {
                        SearchResults(query: ui.query)
                    } else {
                        HStack(alignment: .top, spacing: gap) {
                            overview.frame(width: left)
                            VStack(alignment: .leading, spacing: 0) { liveCodes; attention }.frame(width: col)
                            VStack(alignment: .leading, spacing: 0) { recent; clipboard }.frame(width: col)
                        }
                    }
                }
                .padding(.horizontal, 26).padding(.top, 8).padding(.bottom, 26)
            }
            .scrollIndicators(.never)
        }
    }

    private var overview: some View {
        let v = store.vault, total = store.count(.home), issues = v.issues.count
        return VStack(alignment: .leading, spacing: 0) {
            HeroCard(caption: "Items in your vault", symbol: "qrcode", label: "Sync with phone", action: { ui.sheet = .sync }) {
                CountUp(total) { Route.home.counted($0) }.font(.ds(42, .semibold)).lineLimit(1).minimumScaleFactor(0.6)
                Text("AES-256 · offline · nothing leaves this Mac").font(.ds(14)).foregroundStyle(Color(white: 0.62))
                if let e = store.loadError { Text(e).font(.ds(12)).foregroundStyle(DS.lime) }
            }
            .frame(height: 164)
            .enter(0.1, 0.7, y: 20, scale: 0.94)

            header("Vault", 0.2)
            HStack(spacing: 14) {
                AddMenu {
                    ActionCard(featured: true, symbol: "plus", small: "Create", big: "New Item", detail: "Note, card, key or code", button: "Create")
                }
                .enter(0.3, 0.7, y: 30)
                Button { ui.login = v.issues.first?.id ?? ui.login; ui.go(.passwords) } label: {
                    ActionCard(featured: false, symbol: "lock.shield", small: "Vault Health", big: issues == 0 ? "All Safe" : "\(issues) to Fix",
                               detail: v.logins.isEmpty ? "No keys saved yet" : "\(Route.passwords.counted(v.logins.count)) checked", button: issues == 0 ? "View Keys" : "Fix Keys")
                }
                .buttonStyle(PressStyle())
                .enter(0.42, 0.7, y: 30)
            }

            if let chart = ChartData.activity(v.notes.map(\.updated) + v.logins.map(\.updated)) {
                header("Activity", 0.45)
                LineChart(data: chart).frame(height: 190).id(chart.marked)
            }
        }
    }

    @ViewBuilder private var liveCodes: some View {
        header("Live Codes", 0.15, detail: store.vault.otps.isEmpty ? nil : "Click to copy", top: 0)
        if store.vault.otps.isEmpty { hint("Add one from a site's two-factor page.", 0.2) }
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            VStack(spacing: 10) {
                ForEach(Array(store.vault.otps.prefix(3).enumerated()), id: \.element.id) { i, a in
                    let code = TOTP.code(secret: a.secret, date: ctx.date, digits: a.digits, period: a.period), left = a.secondsLeft(at: ctx.date)
                    Button { if let code { store.copy(code, label: "\(a.issuer) code") } } label: {
                        SmallRow(index: i, title: a.issuer.isEmpty ? "Account" : a.issuer, subtitle: a.account, letter: a.issuer) {
                            Text(code.map(spaced) ?? "––– –––").font(.ds(18, .bold)).monospacedDigit().contentTransition(.numericText())
                                .animation(.ease(0.5), value: code)
                            TimerRing(left: left, period: a.period).frame(width: 34, height: 34)
                        }
                    }
                    .buttonStyle(PressStyle(lift: 1.01, down: 0.98)).help("Copy code").rise(i + 2)
                }
            }
        }
    }

    @ViewBuilder private var attention: some View {
        let issues = store.vault.issues, reused = store.vault.reusedIDs
        header("Needs Attention", 0.3, detail: "\(issues.count)")
        if issues.isEmpty { hint(store.vault.logins.isEmpty ? "Save your first key and it will be checked here." : "You're all caught up.", 0.3) }
        VStack(spacing: 10) {
            ForEach(Array(issues.prefix(3).enumerated()), id: \.element.id) { i, l in
                let weak = Strength.isWeak(l.password)
                Button { ui.login = l.id; ui.go(.passwords) } label: {
                    SmallRow(index: 2, title: "\(l.site) is \(weak || !reused.contains(l.id) ? "weak" : "reused")",
                             subtitle: weak ? "Easy to guess" : "Same password on another account", symbol: "bell") { EmptyView() }
                }
                .buttonStyle(PressStyle(lift: 1.01, down: 0.98)).rise(i + 3)
            }
        }
    }

    @ViewBuilder private var recent: some View {
        let v = store.vault
        let items: [(date: Date, route: Route, id: UUID, title: String, detail: String)] =
            v.notes.map { ($0.updated, .notes, $0.id, $0.title.isEmpty ? "Untitled" : $0.title, $0.preview) }
            + v.logins.map { ($0.updated, .passwords, $0.id, $0.site, $0.username) }
        header("Recent", 0.2, top: 0)
        if items.isEmpty { hint("Everything you save is sealed the moment you type it.", 0.25) }
        VStack(spacing: 10) {
            ForEach(Array(items.sorted { $0.date > $1.date }.prefix(3).enumerated()), id: \.element.id) { i, it in
                Button { ui.select(it.id, in: it.route); ui.go(it.route) } label: {
                    SmallRow(index: i, title: it.title, subtitle: it.detail, symbol: it.route.symbol) {
                        Text(relativeDay(it.date)).font(.ds(13)).foregroundStyle(DS.muted)
                    }
                }
                .buttonStyle(PressStyle(lift: 1.01, down: 0.98)).rise(i + 2)
            }
        }
    }

    @ViewBuilder private var clipboard: some View {
        header("Clipboard", 0.35, detail: "\(Shortcut.current.label) anywhere")
        if clips.clips.isEmpty { hint("Copy anything in another app and it lands here.", 0.35) }
        VStack(spacing: 10) {
            ForEach(Array(clips.clips.prefix(3).enumerated()), id: \.element.id) { i, c in
                Button { clips.copy(c); store.flash("Copied") } label: {
                    SmallRow(index: i, title: c.preview, subtitle: "\(c.age) · \(c.sizeLabel)", symbol: c.kind.symbol) {
                        if c.pinned { Glyph("pin.fill", size: 17).foregroundStyle(DS.blue).accessibilityLabel("Pinned") }
                    }
                }
                .buttonStyle(PressStyle(lift: 1.01, down: 0.98)).help("Copy again").rise(i + 3)
            }
        }
    }

    private func header(_ title: String, _ delay: Double, detail: String? = nil, top: CGFloat = 26) -> some View {
        SectionTitle(title, detail: detail).padding(.top, top).padding(.bottom, 14).enter(delay)
    }
    private func hint(_ text: String, _ delay: Double) -> some View {
        Text(text).font(.ds(15)).foregroundStyle(DS.muted).padding(.bottom, 10).enter(delay)
    }
}

/// One of the two big cards under "Vault".
private struct ActionCard: View {
    let featured: Bool
    let symbol: String, small: String, big: String, detail: String, button: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CircleIcon(symbol: symbol, tone: featured ? .white : .dark, size: 46)
            Text(small).font(.ds(15)).opacity(0.85).padding(.top, 14)
            Text(big).font(.ds(25, .semibold)).padding(.top, 1)
            Text(detail).font(.ds(13, .regular)).opacity(0.85).padding(.top, 4).padding(.bottom, 14)
            WidePill(title: button, tone: featured ? .lime : .dark)
        }
        .lineLimit(1)
        .foregroundStyle(featured ? .white : DS.text)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(featured ? DS.blue : DS.surface, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(alignment: .topTrailing) { if featured { Star(size: 24).padding(22) } }
    }
}

/// Search across everything, from Home.
struct SearchResults: View {
    let query: String
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var clips: ClipStore
    @EnvironmentObject private var ui: UIState

    private struct Hit: Identifiable { let route: Route, id: UUID, title: String, detail: String }

    private var hits: [Hit] {
        let v = store.vault
        func match(_ s: String) -> Bool { s.localizedCaseInsensitiveContains(query) }
        var hits = v.notes.filter { match("\($0.title) \($0.body)") }
            .map { Hit(route: .notes, id: $0.id, title: $0.title.isEmpty ? "Untitled" : $0.title, detail: relativeDay($0.updated)) }
        hits += v.cards.filter { match("\($0.nickname) \($0.holder) \($0.brand)") }
            .map { Hit(route: .cards, id: $0.id, title: $0.nickname.isEmpty ? $0.brand : $0.nickname, detail: "•• \($0.last4)") }
        hits += v.logins.filter { match("\($0.site) \($0.username)") }.map { Hit(route: .passwords, id: $0.id, title: $0.site, detail: $0.username) }
        hits += v.otps.filter { match("\($0.issuer) \($0.account)") }.map { Hit(route: .codes, id: $0.id, title: $0.issuer, detail: $0.account) }
        hits += clips.clips.filter { match($0.text) }.map { Hit(route: .clips, id: $0.id, title: $0.preview, detail: relativeDay($0.date)) }
        return hits
    }

    var body: some View {
        let hits = hits
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Results", detail: "\(hits.count) shown")
            if hits.isEmpty { Text("Nothing matches “\(query)”. Try another word.").font(.ds(16)).foregroundStyle(DS.muted) }
            LazyVStack(spacing: 10) {
                ForEach(Array(hits.enumerated()), id: \.element.id) { i, h in
                    Button {
                        ui.select(h.id, in: h.route)
                        ui.go(h.route)
                    } label: {
                        SmallRow(index: i, title: h.title, subtitle: h.detail, symbol: h.route.symbol) { Text(h.route.title).font(.ds(13)).foregroundStyle(DS.muted) }
                    }
                    .buttonStyle(PressStyle(lift: 1.004, down: 0.99))
                    .rise(i)
                }
            }
            .animation(.ease(0.35), value: hits.map(\.id))
        }
    }
}
