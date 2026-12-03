import SwiftUI

// MARK: - Shared layout

/// List pane + detail pane, both floating Liquid Glass over the living background.
struct ListDetail<List: View, Detail: View>: View {
    var listWidth: CGFloat = 300
    var listGlass = true
    @ViewBuilder var list: List
    @ViewBuilder var detail: Detail

    var body: some View {
        HStack(spacing: 18) {
            if listGlass {
                list.frame(width: listWidth).frame(maxHeight: .infinity).glassPanel(26)
            } else {
                list.frame(width: listWidth).frame(maxHeight: .infinity)
            }
            detail.frame(maxWidth: .infinity, maxHeight: .infinity).glassPanel(30)
        }
        .padding(.horizontal, 30).padding(.top, 16)
    }
}

/// A glass slip in a list: tilted slightly like a loose sheet, straightens when selected.
struct Slip<Content: View>: View {
    let selected: Bool
    let tint: Color
    var tilt: Double = 0
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular.tint(selected ? tint.opacity(0.3) : .clear).interactive(), in: .rect(cornerRadius: 18))
            .rotationEffect(.degrees(selected ? 0 : tilt))
            .scaleEffect(selected ? 1.025 : 1)
            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: selected)
    }
}

struct FieldGroup<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .padding(.horizontal, 16).padding(.vertical, 4)
            .background(.primary.opacity(0.045), in: .rect(cornerRadius: 18))
    }
}

struct Callout: View {
    let text: String
    var symbol = "exclamationmark.triangle.fill"
    var tint: Color = .orange
    var body: some View {
        Label(text, systemImage: symbol)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(tint.opacity(0.13), in: .rect(cornerRadius: 14))
    }
}

struct FormSheet<Content: View>: View {
    let title: String
    let canSave: Bool
    let onSave: () -> Void
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: 20, weight: .bold)).padding([.top, .horizontal], 24)
            Form { content }.formStyle(.grouped).scrollContentBackground(.hidden)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).buttonStyle(.glass)
                Button("Save") { onSave(); dismiss() }.keyboardShortcut(.defaultAction).disabled(!canSave).buttonStyle(.glassProminent)
            }
            .controlSize(.large)
            .padding(24)
        }
        .frame(width: 460)
    }
}

// MARK: - Notes

struct NotesPage: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        let notes = store.vault.notes
            .filter { ui.query.isEmpty || "\($0.title) \($0.body)".localizedCaseInsensitiveContains(ui.query) }
            .sorted { $0.updated > $1.updated }
        ListDetail(listWidth: 290, listGlass: false) {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(notes) { n in
                        Slip(selected: ui.note == n.id, tint: Route.notes.tint) {
                            HStack(spacing: 12) {
                                Text(n.title.first.map { String($0).uppercased() } ?? "¶")
                                    .font(TypeFace.bold(17)).foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(LinearGradient(colors: [Color(hex: 0xFFB547), Color(hex: 0xF0506E)], startPoint: .topLeading, endPoint: .bottomTrailing),
                                                in: .rect(cornerRadius: 10, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(n.title.isEmpty ? "Untitled" : n.title).font(TypeFace.semibold(15)).lineLimit(1)
                                    Text(n.body.split(separator: "\n").first.map(String.init) ?? "No text")
                                        .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Text(relativeDay(n.updated)).font(.system(size: 11)).foregroundStyle(.tertiary)
                            }
                        }
                        .onTapGesture { ui.note = n.id }
                        .contextMenu { Button("Delete", role: .destructive) { store.delete(n, in: \.notes) } }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 14)
            }
            .scrollIndicators(.never)
            .overlay { if notes.isEmpty { EmptyHint(symbol: "magnifyingglass", title: "No matches") } }
        } detail: {
            if let id = ui.note, let i = store.vault.notes.firstIndex(where: { $0.id == id }) {
                NoteEditor(note: Binding(
                    get: { store.vault.notes[i] },
                    set: { var n = $0; n.updated = .now; store.vault.notes[i] = n }
                )) {
                    store.delete(store.vault.notes[i], in: \.notes)
                    ui.note = nil
                }
                .id(id)
            } else {
                EmptyHint(symbol: "square.and.pencil", title: "Pick a card", message: "or press ⌘N to feed in a fresh sheet")
            }
        }
        .onAppear { if ui.note == nil { ui.note = notes.first?.id } }
        .onChange(of: ui.note) { old, _ in dropIfBlank(old) }
        .onDisappear { dropIfBlank(ui.note) }
    }

    /// A note left completely blank is never useful.
    private func dropIfBlank(_ id: UUID?) {
        guard let id, let n = store.vault.notes.first(where: { $0.id == id }),
              n.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              n.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        store.delete(n, in: \.notes)
    }
}

