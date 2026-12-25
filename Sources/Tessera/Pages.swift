import SwiftUI
import AppKit

// MARK: - Section page: the list on the left, the open item on a black screen at the right

struct SectionPage: View {
    let route: Route
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var clips: ClipStore
    @EnvironmentObject private var ui: UIState
    @Environment(\.colorScheme) private var scheme

    /// The always-black item screen, lifted a little when the window is black too.
    private var black: Color { scheme == .dark ? Color(hex: "#1A1A1A")! : DS.ink }
    private var count: Int { route == .clips ? clips.clips.count : store.count(route) }

    var body: some View {
        if count == 0 {
            EmptySection(route: route)
        } else {
            HStack(alignment: .top, spacing: 26) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        summary.enter(0.1, y: 16)
                        if let chart, ui.query.isEmpty { LineChart(data: chart).frame(height: 210).padding(.top, 18).id(chart) }
                        rows
                    }
                    .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, 26)
                }
                .scrollIndicators(.never)
                .frame(width: 400)
                ZStack { detail }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(black)
                    .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                    .environment(\.colorScheme, .dark)
                    .foregroundStyle(.white)
                    .padding(.bottom, 24)
                    .enter(0.1, 0.7, y: 20, scale: 0.97)
            }
            .padding(.leading, 18).padding(.trailing, 26)
            .onAppear(perform: selectFirst)
        }
    }

    private var chart: ChartData? {
        switch route {
        case .notes: .activity(store.vault.notes.map(\.updated))
        case .passwords: .strength(store.vault.logins)
        case .clips: .activity(clips.clips.map(\.date), of: "clip")
        default: nil
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(route == .passwords ? "Key strength · \(route.counted(count))" : route == .clips ? "On this Mac · keeps \(clips.limit)" : "In your vault")
                .font(.ds(17)).foregroundStyle(DS.muted)
            Group {
                if route == .passwords {
                    CountUp(store.vault.logins.map { Strength.score($0.password) }.reduce(0, +) * 25 / count) { "\($0)%" }
                } else {
                    CountUp(count) { route.counted($0) }
                }
            }
            .font(.ds(44, .semibold))
            if route == .clips, let e = clips.loadError { Text(e).font(.ds(12)).foregroundStyle(DS.danger) }
        }
    }

    private func hit(_ s: String) -> Bool { ui.query.isEmpty || s.localizedCaseInsensitiveContains(ui.query) }

    @ViewBuilder private var rows: some View {
        let v = store.vault
        switch route {
        case .notes:
            list(v.notes.filter { hit("\($0.title) \($0.body)") }.sorted { $0.updated > $1.updated }) { i, n in
                BigRow(index: i, title: n.name, subtitle: "\(relativeDay(n.updated))  •  \(n.words) word\(n.words == 1 ? "" : "s")", detail: n.preview, selected: ui.note == n.id,
                       actionSymbol: "trash", actionLabel: "Delete note", open: { ui.select(n.id, in: route) }, action: { delete(n) }) { Glyph("note.text", size: 30) }
            }
        case .cards:
            // each card tucked behind the next, its top strip showing
            let cards = v.cards.filter { hit("\($0.nickname) \($0.holder) \($0.brand)") }
            list(cards, spacing: -88) { _, c in
                Button { ui.select(c.id, in: route) } label: { WalletSlot(card: c, selected: ui.card == c.id) }
                    .buttonStyle(PressStyle(lift: 1.008, down: 0.98))
                    .accessibilityAddTraits(ui.card == c.id ? .isSelected : [])
                    .contextMenu { Button("Delete", role: .destructive) { delete(c) } }
            }
            .padding(.trailing, 14)
        case .passwords:
            let reused = v.reusedIDs
            list(v.logins.filter { hit("\($0.site) \($0.username)") }.sorted { $0.site.lowercased() < $1.site.lowercased() }) { i, l in
                BigRow(index: i, title: l.site, subtitle: l.username.isEmpty ? "No username" : l.username,
                       value: reused.contains(l.id) && !Strength.isWeak(l.password) ? "Reused" : StrengthMeter.names[Strength.score(l.password)], selected: ui.login == l.id,
                       actionSymbol: "doc.on.doc", actionLabel: "Copy password", open: { ui.select(l.id, in: route) }, action: { store.copy(l.password, label: "Password") }) { LetterBadge(text: l.site) }
                    .contextMenu { Button("Delete", role: .destructive) { delete(l) } }
            }
        case .clips:
            list(clips.clips.filter { hit($0.text) }) { i, c in
                BigRow(index: i, title: c.preview, subtitle: "\(c.age)  •  \(c.sizeLabel)", detail: c.pinned ? "Pinned" : "", selected: ui.clip == c.id,
                       actionSymbol: "doc.on.doc", actionLabel: "Copy again", open: { ui.select(c.id, in: route) }, action: { clips.copy(c); store.flash("Copied") }) { ClipBadge(clip: c, icon: 30) }
                    .contextMenu { Button("Delete", role: .destructive) { delete(c) } }
            }
        default:
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                list(v.otps.filter { hit("\($0.issuer) \($0.account)") }) { i, a in
                    let code = TOTP.code(secret: a.secret, date: ctx.date, digits: a.digits, period: a.period)
                    BigRow(index: i, title: a.issuer.isEmpty ? "Account" : a.issuer, subtitle: a.account, value: code.map(spaced) ?? "––– –––", selected: ui.code == a.id,
                           actionSymbol: "doc.on.doc", actionLabel: "Copy code", open: { ui.select(a.id, in: route) }, action: { if let code { store.copy(code, label: "\(a.issuer) code") } }) {
                        LetterBadge(text: a.issuer).overlay { TimerRing(left: a.secondsLeft(at: ctx.date), period: a.period, width: 4, label: 0).padding(3) }
                    }
                    .contextMenu { Button("Delete", role: .destructive) { delete(a) } }
                }
            }
        }
    }

    private func list<T: Identifiable, R: View>(_ items: [T], spacing: CGFloat = 16, @ViewBuilder row: @escaping (Int, T) -> R) -> some View where T.ID == UUID {
        VStack(alignment: .leading, spacing: 16) {
            SectionTitle(ui.query.isEmpty ? route == .cards ? "Your Cards" : "All \(route == .clips ? "Clips" : route.title)" : "Results", detail: "\(items.count) shown")
            if items.isEmpty { Text("Nothing matches “\(ui.query)”.").font(.ds(16)).foregroundStyle(DS.muted) }
            LazyVStack(spacing: spacing) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                    row(i, item).rise(i).transition(.asymmetric(insertion: .opacity, removal: .offset(x: -80).combined(with: .opacity)))
                }
            }
            .animation(.ease(0.35), value: items.map(\.id))
        }
        .padding(.top, 24)
    }

    // every delete asks first
    private func delete(_ n: Note) { ui.confirmDelete("note", n.name) { store.delete(n, in: \.notes) } }
    private func delete(_ c: Card) { ui.confirmDelete("card", c.nickname.isEmpty ? c.brand : c.nickname) { store.delete(c, in: \.cards) } }
    private func delete(_ l: Login) { ui.confirmDelete("key", l.site) { store.delete(l, in: \.logins) } }
    private func delete(_ a: OTPAccount) { ui.confirmDelete("code", a.issuer) { store.delete(a, in: \.otps) } }
    private func delete(_ c: Clip) { ui.confirmDelete("clip", String(c.preview.prefix(60))) { clips.delete(c) } }

    @ViewBuilder private var detail: some View {
        let v = store.vault
        Group {
            switch route {
            case .notes:
                if let n = v.notes.first(where: { $0.id == ui.note }) {
                    NoteDetail(note: Binding(get: { store.vault.notes.first { $0.id == n.id } ?? n },
                                             set: { guard $0 != store.vault.notes.first(where: { $0.id == n.id }) else { return }   // a click into the text is no change
                                                    var new = $0; new.updated = .now
                                                    if let i = store.vault.notes.firstIndex(where: { $0.id == n.id }) { store.vault.notes[i] = new } }),
                               onDelete: { delete(n) }).id(n.id)
                } else { pick }
            case .cards:
                if let c = v.cards.first(where: { $0.id == ui.card }) { CardDetail(card: c) { delete(c) }.id(c.id) } else { pick }
            case .passwords:
                if let l = v.logins.first(where: { $0.id == ui.login }) { KeyDetail(login: l, reused: v.reusedIDs.contains(l.id)) { delete(l) }.id(l.id) } else { pick }
            case .clips:
                if let c = clips.clips.first(where: { $0.id == ui.clip }) { ClipDetail(clip: c) { delete(c) }.id(c.id) } else { pick }
            default:
                if let a = v.otps.first(where: { $0.id == ui.code }) { CodeDetail(account: a) { delete(a) }.id(a.id) } else { pick }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(black)
        .transition(.page)
    }

    private var pick: some View { Color.clear.onAppear(perform: selectFirst) }

    private func selectFirst() {
        let v = store.vault
        let ids: [UUID] = switch route {
        case .notes: v.notes.sorted { $0.updated > $1.updated }.map(\.id)
        case .cards: v.cards.map(\.id)
        case .passwords: v.logins.sorted { $0.site.lowercased() < $1.site.lowercased() }.map(\.id)
        case .clips: clips.clips.map(\.id)
        default: v.otps.map(\.id)
        }
        if let now = ui.selected(in: route), ids.contains(now) { return }
        if let first = ids.first { ui.select(first, in: route) }
    }
}

struct EmptySection: View {
    let route: Route
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        VStack(spacing: 16) {
            CircleIcon(symbol: route.symbol, tone: .blue, size: 96).pop(0.1).pulse(DS.blue, reach: 20)
            Text(copy.title).font(.ds(38, .bold)).padding(.top, 8).rise(1)
            Text(copy.hint).font(.ds(17)).foregroundStyle(DS.muted).multilineTextAlignment(.center).rise(2)
            if let add = copy.add {
                Button { store.add(in: route, ui) } label: { WidePill(title: add) }
                    .buttonStyle(PressStyle()).frame(width: 220).padding(.top, 8).rise(3)
            }
        }
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var copy: (title: String, hint: String, add: String?) {
        switch route {
        case .notes: ("Nothing written yet", "Notes are sealed the moment you type.", "Add Note")
        case .cards: ("Your wallet is empty", "Cards stay on this Mac.", "Add Card")
        case .passwords: ("No keys yet", "Weak and reused passwords get flagged for you.", "Add Key")
        case .clips: ("Nothing copied yet", "Copy text in any app and it lands here. \(Shortcut.current.label) opens it from anywhere.", nil)
        default: ("No codes yet", "Paste the otpauth:// link a site gives you for two-factor sign-in.", "Add Code")
        }
    }
}

// MARK: - The black item screen: header, big figure with the turning star, pill rows, action bar

struct DetailPage<Content: View, Bar: View>: View {
    let title: String
    var onEdit: (() -> Void)? = nil
    let onDelete: () -> Void
    var scrolls = true
    @ViewBuilder var content: Content
    @ViewBuilder var bar: Bar

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Color.clear.frame(width: onEdit == nil ? 48 : 104, height: 48)
                Text(title).font(.ds(20, .bold)).lineLimit(1).frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
                if let onEdit { CircleButton(symbol: "pencil", label: "Edit", tone: .raisedDark, size: 48, action: onEdit) }
                CircleButton(symbol: "trash", label: "Delete", tone: .raisedDark, size: 48, action: onDelete)
            }
            .padding(.bottom, 14)
            .enter(0, 0.5, y: -16)
            if scrolls {
                ScrollView { VStack(alignment: .leading, spacing: 10) { content }.padding(.bottom, 16) }.scrollIndicators(.never)
            } else {
                VStack(alignment: .leading, spacing: 10) { content }.padding(.bottom, 16)
            }
            bar.enter(0.35)
        }
        .padding(24)
    }
}

