import SwiftUI

// MARK: - Top bar: logo, section buttons, search, sync, add

struct TopBar: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState
    @FocusState private var searchFocused: Bool

    var body: some View {
        HStack(spacing: 14) {
            Logo().padding(.trailing, 10)
            ForEach(Array(Route.allCases.enumerated()), id: \.element) { i, r in
                Button(r.title) { ui.go(r) }
                    .buttonStyle(.comic(ui.route == r ? r.tint : Ink.paper, text: ui.route == r ? Ink.ink : Ink.text))
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                    .help("\(r.title) (⌘\(i + 1))")
            }
            Spacer(minLength: 10)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .bold))
                TextField("", text: $ui.query, prompt: Text(ui.route == .home ? "Search everything" : "Search \(ui.route.title.lowercased())"))
                    .textFieldStyle(.plain).focused($searchFocused)
                    .onExitCommand { ui.query = ""; searchFocused = false }
                if !ui.query.isEmpty {
                    Button { ui.query = "" } label: { Image(systemName: "xmark") }.buttonStyle(.plain)
                }
            }
            .font(.system(size: 14)).foregroundStyle(Ink.text)
            .padding(.horizontal, 12).frame(width: 210, height: 40)
            .comicBox(Ink.paper)
            .background { Button("") { searchFocused = true }.keyboardShortcut("f").opacity(0) }
            Button("Sync") { ui.sheet = .sync }.buttonStyle(.comic(Ink.yellow)).help("Sync to phone")
            addButton
        }
    }

    @ViewBuilder private var addButton: some View {
        let plus = Image(systemName: "plus").font(.system(size: 18, weight: .heavy))
        if ui.route == .home {
            Menu {
                Button("New Note", systemImage: Route.notes.symbol) { store.newNote(ui) }
                Button("Add Card", systemImage: Route.cards.symbol) { ui.sheet = .card(Card(style: store.vault.cards.count)) }
                Button("Add Password", systemImage: Route.passwords.symbol) { ui.sheet = .login(Login()) }
                Button("Add Code", systemImage: Route.codes.symbol) { ui.sheet = .code }
            } label: {
                plus.foregroundStyle(Ink.ink).frame(width: 44, height: 40).comicBox(Ink.pink)
            }
            .menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain).fixedSize()
            .help("Add")
        } else {
            Button { store.add(in: ui.route, ui) } label: { plus }
                .buttonStyle(.comic(ui.route.tint, text: onFill(ui.route.tint)))
                .keyboardShortcut("n").help("Add (⌘N)")
        }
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

// MARK: - Home: a comic page

struct HomePage: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        // Explicit column widths from the window: a Grid sizes columns by its widest content,
        // which let long text push the whole page (and the top bar) off both edges.
        GeometryReader { geo in
            let gap: CGFloat = 20
            let col = max(220, (geo.size.width - 6 - gap * 2) / 3)
            let wide = col * 2 + gap
            // One page, no scrolling: the three panel rows share whatever height the window has.
            let vgap: CGFloat = 18, buttons: CGFloat = 56
            let rows = max(420, geo.size.height - buttons - vgap * 3 - 10)
            if !ui.query.isEmpty {
                ScrollView { SearchResults(query: ui.query) }.scrollIndicators(.never)
            } else {
                VStack(alignment: .leading, spacing: vgap) {
                    HStack(spacing: gap) {
                        hero.frame(width: wide, height: rows * 0.3)
                        LiveCodes().frame(width: col, height: rows * 0.3)
                    }
                    HStack(spacing: gap) {
                        ToFix().frame(width: col, height: rows * 0.38)
                        VaultPower().frame(width: col, height: rows * 0.38)
                        LatestNote().frame(width: col, height: rows * 0.38)
                    }
                    HStack(spacing: gap) {
                        WalletPanel().frame(width: wide, height: rows * 0.32)
                        KeysPanel().frame(width: col, height: rows * 0.32)
                    }
                    HStack(spacing: gap) {
                        Button { store.newNote(ui) } label: { Text("+ New note!").frame(maxWidth: .infinity) }
                            .buttonStyle(.comic(Ink.yellow, size: 24, height: buttons)).frame(width: wide)
                        Button { ui.sheet = .sync } label: { Text("Sync to phone").frame(maxWidth: .infinity) }
                            .buttonStyle(.comic(size: 22, height: buttons)).frame(width: col)
                    }
                }
                .padding(.trailing, 6)
            }
        }
    }

    private var hero: some View {
        let total = store.count(.home)
        return HStack(spacing: 22) {
            OutlinedText(text: "\(total)", size: 120, drop: 6).fixedSize()
            VStack(alignment: .leading, spacing: 10) {
                Text(total == 1 ? "THING SEALED IN YOUR VAULT" : "THINGS SEALED IN YOUR VAULT")
                    .font(.display(40)).foregroundStyle(.white).minimumScaleFactor(0.6)
                    .shadow(color: Ink.ink, radius: 0, x: 2, y: 2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("AES-256 · offline · nothing leaves this Mac")
                    .font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                if let e = store.loadError { Text(e).font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.yellow) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Sunburst())
        .comicBox(.clear)
    }
}

/// Forest panel with up to three live codes; click a row to copy.
struct LiveCodes: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        Panel(fill: Ink.forest, tag: "1 · Live codes", tagColor: Ink.teal, fg: .white, pad: 14) {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                VStack(spacing: 10) {
                    let accs = store.vault.otps.prefix(3)
                    if accs.isEmpty {
                        Text("No codes yet — add one from a site's two-factor page.").font(.system(size: 14, weight: .medium))
                        Spacer()
                        Button("+ Add code") { ui.sheet = .code }.buttonStyle(.comic(Ink.yellow))
                    }
                    ForEach(Array(accs.enumerated()), id: \.element.id) { i, a in
                        let code = TOTP.code(secret: a.secret, date: ctx.date, digits: a.digits, period: a.period) ?? ""
                        let left = a.period - Int(ctx.date.timeIntervalSince1970) % a.period
                        let first = i == 0
                        Button { store.copy(code, label: "\(a.issuer) code") } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "doc.on.doc.fill").font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(first ? Ink.ink : Ink.forest)
                                    .frame(width: 24, height: 24).background(first ? Ink.yellow : Ink.teal, in: .circle)
                                    .overlay(Circle().strokeBorder(Ink.ink, lineWidth: 2))
                                Text(a.issuer.isEmpty ? "Account" : a.issuer).font(.system(size: 14, weight: .bold)).lineLimit(1)
                                Spacer(minLength: 4)
                                Text(spaced(code)).font(.system(size: 15, weight: .bold, design: .monospaced))
                                Text("\(left)s").font(.display(14)).frame(width: 30, alignment: .trailing)
                            }
                            .foregroundStyle(first ? Ink.ink : .white)
                            .padding(.horizontal, 12).frame(height: 44)
                            .background(first ? Ink.yellow : .clear)
                            .overlay(Rectangle().strokeBorder(first ? Ink.ink : .white, lineWidth: Ink.line))
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .help("Copy code")
                    }
                }
            }
        }
    }
}