/// The sheet in the typewriter: typed title, ruled page with a red margin, letters that strike as you type.
struct NoteEditor: View {
    @Binding var note: Note
    let onDelete: () -> Void
    @FocusState private var titleFocused: Bool

    var body: some View {
        let words = note.body.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                DateStamp(date: note.updated, size: 10)
                Text(note.updated.formatted(date: .omitted, time: .shortened))
                    .font(TypeFace.body(12)).foregroundStyle(.secondary)
                    .padding(.leading, 6)
                Spacer()
                Button(role: .destructive, action: onDelete) { Image(systemName: "trash") }
                    .buttonStyle(.glass).help("Delete note")
            }
            .padding(.horizontal, 44)
            TextField("Title", text: $note.title, axis: .vertical)
                .textFieldStyle(.plain)
                .font(TypeFace.semibold(30))
                .foregroundStyle(TypeFace.ink)
                .focused($titleFocused)
                .onSubmit { titleFocused = false }
                .padding(.horizontal, 44).padding(.top, 18).padding(.bottom, 14)
            Rectangle().fill(TypeFace.red.opacity(0.55)).frame(height: 1.2).padding(.horizontal, 14)
            TypewriterEditor(text: $note.body, focusOnAppear: !note.title.isEmpty && note.body.isEmpty)
                .padding(.leading, 14).padding(.top, 6)
            HStack {
                Text("\(words) word\(words == 1 ? "" : "s") · \(note.body.count) characters")
                Spacer()
                Label("Typed & encrypted", systemImage: "lock.fill")
            }
            .font(TypeFace.body(11)).foregroundStyle(.tertiary)
            .padding(.horizontal, 44).padding(.top, 8)
        }
        .padding(.vertical, 26)
        .onAppear { if note.title.isEmpty && note.body.isEmpty { titleFocused = true } }
    }
}

// MARK: - Cards

struct CardsPage: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        let cards = store.vault.cards.filter {
            ui.query.isEmpty || "\($0.nickname) \($0.holder) \($0.brand)".localizedCaseInsensitiveContains(ui.query)
        }
        ListDetail(listWidth: 290, listGlass: false) {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(cards) { c in
                        Slip(selected: ui.card == c.id, tint: Route.cards.tint) {
                            HStack(spacing: 12) {
                                CardFace(card: c, scale: 54.0 / 360).frame(width: 54)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.nickname.isEmpty ? c.brand : c.nickname).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                                    Text("•••• \(c.last4)").font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 4)
                                Text(c.brand).font(.system(size: 11, weight: .heavy)).italic().foregroundStyle(.tertiary)
                            }
                        }
                        .onTapGesture { ui.card = c.id }
                        .contextMenu {
                            Button("Edit") { ui.sheet = .card(c) }
                            Button("Delete", role: .destructive) { store.delete(c, in: \.cards) }
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 14)
            }
            .overlay { if cards.isEmpty { EmptyHint(symbol: "creditcard", title: ui.query.isEmpty ? "No cards" : "No matches") } }
        } detail: {
            if let c = store.vault.cards.first(where: { $0.id == ui.card }) {
                // Card and its details side by side so everything fits without scrolling.
                HStack(alignment: .center, spacing: 40) {
                    FlipCard(card: c)
                        .id(c.id)
                        .frame(minWidth: 240, maxWidth: 380)
                        .modifier(Tilt())
                    VStack(alignment: .leading, spacing: 18) {
                        FieldGroup {
                            FieldRow(label: "Card number", value: c.grouped, secret: true, mono: true) { store.copy(c.digits, label: "Card number") }
                            Divider()
                            FieldRow(label: "Name on card", value: c.holder) { store.copy(c.holder, label: "Name", sensitive: false) }
                            Divider()
                            FieldRow(label: "Expires", value: c.expiry, mono: true) { store.copy(c.expiry, label: "Expiry", sensitive: false) }
                            Divider()
                            FieldRow(label: "Security code", value: c.cvv, secret: true, mono: true) { store.copy(c.cvv, label: "CVV") }
                        }
                        HStack {
                            Button("Edit", systemImage: "pencil") { ui.sheet = .card(c) }.buttonStyle(.glass)
                            Button("Delete", systemImage: "trash", role: .destructive) { store.delete(c, in: \.cards); ui.card = nil }.buttonStyle(.glass)
                        }
                        .controlSize(.large)
                    }
                    .frame(minWidth: 260, maxWidth: 360)
                }
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                EmptyHint(symbol: "creditcard", title: "Select a card", message: "or press ⌘N to add one")
            }
        }
        .onAppear { if ui.card == nil { ui.card = cards.first?.id } }
    }
}