/// Caption over the big figure, with the star beside it.
struct Headline<Figure: View>: View {
    let caption: String
    @ViewBuilder var figure: Figure
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(caption).font(.ds(18)).foregroundStyle(Color(white: 0.79)).monospacedDigit()
            figure
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) { Star(size: 34).padding(.trailing, 8).padding(.top, 4) }
        .padding(.bottom, 12)
        .enter(0.1)
    }
}

private extension View {
    /// Detail rows rise in one after another.
    func line(_ i: Int) -> some View { enter(0.25 + Double(i) * 0.05, 0.45, y: 30, scale: 0.96) }
}

// MARK: - Note

struct NoteDetail: View {
    @Binding var note: Note
    let onDelete: () -> Void
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState
    @FocusState private var titleFocused: Bool

    var body: some View {
        DetailPage(title: "Note", onDelete: onDelete, scrolls: false) {
            Headline(caption: "Last edited · \(relativeDay(note.updated))") {
                TextField("", text: $note.title, prompt: Text("Title").foregroundStyle(Color(white: 0.47)), axis: .vertical)
                    .textFieldStyle(.plain).font(.ds(38, .bold)).accessibilityLabel("Title").padding(.trailing, 60)
                    .focused($titleFocused).onSubmit { titleFocused = false }
            }
            TextEditor(text: $note.body)
                .onChange(of: note.body) { old, new in
                    // typed "=" after some arithmetic → write the answer after it
                    guard new.count == old.count + 1 else { return }
                    let at = zip(old, new).prefix { $0 == $1 }.count
                    if let done = Calc.afterEquals(new, at: at) { note.body = done }
                }
                .font(.ds(18)).lineSpacing(8)
                .scrollContentBackground(.hidden).scrollIndicators(.never)
                .overlay(alignment: .topLeading) {
                    if note.body.isEmpty { Text("Start typing… (try 12*3+4=)").font(.ds(18)).foregroundStyle(Color(white: 0.47)).padding(.leading, 5).allowsHitTesting(false) }
                }
                .padding(18)
                .frame(maxHeight: .infinity)
                .background(Color(hex: "#242424")!, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .line(0)
        } bar: {
            ActionBar(title: "Saved · \(note.words) word\(note.words == 1 ? "" : "s"), \(note.body.count) characters", symbol: "plus",
                      leadingSymbol: "doc.on.doc", leadingLabel: "Copy note",
                      leadingAction: { store.copy(note.body, label: "Note", sensitive: false) }, action: { store.newNote(ui) })
                .help("New note (⌘N)")
        }
        .tint(DS.lime)
        .onAppear { if note.title.isEmpty && note.body.isEmpty { titleFocused = true } }
    }
}

// MARK: - Card

struct CardDetail: View {
    let card: Card
    let onDelete: () -> Void
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState
    @State private var flipped = false
    @State private var number = false
    @State private var cvv = false

