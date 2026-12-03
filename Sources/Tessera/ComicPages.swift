import SwiftUI
import AppKit

// MARK: - Section page: list panel on the left, detail panels on the right

struct SectionPage: View {
    let route: Route
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        if store.count(route) == 0 {
            EmptySection(route: route)
        } else {
            HStack(alignment: .top, spacing: 26) {
                Panel(tag: "All \(route.title) · \(store.count(route))", pad: 14) {
                    ScrollView {
                        LazyVStack(spacing: 10) { rows }.padding(.trailing, 4).padding(.bottom, 4)
                    }
                    .scrollIndicators(.never)
                }
                .frame(width: 330)
                if route == .notes {
                    // the note page fills the whole column; its editor scrolls inside
                    detail.padding(.trailing, 6).padding(.bottom, 8).frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        detail.padding(.trailing, 6).padding(.bottom, 8)
                    }
                    .scrollIndicators(.never)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func hit(_ s: String) -> Bool { ui.query.isEmpty || s.localizedCaseInsensitiveContains(ui.query) }

    @ViewBuilder private var rows: some View {
        let v = store.vault
        switch route {
        case .notes:
            ForEach(v.notes.filter { hit("\($0.title) \($0.body)") }.sorted { $0.updated > $1.updated }) { n in
                row(ui.note == n.id, select: { ui.note = n.id }, delete: { store.delete(n, in: \.notes) }) {
                    IconSquare(letter: n.title.isEmpty ? "¶" : n.title, fill: Ink.yellow)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(n.title.isEmpty ? "Untitled" : n.title).font(.system(size: 15, weight: .bold)).lineLimit(1)
                        Text(n.body.split(separator: "\n").first.map(String.init) ?? "No text").font(.system(size: 12)).opacity(0.65).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Text(relativeDay(n.updated)).font(.system(size: 11, weight: .semibold)).opacity(0.6)
                }
            }
        case .cards:
            ForEach(v.cards.filter { hit("\($0.nickname) \($0.holder) \($0.brand)") }) { c in
                row(ui.card == c.id, select: { ui.card = c.id }, delete: { store.delete(c, in: \.cards) }) {
                    IconSquare(symbol: "creditcard.fill", fill: cardFills[c.style % cardFills.count])
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.nickname.isEmpty ? c.brand : c.nickname).font(.system(size: 15, weight: .bold)).lineLimit(1)
                        Text("•••• \(c.last4)").font(.system(size: 12, design: .monospaced)).opacity(0.65)
                    }
                    Spacer(minLength: 4)
                    Text(c.brand.uppercased()).font(.display(14))
                }
            }
        case .passwords:
            let reused = v.reusedIDs
            ForEach(v.logins.filter { hit("\($0.site) \($0.username)") }.sorted { $0.site.lowercased() < $1.site.lowercased() }) { l in
                row(ui.login == l.id, select: { ui.login = l.id }, delete: { store.delete(l, in: \.logins) }) {
                    IconSquare(letter: l.site.isEmpty ? "?" : l.site, fill: Ink.teal)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l.site).font(.system(size: 15, weight: .bold)).lineLimit(1)
                        Text(l.username).font(.system(size: 12)).opacity(0.65).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    if Strength.isWeak(l.password) || reused.contains(l.id) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Ink.pink)
                    }
                }
            }
        default:
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                VStack(spacing: 10) {
                    ForEach(v.otps.filter { hit("\($0.issuer) \($0.account)") }) { a in
                        row(ui.code == a.id, select: { ui.code = a.id }, delete: { store.delete(a, in: \.otps) }) {
                            IconSquare(letter: a.issuer.isEmpty ? "?" : a.issuer, fill: Ink.violet)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(a.issuer.isEmpty ? "Account" : a.issuer).font(.system(size: 15, weight: .bold)).lineLimit(1)
                                Text(a.account).font(.system(size: 12)).opacity(0.65).lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Text(TOTP.code(secret: a.secret, date: ctx.date, digits: a.digits, period: a.period).map(spaced) ?? "")
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                        }
                    }
                }
            }
        }
    }

    private func row<C: View>(_ selected: Bool, select: @escaping () -> Void, delete: @escaping () -> Void, @ViewBuilder content: () -> C) -> some View {
        RowBox(selected: selected) { content() }
            .onTapGesture(perform: select)
            .contextMenu { Button("Delete", role: .destructive, action: delete) }
    }

    @ViewBuilder private var detail: some View {
        let v = store.vault
        switch route {
        case .notes:
            if let id = ui.note, let i = v.notes.firstIndex(where: { $0.id == id }) {
                NoteDetail(note: Binding(get: { store.vault.notes[i] },
                                         set: { var n = $0; n.updated = .now; store.vault.notes[i] = n })) {
                    store.delete(store.vault.notes[i], in: \.notes); ui.note = nil
                }
                .id(id)
            } else { pick }
        case .cards:
            if let c = v.cards.first(where: { $0.id == ui.card }) { CardDetail(card: c).id(c.id) } else { pick }
        case .passwords:
            if let l = v.logins.first(where: { $0.id == ui.login }) { KeyDetail(login: l, reused: v.reusedIDs.contains(l.id)).id(l.id) } else { pick }
        default:
            if let a = v.otps.first(where: { $0.id == ui.code }) { CodeDetail(account: a).id(a.id) } else { pick }
        }
    }

    private var pick: some View {
        Panel { Bubble(text: "Pick one on the left to open it here.") }.frame(maxWidth: 420)
            .onAppear(perform: selectFirst)
    }

    private func selectFirst() {
        let v = store.vault
        switch route {
        case .notes: if ui.note == nil { ui.note = v.notes.max { $0.updated < $1.updated }?.id }
        case .cards: if ui.card == nil { ui.card = v.cards.first?.id }
        case .passwords: if ui.login == nil { ui.login = v.logins.first?.id }
        default: if ui.code == nil { ui.code = v.otps.first?.id }
        }
    }
}