struct CardForm: View {
    @State var card: Card
    let onSave: (Card) -> Void

    var body: some View {
        FormSheet(title: "Card", canSave: (12...19).contains(card.digits.count), onSave: { onSave(card) }) {
            CardFace(card: card, revealed: true, scale: 0.85)
                .frame(maxWidth: .infinity).padding(.vertical, 6)
                .listRowBackground(Color.clear)
            TextField("Nickname", text: $card.nickname, prompt: Text("e.g. Sapphire"))
            TextField("Name on card", text: $card.holder)
            TextField("Number", text: $card.number, prompt: Text("12–19 digits"))
            TextField("Expires", text: $card.expiry, prompt: Text("MM/YY"))
            SecureField("Security code", text: $card.cvv)
            HStack {
                Text("Colour")
                Spacer()
                ForEach(cardStyles.indices, id: \.self) { i in
                    Circle()
                        .fill(LinearGradient(colors: cardStyles[i], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 22, height: 22)
                        .overlay(Circle().stroke(.primary, lineWidth: card.style % cardStyles.count == i ? 2 : 0).padding(-3))
                        .onTapGesture { card.style = i }
                }
            }
        }
    }
}

// MARK: - Passwords

struct PasswordsPage: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        let reused = store.vault.reusedIDs
        let logins = store.vault.logins
            .filter { ui.query.isEmpty || "\($0.site) \($0.username)".localizedCaseInsensitiveContains(ui.query) }
            .sorted { $0.site.localizedCaseInsensitiveCompare($1.site) == .orderedAscending }
        ListDetail(listWidth: 290, listGlass: false) {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(logins) { l in
                        let bad = Strength.isWeak(l.password) || reused.contains(l.id)
                        Slip(selected: ui.login == l.id, tint: Route.passwords.tint) {
                            HStack(spacing: 12) {
                                Monogram(name: l.site, size: 34)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(l.site).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                                    Text(l.username).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                if bad {
                                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 11)).foregroundStyle(.orange)
                                }
                            }
                        }
                        .onTapGesture { ui.login = l.id }
                        .contextMenu {
                            Button("Copy Password") { store.copy(l.password, label: "Password") }
                            Button("Edit") { ui.sheet = .login(l) }
                            Button("Delete", role: .destructive) { store.delete(l, in: \.logins) }
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 14)
            }
            .scrollIndicators(.never)
            .overlay { if logins.isEmpty { EmptyHint(symbol: "key", title: ui.query.isEmpty ? "No passwords" : "No matches") } }
        } detail: {
            if let l = store.vault.logins.first(where: { $0.id == ui.login }) {
                LoginDetail(login: l, reused: reused.contains(l.id)).id(l.id)
            } else {
                EmptyHint(symbol: "key", title: "Select a password", message: "or press ⌘N to save one")
            }
        }
        .onAppear { if ui.login == nil { ui.login = logins.first?.id } }
    }
}

/// The login's own glass key tag, hanging still from a ring.
struct KeyTagHero: View {
    let login: Login
    let bad: Bool