    var body: some View {
        DetailPage(title: card.nickname.isEmpty ? card.brand : card.nickname, onEdit: { ui.sheet = .card(card) }, onDelete: onDelete) {
            PaymentCard(card: card, revealed: number, width: 340, flipped: $flipped)
                .frame(maxWidth: .infinity).padding(.bottom, 12).enter(0.1, 0.7, y: 20, scale: 0.94)
            DetailRow(symbol: "creditcard", label: "Card number", value: number ? card.grouped : "•••• •••• •••• \(card.last4)") {
                RowButton(number ? "eye.slash" : "eye", number ? "Hide card number" : "Show card number") { number.toggle() }
            }
            .line(0)
            DetailRow(symbol: "note.text", label: "Name on card", value: card.holder) { copy(card.holder, "Name") }.line(1)
            DetailRow(symbol: "lock.rotation", label: "Expires", value: card.expiry) { copy(card.expiry, "Expiry") }.line(2)
            DetailRow(symbol: "lock.shield", label: "Security code", value: card.cvv.isEmpty || cvv ? card.cvv : "•••") {
                RowButton(cvv ? "eye.slash" : "eye", cvv ? "Hide security code" : "Show security code") { cvv.toggle() }
                RowButton("doc.on.doc", "Copy security code") { store.copy(card.cvv, label: "Security code") }
            }
            .line(3)
        } bar: {
            ActionBar(title: "Copy card number", symbol: "doc.on.doc", leadingSymbol: "arrow.triangle.2.circlepath", leadingLabel: "Flip the card",
                      leadingAction: { flipped.toggle() }, action: { store.copy(card.digits, label: "Card number") })
        }
    }