/// Weak or reused passwords as a mission list.
struct ToFix: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        let v = store.vault
        let reused = v.reusedIDs
        let issues = v.logins.filter { Strength.isWeak($0.password) || reused.contains($0.id) }
        Panel(tag: "To fix") {
            VStack(alignment: .leading, spacing: 10) {
                if issues.isEmpty {
                    Text("1. Weak passwords").font(.system(size: 15)).strikethrough().opacity(0.5)
                    Text("2. Reused passwords").font(.system(size: 15)).strikethrough().opacity(0.5)
                    Text(v.logins.isEmpty ? "No keys yet" : "All keys healthy")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(Ink.ink)
                        .padding(.horizontal, 6).background(Ink.yellow)
                } else {
                    ForEach(Array(issues.prefix(4).enumerated()), id: \.element.id) { i, l in
                        Button { ui.login = l.id; ui.go(.passwords) } label: {
                            HStack(spacing: 6) {
                                Text("\(i + 1). \(l.site)").font(.system(size: 15)).lineLimit(1)
                                Text(reused.contains(l.id) ? "reused" : "weak")
                                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.ink)
                                    .padding(.horizontal, 5).background(reused.contains(l.id) ? Ink.orange : Ink.yellow)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer(minLength: 0)
                Bubble(text: tip(issues))
            }
        }
    }

    private func tip(_ issues: [Login]) -> String {
        if store.vault.logins.isEmpty { return "Tessera: save your first key and I'll keep an eye on it!" }
        if let first = issues.first { return "Tessera: fix \(first.site) first — it's your weakest!" }
        return "Tessera: every key is strong. Nice work!"
    }
}

/// Teal panel of power bars.
struct VaultPower: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        let v = store.vault
        let n = Double(max(v.logins.count, 1))
        let strength = v.logins.isEmpty ? 0 : Double(v.logins.map { Strength.score($0.password) }.reduce(0, +)) / (n * 4)
        let issuers = v.otps.map { $0.issuer.lowercased() }.filter { !$0.isEmpty }
        let covered = v.logins.filter { l in issuers.contains { l.site.lowercased().contains($0) || $0.contains(l.site.lowercased()) } }.count
        let week = Date.now.addingTimeInterval(-7 * 86400)
        let fresh = v.notes.isEmpty ? 0 : Double(v.notes.filter { $0.updated > week }.count) / Double(v.notes.count)
        Panel(fill: Ink.teal, tag: "Vault power", fg: Ink.ink) {
            VStack(alignment: .leading, spacing: 18) {
                PowerBar(label: "Password strength", fraction: strength, tint: Ink.yellow)
                PowerBar(label: "2FA coverage", fraction: v.logins.isEmpty ? 0 : Double(covered) / n, tint: Ink.pink)
                PowerBar(label: "Notes this week", fraction: fresh, tint: Ink.ink)
            }
        }
    }
}