    var body: some View {
        VStack(spacing: 0) {
            Circle()
                .strokeBorder(AngularGradient(colors: [.white, .gray, .white, Color(white: 0.55), .white], center: .center), lineWidth: 5)
                .frame(width: 40, height: 40)
                .shadow(color: .black.opacity(0.25), radius: 5, y: 3)
            VStack(spacing: 0) {
                Capsule().fill(LinearGradient(colors: [.gray, .white.opacity(0.8)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 2, height: 34)
                VStack(spacing: 10) {
                    Circle().strokeBorder(.primary.opacity(0.35), lineWidth: 2).frame(width: 14, height: 14).padding(.top, 16)
                    Monogram(name: login.site, size: 68)
                    Text(login.site).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                    Text(login.username).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    if bad {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .frame(width: 172, height: 236)
                .glassEffect(.regular.tint(bad ? Color.orange.opacity(0.25) : Route.passwords.tint.opacity(0.2)).interactive(), in: TagShape())
            }
            .offset(y: -6)
        }
    }
}

/// Password shown big; revealed characters are colour-coded (digits blue, symbols orange).
struct PasswordPlate: View {
    let password: String
    let onCopy: () -> Void
    @State private var reveal = false

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if reveal {
                    password.reduce(Text("")) { t, ch in
                        t + Text(String(ch)).foregroundColor(ch.isNumber ? .blue : ch.isLetter ? .primary : .orange)
                    }
                } else {
                    Text(String(repeating: "•", count: min(max(password.count, 8), 18)))
                }
            }
            .font(.system(size: 22, weight: .medium, design: .monospaced))
            .lineLimit(1).minimumScaleFactor(0.5)
            .textSelection(.enabled)
            Spacer()
            Button { reveal.toggle() } label: { Image(systemName: reveal ? "eye.slash" : "eye") }
                .buttonStyle(.glass).help(reveal ? "Hide" : "Show")
            Button(action: onCopy) { Image(systemName: "doc.on.doc") }
                .buttonStyle(.glass).help("Copy password")
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 18))
    }
}

struct LoginDetail: View {
    let login: Login
    let reused: Bool
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        let weak = Strength.isWeak(login.password)
        ScrollView {
            HStack(alignment: .top, spacing: 44) {
                KeyTagHero(login: login, bad: weak || reused).modifier(Tilt())
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(login.site).font(.system(size: 32, weight: .bold))
                        Text("Modified \(login.updated.formatted(date: .abbreviated, time: .omitted))")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    if weak { Callout(text: "This password is weak — easy to guess. Generate a stronger one.") }
                    if reused { Callout(text: "This password is used on another account too.", symbol: "arrow.triangle.2.circlepath") }
                    PasswordPlate(password: login.password) { store.copy(login.password, label: "Password") }
                    FieldGroup {
                        FieldRow(label: "Username", value: login.username) { store.copy(login.username, label: "Username", sensitive: false) }
                        Divider()
                        HStack {
                            Text("Strength").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                            Spacer()
                            StrengthBar(score: Strength.score(login.password))
                        }
                        .padding(.vertical, 12)
                        Divider()
                        HStack {
                            Text("Time to crack by brute force").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                            Spacer()
                            Text(weak ? "Easy to guess" : Strength.crackTime(login.password))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(weak ? .orange : .primary)
                        }
                        .padding(.vertical, 12)
                    }
                    HStack {
                        Button("Edit", systemImage: "pencil") { ui.sheet = .login(login) }.buttonStyle(.glass)
                        Button("Delete", systemImage: "trash", role: .destructive) { store.delete(login, in: \.logins); ui.login = nil }.buttonStyle(.glass)
                    }
                    .controlSize(.large)
                    Label("Fill on any site with ⌥⌘\\ · save a new login from the page with ⌥⌘S", systemImage: "keyboard")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: 460, alignment: .leading)
            }
            .padding(.horizontal, 40).padding(.vertical, 34)
            .frame(maxWidth: .infinity)
        }
    }
}

let strengthNames = ["Very weak", "Weak", "Fair", "Strong", "Very strong"]