    @ViewBuilder private func copy(_ value: String, _ label: String) -> some View {
        if !value.isEmpty { RowButton("doc.on.doc", "Copy \(label.lowercased())") { store.copy(value, label: label, sensitive: false) } }
    }
}

// MARK: - Key

struct KeyDetail: View {
    let login: Login
    let reused: Bool
    let onDelete: () -> Void
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState
    @State private var reveal = false

    var body: some View {
        let weak = Strength.isWeak(login.password)
        DetailPage(title: login.site, onEdit: { ui.sheet = .login(login) }, onDelete: onDelete) {
            Headline(caption: "Password strength") {
                Text(reused && !weak ? "Reused" : StrengthMeter.names[Strength.score(login.password)]).font(.ds(52, .bold))
            }
            DetailRow(symbol: "note.text", label: "Username", value: login.username) {
                if !login.username.isEmpty { RowButton("doc.on.doc", "Copy username") { store.copy(login.username, label: "Username", sensitive: false) } }
            }
            .line(0)
            DetailRow(symbol: "key", label: "Password", value: reveal ? login.password : String(repeating: "•", count: 12), ink: reveal ? DS.lime : .white, mono: reveal) {
                RowButton(reveal ? "eye.slash" : "eye", reveal ? "Hide password" : "Show password") { reveal.toggle() }
            }
            .line(1)
            DetailRow(symbol: "lock.shield", label: "Time to crack", value: weak ? "Easy to guess" : Strength.crackTime(login.password)) { EmptyView() }.line(2)
            DetailRow(symbol: "lock.rotation", label: "Last changed", value: relativeDay(login.updated)) { EmptyView() }.line(3)
            if weak || reused {
                VStack(alignment: .leading, spacing: 2) {
                    Text(weak ? "This password is easy to guess" : "You use this password twice").font(.ds(16, .bold)).foregroundStyle(DS.amber)
                    Text("Click the pencil and generate a strong one, then change it on \(login.site) too.").font(.ds(14)).foregroundStyle(Color(hex: "#C9BFA8")!)
                }
                .padding(.horizontal, 20).padding(.vertical, 14).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: "#2A1F00")!, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .line(4)
            }
            Text("Fill it anywhere with ⌥⌘\\  ·  save one from a page with ⌥⌘S").font(.ds(13)).foregroundStyle(Color(white: 0.6))
                .frame(maxWidth: .infinity).padding(.top, 6).line(5)
        } bar: {
            ActionBar(title: "Copy password", symbol: "doc.on.doc", leadingSymbol: reveal ? "eye.slash" : "eye", leadingLabel: reveal ? "Hide password" : "Show password",
                      leadingAction: { reveal.toggle() }, action: { store.copy(login.password, label: "Password") })
        }
    }
}