struct LatestNote: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        let note = store.vault.notes.max { $0.updated < $1.updated }
        Panel(tag: "2 · Latest note") {
            VStack(alignment: .leading, spacing: 10) {
                if let note {
                    Text((note.title.isEmpty ? "Untitled" : note.title).uppercased()).font(.display(26)).lineLimit(2)
                    Text(note.body.isEmpty ? "No text yet." : note.body).font(.system(size: 14)).lineLimit(5).opacity(0.8)
                    Spacer(minLength: 0)
                    Text("Last typed \(relativeDay(note.updated))!".uppercased()).font(.display(24)).foregroundStyle(Ink.pink)
                        .rotationEffect(.degrees(-2))
                } else {
                    Text("NO NOTES YET").font(.display(26))
                    Text("Everything you type is sealed the moment you type it.").font(.system(size: 14)).opacity(0.8)
                    Spacer(minLength: 0)
                    Text("FEED IN A FRESH SHEET!").font(.display(24)).foregroundStyle(Ink.pink).rotationEffect(.degrees(-2))
                }
            }
            .contentShape(.rect)
            .onTapGesture { if let note { ui.note = note.id; ui.go(.notes) } else { store.newNote(ui) } }
        }
    }
}

struct WalletPanel: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        Panel(fill: Ink.pink, tag: "3 · Wallet", tagColor: Ink.pink, fg: Ink.ink) {
            VStack(spacing: 10) {
                let cards = store.vault.cards.prefix(3)
                if cards.isEmpty {
                    Text("Your wallet is empty — cards stay on this Mac, flip one to see its back.").font(.system(size: 15, weight: .medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer()
                    Button("+ Add card") { ui.sheet = .card(Card()) }.buttonStyle(.comic(Ink.paper, text: Ink.text))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(cards) { c in
                    Button { ui.card = c.id; ui.go(.cards) } label: {
                        RowBox {
                            IconSquare(symbol: "creditcard.fill", fill: cardFills[c.style % cardFills.count], size: 30)
                            Text((c.nickname.isEmpty ? c.brand : c.nickname).uppercased()).font(.display(18)).lineLimit(1)
                            Spacer()
                            Text("•••• \(c.last4)").font(.system(size: 14, weight: .bold, design: .monospaced))
                            Text(c.expiry).font(.system(size: 13, design: .monospaced)).opacity(0.7).frame(width: 52, alignment: .trailing)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct KeysPanel: View {
    @EnvironmentObject private var ui: UIState

    var body: some View {
        Panel(fill: Ink.yellow, tag: "4 · Keys", tagColor: Ink.yellow, fg: Ink.ink) {
            VStack(alignment: .leading, spacing: 14) {
                Bubble(text: "Press ⌥⌘\\ to fill a login anywhere — ⌥⌘S saves the one on screen.")
                Spacer(minLength: 0)
                HStack(spacing: 14) {
                    Button("Add key") { ui.sheet = .login(Login()) }.buttonStyle(.comic(Ink.ink, text: Ink.yellow, height: 46))
                    Button("Open keys") { ui.go(.passwords) }.buttonStyle(.comic(.white, height: 46))
                }
            }
        }
    }
}

/// Search across everything, from Home.
struct SearchResults: View {
    let query: String
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        let v = store.vault
        let rows: [(Route, UUID, String, String)] =
            v.notes.filter { "\($0.title) \($0.body)".localizedCaseInsensitiveContains(query) }.map { (.notes, $0.id, $0.title.isEmpty ? "Untitled" : $0.title, relativeDay($0.updated)) }
            + v.cards.filter { "\($0.nickname) \($0.holder) \($0.brand)".localizedCaseInsensitiveContains(query) }.map { (.cards, $0.id, $0.nickname.isEmpty ? $0.brand : $0.nickname, "•••• \($0.last4)") }
            + v.logins.filter { "\($0.site) \($0.username)".localizedCaseInsensitiveContains(query) }.map { (.passwords, $0.id, $0.site, $0.username) }
            + v.otps.filter { "\($0.issuer) \($0.account)".localizedCaseInsensitiveContains(query) }.map { (.codes, $0.id, $0.issuer, $0.account) }
        Panel(tag: "Search · \(rows.count) hit\(rows.count == 1 ? "" : "s")") {
            VStack(spacing: 10) {
                if rows.isEmpty { Bubble(text: "Nothing matches “\(query)”. Try another word!") }
                ForEach(rows, id: \.1) { r, id, title, sub in
                    Button {
                        switch r {
                        case .notes: ui.note = id
                        case .cards: ui.card = id
                        case .passwords: ui.login = id
                        default: ui.code = id
                        }
                        ui.go(r)
                    } label: {
                        RowBox {
                            IconSquare(symbol: r.symbol, fill: r.tint, size: 30)
                            Text(title).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                            Text(sub).font(.system(size: 13)).opacity(0.65).lineLimit(1)
                            Spacer()
                            Text(r.title.uppercased()).font(.display(14))
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.trailing, 6).padding(.bottom, 10)
    }
}