struct StrengthBar: View {
    let score: Int
    var body: some View {
        let tint: Color = score < 2 ? .red : score < 3 ? .orange : .green
        HStack(spacing: 4) {
            ForEach(0..<4) { i in
                Capsule().fill(i < max(score, 1) ? tint : .primary.opacity(0.12)).frame(width: 26, height: 5)
            }
            Text(strengthNames[score]).font(.system(size: 12, weight: .medium)).foregroundStyle(tint).padding(.leading, 6)
        }
    }
}

struct LoginForm: View {
    @State var login: Login
    let onSave: (Login) -> Void
    @State private var show = false

    var body: some View {
        FormSheet(title: "Password", canSave: !login.site.isEmpty && !login.password.isEmpty, onSave: {
            login.updated = .now
            onSave(login)
        }) {
            TextField("Website or app", text: $login.site)
            TextField("Username or email", text: $login.username)
            HStack {
                if show { TextField("Password", text: $login.password) } else { SecureField("Password", text: $login.password) }
                Button { show.toggle() } label: { Image(systemName: show ? "eye.slash" : "eye") }.buttonStyle(.borderless)
            }
            HStack {
                StrengthBar(score: Strength.score(login.password))
                Spacer()
                Button("Generate Strong", systemImage: "wand.and.stars") { login.password = Strength.generate(); show = true }
                    .buttonStyle(.glass)
            }
        }
    }
}

// MARK: - Codes

struct CodesPage: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        let codes = store.vault.otps.filter {
            ui.query.isEmpty || "\($0.issuer) \($0.account)".localizedCaseInsensitiveContains(ui.query)
        }
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            ListDetail(listWidth: 290, listGlass: false) {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(codes) { a in
                            let code = TOTP.code(secret: a.secret, date: ctx.date, digits: a.digits, period: a.period)
                            Slip(selected: ui.code == a.id, tint: Route.codes.tint) {
                                HStack(spacing: 12) {
                                    Monogram(name: a.issuer.isEmpty ? "?" : a.issuer, size: 34)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(a.issuer.isEmpty ? "Account" : a.issuer).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                                        Text(a.account).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer(minLength: 4)
                                    Text(code.map(spaced) ?? "")
                                        .font(.system(size: 12, weight: .semibold, design: .monospaced)).monospacedDigit()
                                        .foregroundStyle(.secondary)
                                        .contentTransition(.numericText())
                                }
                            }
                            .onTapGesture { ui.code = a.id }
                            .contextMenu {
                                if let code { Button("Copy Code") { store.copy(code, label: "\(a.issuer) code") } }
                                Button("Delete", role: .destructive) { store.delete(a, in: \.otps) }
                            }
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 14)
                }
                .overlay { if codes.isEmpty { EmptyHint(symbol: "magnifyingglass", title: "No matches") } }
            } detail: {
                if let a = store.vault.otps.first(where: { $0.id == ui.code }) {
                    CodeDetail(account: a, date: ctx.date)
                } else {
                    EmptyHint(symbol: Route.codes.symbol, title: "Pick an account", message: "Its live code appears here")
                }
            }
        }
        .onAppear { if ui.code == nil { ui.code = codes.first?.id } }
    }
}

/// One account: its token fob on the left; the live code, the next code and details on the right.
struct CodeDetail: View {
    let account: OTPAccount
    let date: Date
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState
    @State private var copied = false