struct EmptySection: View {
    let route: Route
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        Panel(fill: route.tint, tag: "\(route.title) · 0", tagColor: route.tint, fg: onFill(route.tint), pad: 30) {
            VStack(alignment: .leading, spacing: 22) {
                Text(headline).font(.display(54))
                Bubble(text: "Nothing here yet — hit + to add one! \(hint)")
                Button("+ Add \(noun)") { store.add(in: route, ui) }.buttonStyle(.comic(Ink.paper, text: Ink.text, size: 22, height: 52))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var headline: String {
        switch route {
        case .notes: "NOTHING WRITTEN YET"
        case .cards: "YOUR WALLET IS EMPTY"
        case .passwords: "NO KEYS ON THE RING"
        default: "NO CODES YET"
        }
    }
    private var noun: String {
        switch route { case .notes: "note"; case .cards: "card"; case .passwords: "key"; default: "code" }
    }
    private var hint: String {
        switch route {
        case .notes: "Notes are sealed the moment you type."
        case .cards: "Cards stay on this Mac."
        case .passwords: "I'll flag weak or reused passwords."
        default: "Paste the otpauth:// link a site gives you for two-factor sign-in."
        }
    }
}

// MARK: - Note

struct NoteDetail: View {
    @Binding var note: Note
    let onDelete: () -> Void
    @FocusState private var titleFocused: Bool

    /// A sheet of typing paper: always cream with ink type (also in dark mode), a red margin rule and punched holes.
    static let paper = Color(hex: 0xFFF8E7), type = Color(hex: 0x1E1C22), margin = Color(hex: 0xE5484D)
    static func typewriter(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "AmericanTypewriter-Bold" : "AmericanTypewriter", size: size)
    }

    var body: some View {
        let words = note.body.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Tag(text: "1 · Note", color: Ink.yellow)
                Spacer()
                Text(relativeDay(note.updated).uppercased())
                    .font(Self.typewriter(12, bold: true)).foregroundStyle(Self.margin)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Self.margin, lineWidth: 2))
                    .rotationEffect(.degrees(-4))
                    .padding(.trailing, 18).padding(.top, 10)
            }
            HStack(alignment: .top, spacing: 0) {
                // punched holes down the left edge — drawn, so they never make the page taller than the window
                Canvas { ctx, size in
                    var y: CGFloat = 28
                    while y < size.height - 10 {
                        let r = CGRect(x: 15, y: y - 8, width: 16, height: 16)
                        ctx.fill(Path(ellipseIn: r), with: .color(Ink.ink))
                        y += 62
                    }
                }
                .frame(width: 46)
                Rectangle().fill(Self.margin.opacity(0.75)).frame(width: 2)
                VStack(alignment: .leading, spacing: 12) {
                    TextField("", text: $note.title, prompt: Text("Title").foregroundStyle(Self.type.opacity(0.3)), axis: .vertical)
                        .textFieldStyle(.plain).font(Self.typewriter(32, bold: true)).foregroundStyle(Self.type)
                        .focused($titleFocused).onSubmit { titleFocused = false }
                    Rectangle().fill(Self.type).frame(height: 2)
                    TextEditor(text: $note.body)
                        .onChange(of: note.body) { old, new in
                            // typed "=" after some arithmetic → write the answer after it
                            guard new.count == old.count + 1 else { return }
                            let at = zip(old, new).prefix { $0 == $1 }.count
                            if let done = Calc.afterEquals(new, at: at) { note.body = done }
                        }
                        .font(Self.typewriter(17)).foregroundStyle(Self.type).lineSpacing(8)
                        .scrollContentBackground(.hidden).scrollIndicators(.never)
                        .frame(maxHeight: .infinity)
                    HStack {
                        Text("\(words) word\(words == 1 ? "" : "s") · \(note.body.count) characters")
                            .font(Self.typewriter(13)).foregroundStyle(Self.type.opacity(0.55))
                        Spacer()
                        Button("Delete", action: onDelete).buttonStyle(.comic(Ink.pink, size: 15, height: 34))
                    }
                }
                .padding(.horizontal, 26).padding(.top, 14).padding(.bottom, 20)
                .environment(\.colorScheme, .light)   // cream paper: keep caret and selection readable in dark mode
            }
            .frame(maxHeight: .infinity)
        }
        .tint(Self.margin)
        .comicBox(Self.paper)
        .onAppear { if note.title.isEmpty && note.body.isEmpty { titleFocused = true } }
    }
}