// MARK: - Code

struct CodeDetail: View {
    let account: OTPAccount
    let onDelete: () -> Void
    @EnvironmentObject private var store: Store

    var body: some View {
        let a = account
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let code = TOTP.code(secret: a.secret, date: ctx.date, digits: a.digits, period: a.period)
            let next = TOTP.code(secret: a.secret, date: ctx.date.addingTimeInterval(Double(a.period)), digits: a.digits, period: a.period)
            let left = a.secondsLeft(at: ctx.date)
            let copy = { if let code { store.copy(code, label: "\(a.issuer) code") } }
            DetailPage(title: a.issuer.isEmpty ? "Account" : a.issuer, onDelete: onDelete) {
                Headline(caption: "New code in \(left)s") {
                    Button(action: copy) {
                        ZStack {
                            Text(code.map(spaced) ?? "––– –––").font(.ds(84, .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                                .id(code)
                                .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .move(edge: .top).combined(with: .opacity)))
                        }
                        .animation(.ease(0.5), value: code).clipped()
                    }
                    .buttonStyle(PressStyle(lift: 1.005)).help("Copy code")
                }
                Barcode(fraction: Double(left) / Double(max(a.period, 1)), lit: left <= 5 ? DS.amber : DS.lime)
                    .frame(height: 34).padding(.horizontal, 26).padding(.vertical, 13)
                    .background(DS.line, in: Capsule(style: .circular)).line(0)
                DetailRow(symbol: "lock.rotation", label: "Next code", value: next.map(spaced) ?? "") { EmptyView() }.line(1)
                DetailRow(symbol: "note.text", label: "Account", value: a.account) {
                    if !a.account.isEmpty { RowButton("doc.on.doc", "Copy account") { store.copy(a.account, label: "Account", sensitive: false) } }
                }
                .line(2)
                DetailRow(symbol: "arrow.triangle.2.circlepath", label: "Refreshes", value: "Every \(a.period) seconds · \(a.digits) digits") { EmptyView() }.line(3)
            } bar: {
                ActionBar(title: "Copy code", symbol: "doc.on.doc", leadingSymbol: "", leadingLabel: "Copy code", leadingAction: copy, action: copy)
                    .overlay(alignment: .leading) {
                        TimerRing(left: left, period: a.period, color: DS.lime, width: 4, label: 20).padding(5).frame(width: 62, height: 62).padding(.leading, 6).allowsHitTesting(false)
                    }
            }
        }
    }
}