    var body: some View {
        let a = account
        let left = a.period - Int(date.timeIntervalSince1970) % a.period
        let code = TOTP.code(secret: a.secret, date: date, digits: a.digits, period: a.period)
        let next = TOTP.code(secret: a.secret, date: date.addingTimeInterval(TimeInterval(a.period)), digits: a.digits, period: a.period)
        let urgent = left <= 5
        HStack(alignment: .center, spacing: 48) {
            TokenFob(issuer: a.issuer.isEmpty ? "Account" : a.issuer, code: code, left: left, period: a.period,
                     colors: codePalettes[0], w: 210, h: 330)
                .modifier(Tilt())
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(a.issuer.isEmpty ? "Account" : a.issuer).font(.system(size: 32, weight: .bold))
                    Text(a.account).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
                }
                // the live code: click anywhere on it to copy
                Button {
                    guard let code else { return }
                    store.copy(code, label: "\(a.issuer) code")
                    withAnimation(.spring(response: 0.35)) { copied = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { withAnimation { copied = false } }
                } label: {
                    HStack(spacing: 18) {
                        Text(copied ? "Copied" : (code.map(spaced) ?? "––– –––"))
                            .font(.system(size: 46, weight: .semibold, design: .rounded)).monospacedDigit()
                            .foregroundStyle(copied ? .green : urgent ? .red : .primary)
                            .contentTransition(.numericText())
                        Spacer(minLength: 0)
                        ZStack {
                            Circle().stroke(.primary.opacity(0.12), lineWidth: 4)
                            Circle().trim(from: 0, to: Double(left) / Double(a.period))
                                .stroke(urgent ? Color.red : Route.codes.tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .animation(.linear(duration: 1), value: left)
                            Text("\(left)").font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit()
                        }
                        .frame(width: 42, height: 42)
                    }
                    .padding(.horizontal, 22).padding(.vertical, 16)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.tint(Route.codes.tint.opacity(0.18)).interactive(), in: .rect(cornerRadius: 22))
                .help("Copy code")
                FieldGroup {
                    FieldRow(label: "Next code", value: next.map(spaced) ?? "—", mono: true)
                    Divider()
                    FieldRow(label: "Account", value: a.account) { store.copy(a.account, label: "Account", sensitive: false) }
                    Divider()
                    FieldRow(label: "Refreshes", value: "Every \(a.period) seconds · \(a.digits) digits")
                }
                Button("Delete", systemImage: "trash", role: .destructive) { store.delete(a, in: \.otps); ui.code = nil }
                    .buttonStyle(.glass).controlSize(.large)
            }
            .frame(maxWidth: 420, alignment: .leading)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Add a two-factor code: a live token fob on the left fills in as you type;
/// paste a setup link or enter the key by hand on the right.
struct CodeForm: View {
    let onSave: (OTPAccount) -> Void
    @State private var acc = OTPAccount()
    @State private var uri = ""
    @State private var byLink = true
    @State private var showKey = false
    @Environment(\.dismiss) private var dismiss
    @Namespace private var ns

    var body: some View {
        let parsed = byLink ? TOTP.parse(uri) : nil
        let draft = parsed ?? acc
        let valid = byLink ? parsed != nil : TOTP.base32(acc.secret) != nil
        HStack(spacing: 0) {
            // live preview
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                VStack(spacing: 18) {
                    TokenFob(issuer: draft.issuer.isEmpty ? "Your token" : draft.issuer,
                             code: valid ? TOTP.code(secret: draft.secret, date: ctx.date, digits: draft.digits, period: draft.period) : nil,
                             left: draft.period - Int(ctx.date.timeIntervalSince1970) % draft.period, period: draft.period,
                             colors: codePalettes[0], w: 170, h: 270)
                        .modifier(Tilt())
                    Label(valid ? "Live — this is your code" : "Preview", systemImage: valid ? "checkmark.seal.fill" : "eye")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(valid ? Color.green : Color.secondary)
                        .contentTransition(.opacity)
                }
            }
            .frame(width: 270)
            .frame(maxHeight: .infinity)

            // form
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Add a code").font(.system(size: 26, weight: .bold))
                    Text("From the two-factor setup page of any site.").font(.system(size: 13)).foregroundStyle(.secondary)
                }

                // two-way switch
                HStack(spacing: 2) {
                    ForEach([true, false], id: \.self) { link in
                        Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { byLink = link } } label: {
                            Label(link ? "Setup link" : "Setup key", systemImage: link ? "link" : "key.horizontal")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(byLink == link ? Color.primary : Color.secondary)
                                .frame(maxWidth: .infinity).frame(height: 32)
                                .background {
                                    if byLink == link {
                                        Capsule().fill(Route.codes.tint.opacity(0.25))
                                            .overlay(Capsule().strokeBorder(Route.codes.tint.opacity(0.45), lineWidth: 0.8))
                                            .matchedGeometryEffect(id: "mode", in: ns)
                                    }
                                }
                                .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .glassEffect(.regular, in: .capsule)

                if byLink {
                    VStack(alignment: .leading, spacing: 10) {
                        GlassField(label: "Setup link", text: $uri, prompt: "otpauth://totp/…", mono: true)
                        HStack {
                            Button {
                                if let s = NSPasteboard.general.string(forType: .string) { uri = s.trimmingCharacters(in: .whitespacesAndNewlines) }
                            } label: { Label("Paste from clipboard", systemImage: "doc.on.clipboard") }
                            .buttonStyle(.glass)
                            Spacer()
                            if !uri.isEmpty {
                                Label(parsed == nil ? "Not a valid otpauth:// link" : "Link recognised",
                                      systemImage: parsed == nil ? "xmark.circle.fill" : "checkmark.circle.fill")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(parsed == nil ? Color.red : Color.green)
                            }
                        }
                        Text("Sites show this as a QR code — most also offer “Can't scan? Copy link”.")
                            .font(.system(size: 12)).foregroundStyle(.tertiary)
                    }
                    .transition(.opacity.combined(with: .move(edge: .leading)))
                } else {
                    VStack(spacing: 12) {
                        HStack(spacing: 12) {
                            GlassField(label: "Issuer", text: $acc.issuer, prompt: "GitHub")
                            GlassField(label: "Account", text: $acc.account, prompt: "you@example.com")
                        }
                        GlassField(label: "Setup key", text: $acc.secret, prompt: "JBSW Y3DP EHPK 3PXP", mono: true, secure: !showKey) {
                            Button { showKey.toggle() } label: { Image(systemName: showKey ? "eye.slash" : "eye") }
                                .buttonStyle(.plain).foregroundStyle(.secondary).help(showKey ? "Hide key" : "Show key")
                        }
                        if !acc.secret.isEmpty && TOTP.base32(acc.secret) == nil {
                            Label("Setup keys use only letters A–Z and digits 2–7", systemImage: "xmark.circle.fill")
                                .font(.system(size: 12, weight: .medium)).foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
                }

                Spacer(minLength: 0)
                HStack {
                    Label("Stored only on this Mac", systemImage: "lock.fill").font(.system(size: 12)).foregroundStyle(.secondary)
                    Spacer()
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).buttonStyle(.glass)
                    Button("Add code") { onSave(draft); dismiss() }
                        .keyboardShortcut(.defaultAction).disabled(!valid)
                        .buttonStyle(.glassProminent).tint(Route.codes.tint)
                }
                .controlSize(.large)
            }
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .glassEffect(.regular, in: .rect(cornerRadius: 26))
            .padding(14)
        }
        .frame(width: 760, height: 440)
        .background(LivingBackground(route: .codes))
    }
}

/// A labelled text field on a soft panel that lights up in the section tint when focused.
struct GlassField<Accessory: View>: View {
    let label: String
    @Binding var text: String
    var prompt = ""
    var mono = false
    var secure = false
    var tint: Color = Route.codes.tint
    @ViewBuilder var accessory: Accessory
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased()).font(.system(size: 10, weight: .bold)).tracking(1.2).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Group {
                    if secure { SecureField("", text: $text, prompt: Text(prompt)) }
                    else { TextField("", text: $text, prompt: Text(prompt)) }
                }
                .textFieldStyle(.plain)
                .font(.system(size: 15, design: mono ? .monospaced : .default))
                .focused($focused)
                accessory
            }
            .padding(.horizontal, 14).frame(height: 42)
            .background(.primary.opacity(focused ? 0.08 : 0.05), in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(focused ? tint.opacity(0.8) : .primary.opacity(0.08), lineWidth: focused ? 1.5 : 1))
            .animation(.easeOut(duration: 0.15), value: focused)
        }
    }
}

extension GlassField where Accessory == EmptyView {
    init(label: String, text: Binding<String>, prompt: String = "", mono: Bool = false, secure: Bool = false, tint: Color = Route.codes.tint) {
        self.init(label: label, text: text, prompt: prompt, mono: mono, secure: secure, tint: tint) { EmptyView() }
    }
}