// MARK: - Card

struct CardDetail: View {
    let card: Card
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            HStack(alignment: .bottom, spacing: 22) {
                ComicCard(card: card, width: 420)
                Bubble(text: "Click the card to flip it — the security code is on the back.").frame(maxWidth: 220)
            }
            .padding(.top, 4)
            Panel(tag: "2 · Details") {
                VStack(spacing: 0) {
                    InfoRow(label: "Card number", value: card.grouped, secret: true, mono: true) { store.copy(card.digits, label: "Card number") }
                    InfoRow(label: "Name on card", value: card.holder) { store.copy(card.holder, label: "Name", sensitive: false) }
                    InfoRow(label: "Expires", value: card.expiry, mono: true) { store.copy(card.expiry, label: "Expiry", sensitive: false) }
                    InfoRow(label: "Security code", value: card.cvv, secret: true, mono: true, last: true) { store.copy(card.cvv, label: "Security code") }
                    HStack(spacing: 12) {
                        Spacer()
                        Button("Edit") { ui.sheet = .card(card) }.buttonStyle(.comic())
                        Button("Delete") { store.delete(card, in: \.cards); ui.card = nil }.buttonStyle(.comic(Ink.pink))
                    }
                    .padding(.top, 14)
                }
            }
        }
    }
}