/// The seconds left, as a barcode losing its bars.
struct Barcode: View {
    let fraction: Double
    let lit: Color
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<46, id: \.self) { k in
                RoundedRectangle(cornerRadius: 1).fill(Double(k) < 46 * fraction ? lit : Color(white: 0.29)).frame(width: CGFloat((k * 7 + 4) % 3 + 2))
                if k < 45 { Spacer(minLength: 0) }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Clip

struct ClipDetail: View {
    let clip: Clip
    let onDelete: () -> Void
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var clips: ClipStore

    var body: some View {
        let kind = clip.kind, app = AppInfo.lookup(clip.app)
        DetailPage(title: clip.pinned ? "Pinned Clip" : "Clip", onDelete: onDelete) {
            Headline(caption: "Copied from") { Text(app?.name ?? "This Mac").font(.ds(44, .bold)).lineLimit(1) }
            Group {
                if kind == .color, let c = Color(hex: clip.trimmed) {
                    RoundedRectangle(cornerRadius: 28, style: .continuous).fill(c).frame(height: 150)
                }
                Text(clip.text)
                    .font(kind == .code ? .system(size: 15, design: .monospaced) : .ds(clip.text.count < 80 ? 24 : 17))
                    .lineSpacing(6).textSelection(.enabled)
                    .padding(22).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: "#242424")!, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
            .line(0)
            DetailRow(symbol: "lock.rotation", label: "Copied", value: clip.date.formatted(date: .abbreviated, time: .shortened)) { EmptyView() }.line(1)
            DetailRow(symbol: kind.symbol, label: "Size", value: clip.sizeLabel) { EmptyView() }.line(2)
        } bar: {
            ActionBar(title: "Copy again", symbol: "doc.on.doc", leadingSymbol: clip.pinned ? "pin.fill" : "pin", leadingLabel: clip.pinned ? "Unpin" : "Pin",
                      leadingAction: { withAnimation(DS.spring) { clips.togglePin(clip) } }, action: { clips.copy(clip); store.flash("Copied") })
        }
    }
}

// MARK: - Forms

struct FormSheet<Content: View>: View {
    let title: String
    let canSave: Bool
    var saveLabel = "Save"
    let onSave: () -> Void
    @ViewBuilder var content: Content
    @Environment(\.closeSheet) private var close

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).font(.ds(24, .bold)).padding(.top, 6).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
            content
            HStack(spacing: 10) {
                Button { close() } label: { GhostPill(title: "Cancel") }.frame(width: 120)
                Button { onSave(); close() } label: { WidePill(title: saveLabel, tone: .blue) }
                    .keyboardShortcut(.defaultAction).disabled(!canSave)
            }
            .buttonStyle(PressStyle(lift: 1.01, down: 0.96))
            .padding(.top, 6)
        }
        .foregroundStyle(DS.text)
        .padding(.horizontal, 28).padding(.bottom, 26)
        .frame(width: 540)
    }
}

struct CardForm: View {
    @State var card: Card
    let onSave: (Card) -> Void
    @State private var flipped = false