/// Label over value, with SHOW / COPY buttons.
struct InfoRow: View {
    let label: String
    let value: String
    var secret = false
    var mono = false
    var last = false
    var onCopy: (() -> Void)? = nil
    @State private var reveal = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(label.uppercased()).font(.display(13)).opacity(0.7)
                    Text(value.isEmpty ? "—" : (secret && !reveal ? String(repeating: "•", count: 12) : value))
                        .font(.system(size: 16, weight: .medium, design: mono ? .monospaced : .default))
                        .textSelection(.enabled).lineLimit(1)
                }
                Spacer()
                if secret && !value.isEmpty {
                    Button(reveal ? "Hide" : "Show") { reveal.toggle() }.buttonStyle(.comic(size: 14, height: 30))
                }
                if let onCopy, !value.isEmpty {
                    Button("Copy", action: onCopy).buttonStyle(.comic(Ink.yellow, size: 14, height: 30))
                }
            }
            .padding(.vertical, 12)
            if !last { Rectangle().fill(Ink.ink.opacity(0.18)).frame(height: 2) }
        }
    }
}

// MARK: - Key

struct KeyDetail: View {
    let login: Login
    let reused: Bool
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState
    @State private var reveal = false

    var body: some View {
        let weak = Strength.isWeak(login.password)
        VStack(alignment: .leading, spacing: 22) {
            Panel(tag: "1 · \(login.site)", pad: 22) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(login.site.uppercased()).font(.display(44)).lineLimit(1).minimumScaleFactor(0.5)
                    InfoRow(label: "Username", value: login.username, last: true) { store.copy(login.username, label: "Username", sensitive: false) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("PASSWORD").font(.display(13)).opacity(0.7)
                        HStack(spacing: 12) {
                            Text(reveal ? login.password : String(repeating: "•", count: 14))
                                .font(.system(size: 22, weight: .bold, design: .monospaced)).foregroundStyle(Ink.yellow)
                                .textSelection(.enabled).lineLimit(1).minimumScaleFactor(0.5)
                            Spacer()
                            Button(reveal ? "Hide" : "Show") { reveal.toggle() }.buttonStyle(.comic(size: 14, height: 32))
                            Button("Copy") { store.copy(login.password, label: "Password") }.buttonStyle(.comic(Ink.yellow, size: 14, height: 32))
                        }
                        .padding(.horizontal, 16).padding(.vertical, 12)
                        .background(Ink.ink)
                    }
                    HStack(alignment: .center) {
                        StrengthBoxes(score: Strength.score(login.password))
                        Spacer()
                        Text("Cracked in: \(weak ? "Easy to guess" : Strength.crackTime(login.password))".uppercased()).font(.display(15))
                    }
                    if weak { Bubble(text: "This password is weak — easy to guess. Edit it and hit GENERATE.", fill: Ink.pink) }
                    if reused { Bubble(text: "This password is used on another account too.", fill: Ink.pink) }
                    HStack(spacing: 12) {
                        Text("Fill anywhere with ⌥⌘\\ · save from a page with ⌥⌘S").font(.system(size: 12, weight: .medium)).opacity(0.65)
                        Spacer()
                        Button("Edit") { ui.sheet = .login(login) }.buttonStyle(.comic())
                        Button("Delete") { store.delete(login, in: \.logins); ui.login = nil }.buttonStyle(.comic(Ink.pink))
                    }
                }
            }
        }
    }
}

// MARK: - Code

struct CodeDetail: View {
    let account: OTPAccount
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let a = account
            let code = TOTP.code(secret: a.secret, date: ctx.date, digits: a.digits, period: a.period)
            let next = TOTP.code(secret: a.secret, date: ctx.date.addingTimeInterval(Double(a.period)), digits: a.digits, period: a.period)
            let left = a.period - Int(ctx.date.timeIntervalSince1970) % a.period
            Panel(fill: Ink.yellow, tag: "1 · \(a.issuer.isEmpty ? "Account" : a.issuer)", fg: Ink.ink, pad: 26) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(a.account.isEmpty ? " " : a.account).font(.system(size: 15, weight: .semibold))
                    Text(code.map(spaced) ?? "––– –––").font(.display(120)).contentTransition(.numericText())
                        .lineLimit(1).minimumScaleFactor(0.5)
                    PowerBar(label: "NEW CODE IN \(left)s", fraction: Double(left) / Double(a.period),
                             tint: left <= 5 ? Ink.pink : Ink.violet, showPercent: false)
                    HStack {
                        Text("Tap to copy · next: \(next.map(spaced) ?? "—")".uppercased()).font(.display(18))
                        Spacer()
                        Button("Copy") { if let code { store.copy(code, label: "\(a.issuer) code") } }.buttonStyle(.comic(Ink.ink, text: Ink.yellow))
                        Button("Delete") { store.delete(a, in: \.otps); ui.code = nil }.buttonStyle(.comic(Ink.pink))
                    }
                }
                .contentShape(.rect)
                .onTapGesture { if let code { store.copy(code, label: "\(a.issuer) code") } }
            }
        }
    }
}

// MARK: - Forms

struct FormSheet<Content: View>: View {
    let title: String
    var tint: Color = Ink.yellow
    let canSave: Bool
    var saveLabel = "Save!"
    let onSave: () -> Void
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Tag(text: title, color: tint)
            VStack(alignment: .leading, spacing: 14) { content }
            HStack(spacing: 14) {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).buttonStyle(.comic(Ink.paper, text: Ink.text))
                Button(saveLabel) { onSave(); dismiss() }.keyboardShortcut(.defaultAction)
                    .buttonStyle(.comic(tint, text: onFill(tint))).disabled(!canSave).opacity(canSave ? 1 : 0.5)
            }
            .padding(.top, 4)
        }
        .padding(26)
        .frame(width: 500)
        .background(Halftone())
    }
}

struct CardForm: View {
    @State var card: Card
    let onSave: (Card) -> Void

    var body: some View {
        FormSheet(title: card.number.isEmpty ? "New card" : "Edit card", tint: Ink.pink, canSave: (12...19).contains(card.digits.count), onSave: { onSave(card) }) {
            ComicCard(card: card, revealed: true, width: 360).frame(maxWidth: .infinity).padding(.bottom, 6)
            HStack(spacing: 12) {
                ComicField(label: "Nickname", text: $card.nickname, prompt: "Sapphire", tint: Ink.pink)
                ComicField(label: "Name on card", text: $card.holder, tint: Ink.pink)
            }
            ComicField(label: "Number", text: $card.number, prompt: "12–19 digits", mono: true, tint: Ink.pink)
            HStack(spacing: 12) {
                ComicField(label: "Expires", text: $card.expiry, prompt: "MM/YY", mono: true, tint: Ink.pink)
                ComicField(label: "Security code", text: $card.cvv, mono: true, secure: true, tint: Ink.pink)
            }
            HStack(spacing: 10) {
                Text("COLOUR").font(.display(13)).opacity(0.75)
                ForEach(cardFills.indices, id: \.self) { i in
                    Rectangle().fill(cardFills[i]).frame(width: 26, height: 26)
                        .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: card.style % cardFills.count == i ? 4 : 2))
                        .onTapGesture { card.style = i }
                }
            }
        }
    }
}

struct LoginForm: View {
    @State var login: Login
    let onSave: (Login) -> Void
    @State private var show = false