    var body: some View {
        FormSheet(title: card.number.isEmpty ? "New Card" : "Edit Card", canSave: (12...19).contains(card.digits.count), onSave: { card.updated = .now; onSave(card) }) {
            PaymentCard(card: card, revealed: true, width: 330, flipped: $flipped).frame(maxWidth: .infinity).padding(.bottom, 4)
                .animation(DS.spring, value: card.style)
            HStack(spacing: 12) {
                Field(label: "Nickname", text: $card.nickname, prompt: "Sapphire", autofocus: true)
                Field(label: "Name on card", text: $card.holder)
            }
            Field(label: "Number", text: $card.number, prompt: "12–19 digits", mono: true)
            HStack(spacing: 12) {
                Field(label: "Expires", text: $card.expiry, prompt: "MM/YY", mono: true)
                Field(label: "Security code", text: $card.cvv, mono: true, secure: true)
            }
            HStack(spacing: 10) {
                Text("Colour").font(.ds(13)).foregroundStyle(DS.muted).padding(.leading, 16)
                ForEach(cardStyles.indices, id: \.self) { i in
                    let on = card.style % cardStyles.count == i
                    Button { card.style = i } label: {
                        Circle().fill(cardStyles[i].fill).frame(width: 28, height: 28)
                            .overlay { Circle().strokeBorder(DS.text.opacity(0.2)) }
                            .padding(4)
                            .overlay { if on { Circle().strokeBorder(DS.blue, lineWidth: 2) } }
                    }
                    .buttonStyle(PressStyle(lift: 1.1))
                    .accessibilityLabel("Colour \(i + 1)")
                    .accessibilityAddTraits(on ? .isSelected : [])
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
        FormSheet(title: login.site.isEmpty ? "New Key" : "Edit Key", canSave: !login.site.isEmpty && !login.password.isEmpty, onSave: {
            login.updated = .now
            onSave(login)
        }) {
            Field(label: "Website or app", text: $login.site, prompt: "example.com", autofocus: true)
            Field(label: "Username or email", text: $login.username, prompt: "you@example.com")
            Field(label: "Password", text: $login.password, mono: show, secure: !show) { RevealButton(show: $show) }
            HStack {
                StrengthMeter(score: Strength.score(login.password))
                Spacer()
                Button("Generate") { login.password = Strength.generate(); show = true }.buttonStyle(.pill(.lime, height: 40))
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
        FormSheet(title: "New Code", canSave: valid, saveLabel: "Add Code", onSave: { onSave(draft) }) {
            // live preview of the code it will make
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                VStack(alignment: .leading, spacing: 0) {
                    Text(draft.issuer.isEmpty ? "Your code" : draft.issuer).font(.ds(16)).foregroundStyle(Color(white: 0.79))
                    Text(valid ? spaced(TOTP.code(secret: draft.secret, date: ctx.date, digits: draft.digits, period: draft.period) ?? "") : "––– –––")
                        .font(.ds(42, .bold)).monospacedDigit().contentTransition(.numericText())
                }
                .foregroundStyle(.white).padding(.horizontal, 24).padding(.vertical, 18).frame(maxWidth: .infinity, alignment: .leading)
                .background(Silk(base: Color(hex: "#0D0D0D")!)).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            }
            Tabs(options: [(true, "Setup link"), (false, "Setup key")], pick: $byLink)
            if byLink {
                Field(label: "Setup link", text: $uri, prompt: "otpauth://totp/…", mono: true, autofocus: true) {
                    Button("Paste") {
                        if let s = NSPasteboard.general.string(forType: .string) { uri = s.trimmingCharacters(in: .whitespacesAndNewlines) }
                    }
                    .buttonStyle(.pill(.lime, height: 32))
                }
                if !uri.isEmpty { check(parsed == nil ? "Not a valid otpauth:// link" : "Link recognised", ok: parsed != nil) }
                Text("Sites show this as a QR code. Most also offer “Can't scan? Copy link”.").font(.ds(12)).foregroundStyle(DS.muted)
            } else {
                HStack(spacing: 12) {
                    Field(label: "Issuer", text: $acc.issuer, prompt: "GitHub")
                    Field(label: "Account", text: $acc.account, prompt: "you@example.com")
                }
                Field(label: "Setup key", text: $acc.secret, prompt: "JBSW Y3DP EHPK 3PXP", mono: true, secure: !showKey) { RevealButton(show: $showKey) }
                if !acc.secret.isEmpty && TOTP.base32(acc.secret) == nil { check("Setup keys use only letters A–Z and digits 2–7", ok: false) }
            }
        }
        .animation(.ease(0.35), value: byLink)
    }

    private func check(_ text: String, ok: Bool) -> some View {
        Label(text, systemImage: ok ? "checkmark.circle.fill" : "xmark.circle.fill").font(.ds(13, .medium))
            .foregroundStyle(ok ? DS.blue : DS.danger).padding(.leading, 16)
    }
}