    var body: some View {
        FormSheet(title: login.site.isEmpty ? "New key" : "Edit key", tint: Ink.teal, canSave: !login.site.isEmpty && !login.password.isEmpty, onSave: {
            login.updated = .now
            onSave(login)
        }) {
            ComicField(label: "Website or app", text: $login.site, prompt: "example.com", tint: Ink.teal)
            ComicField(label: "Username or email", text: $login.username, prompt: "you@example.com", tint: Ink.teal)
            ComicField(label: "Password", text: $login.password, mono: show, secure: !show, tint: Ink.teal) {
                Button { show.toggle() } label: { Image(systemName: show ? "eye.slash" : "eye") }.buttonStyle(.plain)
            }
            HStack {
                StrengthBoxes(score: Strength.score(login.password))
                Spacer()
                Button("Generate") { login.password = Strength.generate(); show = true }.buttonStyle(.comic(Ink.yellow, size: 15, height: 34))
            }
        }
    }
}

struct CodeForm: View {
    let onSave: (OTPAccount) -> Void
    @State private var acc = OTPAccount()
    @State private var uri = ""
    @State private var byLink = true
    @State private var showKey = false

    var body: some View {
        let parsed = byLink ? TOTP.parse(uri) : nil
        let draft = parsed ?? acc
        let valid = byLink ? parsed != nil : TOTP.base32(acc.secret) != nil
        FormSheet(title: "New code", tint: Ink.violet, canSave: valid, saveLabel: "Add code!", onSave: { onSave(draft) }) {
            // live preview of the code it will make
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text((draft.issuer.isEmpty ? "Your code" : draft.issuer).uppercased()).font(.display(16))
                        Text(valid ? "LIVE — THIS IS YOUR CODE" : "PREVIEW").font(.display(12)).opacity(0.7)
                    }
                    Spacer()
                    Text(valid ? spaced(TOTP.code(secret: draft.secret, date: ctx.date, digits: draft.digits, period: draft.period) ?? "") : "––– –––")
                        .font(.display(40))
                }
                .foregroundStyle(Ink.ink)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .comicBox(Ink.yellow)
            }
            HStack(spacing: 12) {
                Button("Setup link") { byLink = true }.buttonStyle(.comic(byLink ? Ink.violet : Ink.paper, text: byLink ? .white : Ink.text, size: 15, height: 34))
                Button("Setup key") { byLink = false }.buttonStyle(.comic(byLink ? Ink.paper : Ink.violet, text: byLink ? Ink.text : .white, size: 15, height: 34))
            }
            if byLink {
                ComicField(label: "Setup link", text: $uri, prompt: "otpauth://totp/…", mono: true, tint: Ink.violet)
                HStack {
                    Button("Paste") {
                        if let s = NSPasteboard.general.string(forType: .string) { uri = s.trimmingCharacters(in: .whitespacesAndNewlines) }
                    }
                    .buttonStyle(.comic(size: 14, height: 30))
                    Spacer()
                    if !uri.isEmpty {
                        Text(parsed == nil ? "Not a valid otpauth:// link" : "Link recognised")
                            .font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.ink)
                            .padding(.horizontal, 6).background(parsed == nil ? Ink.pink : Ink.teal)
                    }
                }
                Text("Sites show this as a QR code — most also offer “Can't scan? Copy link”.").font(.system(size: 12)).opacity(0.65)
            } else {
                HStack(spacing: 12) {
                    ComicField(label: "Issuer", text: $acc.issuer, prompt: "GitHub", tint: Ink.violet)
                    ComicField(label: "Account", text: $acc.account, prompt: "you@example.com", tint: Ink.violet)
                }
                ComicField(label: "Setup key", text: $acc.secret, prompt: "JBSW Y3DP EHPK 3PXP", mono: true, secure: !showKey, tint: Ink.violet) {
                    Button { showKey.toggle() } label: { Image(systemName: showKey ? "eye.slash" : "eye") }.buttonStyle(.plain)
                }
                if !acc.secret.isEmpty && TOTP.base32(acc.secret) == nil {
                    Text("Setup keys use only letters A–Z and digits 2–7").font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Ink.ink).padding(.horizontal, 6).background(Ink.pink)
                }
            }
        }
    }
}
