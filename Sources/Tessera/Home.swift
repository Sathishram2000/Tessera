import SwiftUI
import CryptoKit


// MARK: - Home: the vault's four glass objects side by side

let carouselItems: [Route] = [.notes, .cards, .codes, .passwords]

struct HomeView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                TimelineView(.everyMinute) { ctx in
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text(ctx.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))
                            .font(.system(size: 54, weight: .bold, design: .rounded)).monospacedDigit()
                        Text(ctx.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                            .font(.system(size: 17, weight: .medium)).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button { ui.sheet = .sync } label: {
                    Label("Sync to phone", systemImage: "qrcode").font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 6).padding(.vertical, 4)
                }
                .buttonStyle(.glass).controlSize(.large)
                .help("Copy everything to Tessera on Android with a QR code")
                VaultSeal()
            }
            .padding(.horizontal, 56).padding(.top, 40)

            if let err = store.loadError {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12)).textSelection(.enabled)
                    .padding(14).glassPanel(16, tint: .red)
                    .padding(.horizontal, 56).padding(.top, 10)
            }

            if ui.query.isEmpty {
                Carousel()
            } else {
                SearchResults(query: ui.query).frame(maxWidth: 720).frame(maxWidth: .infinity).padding(.top, 30)
                Spacer()
            }
        }
        .padding(.bottom, 96)
    }
}

/// All four objects at once in a 2×2 grid. Hovering one recolours the scene.
struct Carousel: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        GeometryReader { g in
            let gap: CGFloat = 28, captionH: CGFloat = 74
            let W = g.size.width - 112, H = g.size.height - 40
            let h = max(120, min((W - gap) / 2 / 1.2, (H - gap) / 2 - captionH))
            let cols = 2
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(h * 1.2), spacing: gap), count: cols), spacing: gap) {
                ForEach(carouselItems, id: \.self) { r in tile(r, h: h) }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }

    private func tile(_ r: Route, h: CGFloat) -> some View {
        VStack(spacing: 14) {
            object(r, h: h).modifier(Tilt())
            VStack(spacing: 4) {
                HStack(spacing: 6) {
                    Text(name(r)).font(.system(size: 20, weight: .bold))
                    Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold)).foregroundStyle(r.tint)
                }
                Text(detail(r)).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(height: 50)
        }
        .contentShape(.rect)
        .onTapGesture { ui.go(r) }
        .help("Open \(r.title)")
        .onHover { if $0 { withAnimation(.easeInOut(duration: 0.6)) { ui.homeFocus = r } } }
    }

    @ViewBuilder private func object(_ r: Route, h: CGFloat) -> some View {
        switch r {
        case .cards: WalletObject(w: h * 1.2, h: h)
        case .codes: CodesObject(w: h * 1.2, h: h)
        case .passwords: KeyringObject(w: h * 1.2, h: h)
        default: PaperObject(w: h * 1.2, h: h)
        }
    }

    private func name(_ r: Route) -> String {
        switch r {
        case .cards: "Wallet"
        case .codes: "Codes"
        case .passwords: "Keys"
        default: "Notes"
        }
    }

    private func detail(_ r: Route) -> String {
        let v = store.vault
        switch r {
        case .cards: return v.cards.isEmpty ? "Add a card to fill your wallet" : "\(v.cards.count) card\(v.cards.count == 1 ? "" : "s") · flip one to reveal it"
        case .codes: return v.otps.isEmpty ? "Add a two-factor account" : "\(v.otps.count) account\(v.otps.count == 1 ? "" : "s") · tap the dial to copy"
        case .passwords:
            let reused = v.reusedIDs
            let issues = v.logins.filter { Strength.isWeak($0.password) || reused.contains($0.id) }.count
            return v.logins.isEmpty ? "Hang your first key" : "\(v.logins.count) password\(v.logins.count == 1 ? "" : "s") · \(issues == 0 ? "all healthy" : "\(issues) need attention")"
        default:
            let last = v.notes.map(\.updated).max()
            return last.map { "\(v.notes.count) note\(v.notes.count == 1 ? "" : "s") · last typed \(relativeDay($0))" } ?? "Feed in a fresh sheet"
        }
    }
}

struct VaultSeal: View {
    @EnvironmentObject private var store: Store
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(.green.opacity(0.25)).frame(width: 30, height: 30).scaleEffect(pulse ? 1.25 : 0.85).opacity(pulse ? 0 : 1)
                Image(systemName: "lock.fill").font(.system(size: 15, weight: .semibold)).foregroundStyle(.green)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Sealed on this Mac").font(.system(size: 14, weight: .semibold))
                Text("\(store.count(.home)) items · AES-256 · no network").font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
        .padding(.leading, 14).padding(.trailing, 20).padding(.vertical, 12)
        .glassEffect(.regular, in: .capsule)
        .onAppear { withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) { pulse = true } }
    }
}


/// Tilts content in 3D toward the cursor, like a physical object under your hand.
struct Tilt: ViewModifier {
    @State private var p: CGSize = .zero
    @State private var size: CGSize = .zero
    @State private var hover = false

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .onContinuousHover { phase in
                switch phase {
                case .active(let l) where size.width > 0:
                    hover = true
                    p = CGSize(width: l.x / size.width - 0.5, height: l.y / size.height - 0.5)
                default:
                    hover = false
                    p = .zero
                }
            }
            .scaleEffect(hover ? 1.035 : 1)
            .rotation3DEffect(.degrees(-p.height * 14), axis: (1, 0, 0), perspective: 0.45)
            .rotation3DEffect(.degrees(p.width * 16), axis: (0, 1, 0), perspective: 0.45)
            .animation(.spring(response: 0.45, dampingFraction: 0.65), value: p)
            .animation(.spring(response: 0.45, dampingFraction: 0.65), value: hover)
    }
}

// MARK: - Sleeve: every Home object is something vivid rising out of a Liquid Glass pocket

struct Sleeve<Hero: View, Info: View>: View {
    let w: CGFloat
    let h: CGFloat
    let label: String
    @ViewBuilder var hero: Hero
    @ViewBuilder var info: Info

    var body: some View {
        ZStack(alignment: .bottom) {
            hero
            VStack(spacing: 6) {
                Text(label).font(.system(size: 11, weight: .bold)).tracking(4).foregroundStyle(.secondary)
                info
            }
            .frame(width: w, height: h * 0.46)
            .glassEffect(.regular, in: .rect(cornerRadius: 32))
        }
        .frame(width: w, height: h, alignment: .bottom)
    }
}

// MARK: - Real objects: what each thing actually is, rising out of the glass sleeve

/// Brushed-metal gradient for rings, ferrules and key blades.
let metal = LinearGradient(colors: [Color(hex: 0xF7F7FA), Color(hex: 0xB4B5C0), Color(hex: 0xE9E9F0), Color(hex: 0x8A8B98), Color(hex: 0xC9CAD4)],
                           startPoint: .leading, endPoint: .trailing)

/// Shine shared by every object: a soft white sweep from the top-left.
struct Sheen: View {
    var body: some View {
        LinearGradient(colors: [.white.opacity(0.32), .clear], startPoint: .topLeading, endPoint: .center)
    }
}

/// Lit edge: bright where light hits the top-left rim, dark on the bottom-right.
struct Bevel<S: InsettableShape>: View {
    let shape: S
    var width: CGFloat = 1.2
    var body: some View {
        shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.7), .white.opacity(0.1), .black.opacity(0.35)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: width)
    }
}

// MARK: Notes — a spiral notepad with the latest note typed on it, and a pencil

struct Notepad: View {
    let title: String
    let text: String
    let date: Date?
    let w: CGFloat
    let h: CGFloat

    var body: some View {
        let f = w * 0.058, step = f * 1.8
        let page = RoundedRectangle(cornerRadius: w * 0.03, style: .continuous)
        ZStack(alignment: .top) {
            // cardboard back with visible thickness, then the stack of pages
            page.fill(Color(hex: 0xB4561C)).offset(x: w * 0.03, y: w * 0.05)
            page.fill(LinearGradient(colors: [Color(hex: 0xFFB547), Color(hex: 0xE8692A)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Bevel(shape: page, width: 1))
                .offset(x: w * 0.03, y: w * 0.035)
            ForEach(0..<3, id: \.self) { i in
                page.fill(Color(hex: [0xE9DFC9, 0xEFE6D3, 0xF5EEDE][i]))
                    .overlay(page.strokeBorder(.black.opacity(0.08), lineWidth: 0.6))
                    .offset(x: w * 0.024 - CGFloat(i) * w * 0.008, y: w * 0.027 - CGFloat(i) * w * 0.009)
            }
            // top page: warm paper, ruled lines, margin, typed text
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Color(hex: 0xFFFDF8), Color(hex: 0xF8F1E2)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [.clear, Color(hex: 0xC9B48A).opacity(0.18)], center: .center, startRadius: w * 0.3, endRadius: w * 0.9)
                Canvas { ctx, size in
                    var y = w * 0.34
                    while y < size.height {
                        ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.8)), with: .color(Color(hex: 0x9EC3E6).opacity(0.7)))
                        y += step
                    }
                    ctx.fill(Path(CGRect(x: w * 0.14, y: w * 0.14, width: 1.1, height: size.height)), with: .color(Color(hex: 0xE0605A).opacity(0.55)))
                }
                // shade under the coils
                LinearGradient(colors: [.black.opacity(0.13), .clear], startPoint: .top, endPoint: .bottom).frame(height: w * 0.1)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(title).font(TypeFace.semibold(f * 1.3)).lineLimit(1)
                        Spacer(minLength: 4)
                        if let date { DateStamp(date: date, size: f * 0.62) }
                    }
                    .frame(height: w * 0.34 - step * 0.1, alignment: .bottom)
                    Text(text).font(TypeFace.body(f)).lineSpacing(step - f * 1.17).lineLimit(9)
                        .padding(.top, step * 0.32)
                }
                .foregroundStyle(Color(hex: 0x24232B).opacity(0.92))
                .padding(.leading, w * 0.19).padding(.trailing, w * 0.08)
            }
            .clipShape(page)
            .overlay(page.strokeBorder(.black.opacity(0.06), lineWidth: 0.6))
            // spiral binding: a punched hole under each wire loop
            HStack(spacing: 0) {
                ForEach(0..<10, id: \.self) { _ in
                    ZStack(alignment: .top) {
                        Ellipse().fill(Color(hex: 0x2E2A35).opacity(0.8)).frame(width: w * 0.035, height: w * 0.03).offset(y: w * 0.05)
                        Capsule().stroke(Color(hex: 0x5D5E6A), lineWidth: w * 0.014).frame(width: w * 0.028, height: w * 0.1).offset(x: w * 0.003, y: -w * 0.035)
                        Capsule().stroke(metal, lineWidth: w * 0.012).frame(width: w * 0.028, height: w * 0.1).offset(y: -w * 0.038)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, w * 0.05)
        }
        .frame(width: w, height: h)
        .shadow(color: .black.opacity(0.32), radius: w * 0.05, x: w * 0.01, y: w * 0.04)
    }
}

struct Pencil: View {
    let length: CGFloat
    var body: some View {
        let t = length * 0.075
        VStack(spacing: 0) {
            ZStack {
                UnevenRoundedRectangle(topLeadingRadius: t * 0.45, topTrailingRadius: t * 0.45)
                    .fill(LinearGradient(colors: [Color(hex: 0xFFB3C4), Color(hex: 0xF07894), Color(hex: 0xC9506E)], startPoint: .leading, endPoint: .trailing))
                LinearGradient(colors: [.white.opacity(0.35), .clear], startPoint: .top, endPoint: .center)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: t * 0.45, topTrailingRadius: t * 0.45))
            }
            .frame(width: t, height: length * 0.08)
            ZStack {
                Rectangle().fill(metal)
                VStack(spacing: length * 0.011) {
                    ForEach(0..<4, id: \.self) { _ in
                        VStack(spacing: 0) { Rectangle().fill(.black.opacity(0.22)).frame(height: 0.8); Rectangle().fill(.white.opacity(0.6)).frame(height: 0.6) }
                    }
                }
            }
            .frame(width: t * 1.04, height: length * 0.075)
            // hexagonal barrel: three lit facets, lettering on the middle one
            ZStack {
                HStack(spacing: 0) {
                    Rectangle().fill(LinearGradient(colors: [Color(hex: 0xFFE07A), Color(hex: 0xFFC83D)], startPoint: .leading, endPoint: .trailing))
                    Rectangle().fill(Color(hex: 0xFFB21F))
                    Rectangle().fill(LinearGradient(colors: [Color(hex: 0xE8961A), Color(hex: 0xC97710)], startPoint: .leading, endPoint: .trailing))
                }
                Text("TESSERA · HB").font(.system(size: t * 0.32, weight: .heavy)).tracking(1).foregroundStyle(Color(hex: 0x1E5B3A).opacity(0.85))
                    .fixedSize().rotationEffect(.degrees(90))
                    .offset(y: -length * 0.18)
            }
            .frame(width: t, height: length * 0.845)
            .clipped()
        }
        .frame(width: t, height: length, alignment: .top)
        .shadow(color: .black.opacity(0.35), radius: t * 0.4, x: t * 0.2, y: t * 0.25)
    }
}

// MARK: Keys — real keys: a rubber-capped head with the site's letter, a milled metal blade

struct KeyBlade: Shape {
    var cuts: [Int]
    func path(in r: CGRect) -> Path {
        var p = Path()
        let span = (r.height * 0.8) / CGFloat(cuts.count)
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        for (i, c) in cuts.enumerated() {
            let y = r.minY + r.height * 0.06 + CGFloat(i) * span
            let d = r.width * (0.18 + CGFloat(c) * 0.11)
            p.addLine(to: CGPoint(x: r.maxX, y: y))
            p.addLine(to: CGPoint(x: r.maxX - d, y: y + span * 0.35))
            p.addLine(to: CGPoint(x: r.maxX - d, y: y + span * 0.65))
            p.addLine(to: CGPoint(x: r.maxX, y: y + span))
        }
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - r.width * 0.5))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct KeyView: View {
    let letter: String
    let colors: [Color]
    let cuts: [Int]
    var warn = false
    let w: CGFloat
    let h: CGFloat

    var body: some View {
        let head = RoundedRectangle(cornerRadius: w * 0.3, style: .continuous)
        VStack(spacing: 0) {
            ZStack {
                // rubber cap over a metal bow
                head.fill(Color(hex: 0x9A9BA8)).offset(y: w * 0.025)
                head.fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                LinearGradient(colors: [.white.opacity(0.28), .clear, .black.opacity(0.15)], startPoint: .top, endPoint: .bottom).clipShape(head)
                Bevel(shape: head, width: 1.4)
                Circle().fill(Color.black.opacity(0.55)).frame(width: w * 0.17)
                    .overlay(Circle().strokeBorder(metal, lineWidth: w * 0.03))
                    .offset(y: -w * 0.29)
                Text(letter).font(.system(size: w * 0.36, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(0.95))
                    .shadow(color: .black.opacity(0.25), radius: 0.5, y: -0.5)
                    .offset(y: w * 0.08)
                if warn {
                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: w * 0.15))
                        .foregroundStyle(.white, .orange).offset(x: w * 0.28, y: -w * 0.27)
                }
            }
            .frame(width: w, height: w * 0.92)
            // shoulder
            Rectangle().fill(metal).frame(width: w * 0.5, height: w * 0.08)
                .overlay(Rectangle().fill(.black.opacity(0.25)).frame(height: 0.8), alignment: .bottom)
            Rectangle().fill(metal).frame(width: w * 0.38, height: w * 0.05)
            // blade with a milled groove and lit edge
            ZStack {
                KeyBlade(cuts: cuts).fill(metal)
                KeyBlade(cuts: cuts).stroke(.black.opacity(0.25), lineWidth: 0.6)
                HStack(spacing: 1) {
                    Rectangle().fill(.black.opacity(0.22)).frame(width: 1.4)
                    Rectangle().fill(.white.opacity(0.55)).frame(width: 1)
                }
                .padding(.vertical, w * 0.06).offset(x: -w * 0.05)
                Rectangle().fill(.white.opacity(0.6)).frame(width: 1).frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: w * 0.34)
            .offset(x: -w * 0.04)
        }
        .frame(width: w, height: h, alignment: .top)
        .shadow(color: .black.opacity(0.35), radius: w * 0.07, x: w * 0.02, y: w * 0.05)
    }

    /// Cut depths from a SHA-256 of the password: every key differs, nothing is revealed.
    static func cuts(for password: String) -> [Int] {
        Array(SHA256.hash(data: Data(password.utf8))).prefix(5).map { Int($0) % 4 }
    }
}

// MARK: Codes — a hardware 2FA token: glossy fob with depth, segment LCD showing the live code

struct TokenFob: View {
    let issuer: String
    let code: String?
    let left: Int
    let period: Int
    let colors: [Color]
    let w: CGFloat
    let h: CGFloat

    var body: some View {
        let shell = RoundedRectangle(cornerRadius: w * 0.24, style: .continuous)
        let lcd = RoundedRectangle(cornerRadius: w * 0.05, style: .continuous)
        let bars = Int((Double(left) / Double(period) * 6).rounded(.up))
        let shown = code.map(spaced) ?? "––– –––"
        ZStack(alignment: .top) {
            // side wall, giving the plastic shell its thickness
            shell.fill(colors[1].mix(with: .black, by: 0.45)).offset(x: w * 0.025, y: w * 0.04)
            shell.fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            LinearGradient(colors: [.white.opacity(0.25), .clear, .black.opacity(0.18)], startPoint: .top, endPoint: .bottom).clipShape(shell)
            // glossy specular streak
            Capsule().fill(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0)], startPoint: .top, endPoint: .bottom))
                .frame(width: w * 0.12, height: h * 0.55).rotationEffect(.degrees(8))
                .offset(x: -w * 0.33, y: h * 0.06).blur(radius: w * 0.02)
                .clipShape(shell)
            Bevel(shape: shell, width: 1.5)
            VStack(spacing: w * 0.06) {
                // lanyard loop with a metal ring through it
                ZStack {
                    Capsule().fill(.black.opacity(0.45)).frame(width: w * 0.2, height: w * 0.08)
                        .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                    Circle().stroke(metal, lineWidth: w * 0.03).frame(width: w * 0.2).offset(y: -w * 0.12)
                }
                .frame(height: w * 0.08)
                Text(issuer.uppercased()).font(.system(size: w * 0.062, weight: .heavy)).tracking(1.6)
                    .foregroundStyle(.white.opacity(0.9)).lineLimit(1).padding(.horizontal, w * 0.12)
                    .shadow(color: .black.opacity(0.25), radius: 0.5, y: 0.5)
                // LCD in a dark bezel, with unlit segments ghosting behind the digits
                VStack(spacing: w * 0.04) {
                    ZStack {
                        Text("888 888").opacity(0.07)
                        Text(shown).contentTransition(.numericText())
                    }
                    .font(.system(size: w * 0.15, weight: .bold, design: .monospaced)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.5)
                    HStack(spacing: w * 0.025) {
                        ForEach(0..<6, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 1).fill(Color(hex: 0x1F2A1C).opacity(i < bars ? 0.85 : 0.1))
                                .frame(height: w * 0.032)
                        }
                    }
                }
                .foregroundStyle(Color(hex: 0x1C2619))
                .padding(.horizontal, w * 0.06).padding(.vertical, w * 0.06)
                .background {
                    ZStack {
                        lcd.fill(LinearGradient(colors: [Color(hex: 0xC7DDB5), Color(hex: 0xA6C391)], startPoint: .top, endPoint: .bottom))
                        LinearGradient(colors: [.black.opacity(0.22), .clear], startPoint: .top, endPoint: .center).clipShape(lcd)
                        LinearGradient(colors: [.white.opacity(0.25), .clear], startPoint: .topTrailing, endPoint: .center).clipShape(lcd)
                    }
                }
                .padding(w * 0.03)
                .background(RoundedRectangle(cornerRadius: w * 0.07, style: .continuous).fill(Color(hex: 0x15151C)))
                .overlay(Bevel(shape: RoundedRectangle(cornerRadius: w * 0.07, style: .continuous), width: 1))
                .padding(.horizontal, w * 0.09)
                // the press button, domed
                ZStack {
                    Circle().fill(colors[1].mix(with: .black, by: 0.35))
                    Circle().fill(LinearGradient(colors: [colors[0].mix(with: .white, by: 0.3), colors[1]], startPoint: .top, endPoint: .bottom)).padding(w * 0.015)
                    Circle().trim(from: 0.6, to: 0.9).stroke(.white.opacity(0.6), lineWidth: 1).padding(w * 0.03)
                }
                .frame(width: w * 0.2, height: w * 0.2)
                .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
            }
            .padding(.top, w * 0.09)
        }
        .frame(width: w, height: h)
        .shadow(color: .black.opacity(0.35), radius: w * 0.07, x: w * 0.02, y: w * 0.05)
    }
}

let keyPalettes: [[Color]] = [[Color(hex: 0x34C3D6), Color(hex: 0x2F6BFF)], [Color(hex: 0x5BE08C), Color(hex: 0x16A37A)], [Color(hex: 0xFFB347), Color(hex: 0xFF5F6D)]]
let codePalettes: [[Color]] = [[Color(hex: 0xA78BFF), Color(hex: 0x5B5BFF)], [Color(hex: 0x45B8FF), Color(hex: 0x6A5BFF)]]

// MARK: - Wallet: cards fanned in a hand, half inside the sleeve

struct WalletObject: View {
    let w: CGFloat
    let h: CGFloat
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        let real = Array(store.vault.cards.prefix(3))
        let cards = real.isEmpty ? (0..<3).map { Card(nickname: " ", number: "0000", style: $0 + 1) } : real
        let cw = w * 0.8
        let mid = Double(cards.count - 1) / 2
        Sleeve(w: w, h: h, label: "WALLET") {
            ForEach(Array(cards.enumerated()), id: \.element.id) { i, c in
                CardFace(card: c, scale: cw / 360)
                    .frame(width: cw)
                    .opacity(real.isEmpty ? 0.4 : 1)
                    .rotationEffect(.degrees((Double(i) - mid) * 10), anchor: .bottom)
                    .offset(x: CGFloat(Double(i) - mid) * w * 0.07, y: -h * 0.2)
            }
        } info: {
            if let c = real.first {
                Text("\(c.nickname.isEmpty ? c.brand : c.nickname) ·· \(c.last4)")
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
            } else {
                Button("Add a card") { ui.sheet = .card(Card()) }.buttonStyle(.glass)
            }
        }
    }
}

// MARK: - Codes: a vivid countdown disc rising like a sun; the live code sits in the sleeve

struct CodesObject: View {
    let w: CGFloat
    let h: CGFloat
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let real = Array(store.vault.otps.prefix(2).reversed())
            let accs = real.isEmpty ? [OTPAccount(issuer: "Google"), OTPAccount(issuer: "GitHub")] : real
            let left = 30 - Int(ctx.date.timeIntervalSince1970) % 30
            Sleeve(w: w, h: h, label: "CODES") {
                ForEach(Array(accs.enumerated()), id: \.element.id) { i, a in
                    let front = i == accs.count - 1
                    TokenFob(issuer: a.issuer.isEmpty ? "Account" : a.issuer,
                             code: TOTP.code(secret: a.secret, date: ctx.date, digits: a.digits, period: a.period),
                             left: a.period - Int(ctx.date.timeIntervalSince1970) % a.period, period: a.period,
                             colors: codePalettes[(accs.count - 1 - i) % codePalettes.count], w: w * 0.34, h: h * 0.84)
                        .opacity(real.isEmpty ? 0.45 : 1)
                        .rotationEffect(.degrees(front ? -5 : 12), anchor: .bottom)
                        .offset(x: accs.count == 1 ? 0 : (front ? -w * 0.06 : w * 0.16), y: -h * (front ? 0.1 : 0.12))
                }
            } info: {
                if real.isEmpty {
                    Button("Add a code") { ui.sheet = .code }.buttonStyle(.glass)
                } else {
                    Text("New codes in \(left)s")
                        .font(.system(size: 15, weight: .semibold, design: .monospaced)).monospacedDigit()
                        .foregroundStyle(left <= 5 ? .red : .primary)
                        .contentTransition(.numericText(countsDown: true))
                }
            }
        }
    }
}

/// Glass dial: 30 ticks drain with the TOTP countdown; tap copies and flashes "Copied".
struct CodeDial: View {
    let account: OTPAccount?
    let date: Date
    let d: CGFloat
    var showIssuer = true
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState
    @State private var copied = false

    var body: some View {
        let period = account?.period ?? 30
        let left = period - Int(date.timeIntervalSince1970) % period
        let code = account.flatMap { TOTP.code(secret: $0.secret, date: date, digits: $0.digits, period: $0.period) }
        let lit = Int((Double(left) / Double(period) * 30).rounded(.up))
        let urgent = account != nil && left <= 5
        let tint: Color = urgent ? .red : Route.codes.tint
        ZStack {
            ForEach(0..<30, id: \.self) { i in
                Capsule()
                    .fill(account != nil && i < lit ? tint : Color.primary.opacity(0.13))
                    .frame(width: 3, height: i % 5 == 0 ? d * 0.07 : d * 0.04)
                    .offset(y: -d * 0.5 + d * 0.08)
                    .rotationEffect(.degrees(Double(i) * 12))
                    .animation(.easeOut(duration: 0.4), value: lit)
            }
            VStack(spacing: 4) {
                if showIssuer {
                    Text(account.map { $0.issuer.isEmpty ? "Account" : $0.issuer } ?? "Codes")
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                }
                if copied {
                    Label("Copied", systemImage: "checkmark.circle.fill")
                        .font(.system(size: d * 0.085, weight: .semibold)).foregroundStyle(.green)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                } else {
                    Text(code.map(spaced) ?? "––– –––")
                        .font(.system(size: d * 0.145, weight: .semibold, design: .rounded)).monospacedDigit()
                        .foregroundStyle(urgent ? .red : .primary)
                        .contentTransition(.numericText())
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
                Text(account == nil ? "Add a code" : "\(left)s · tap to copy")
                    .font(.system(size: 11)).foregroundStyle(.tertiary).monospacedDigit()
            }
        }
        .frame(width: d, height: d)
        .glassEffect(.regular.interactive(), in: .circle)
        .contentShape(.circle)
        .onTapGesture {
            guard let account, let code else { ui.sheet = .code; return }
            store.copy(code, label: "\(account.issuer) code")
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { copied = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                withAnimation(.spring(response: 0.35)) { copied = false }
            }
        }
    }
}


struct TagShape: Shape {
    func path(in r: CGRect) -> Path {
        let c = r.width * 0.24, rad: CGFloat = 9
        let pts = [CGPoint(x: r.minX + c, y: r.minY), CGPoint(x: r.maxX - c, y: r.minY), CGPoint(x: r.maxX, y: r.minY + c),
                   CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX, y: r.minY + c)]
        var p = Path()
        p.move(to: CGPoint(x: (pts[0].x + pts[1].x) / 2, y: r.minY))
        for i in 1...pts.count {
            p.addArc(tangent1End: pts[i % pts.count], tangent2End: pts[(i + 1) % pts.count], radius: rad)
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - Keys: real keys standing in the holder

struct KeyringObject: View {
    let w: CGFloat
    let h: CGFloat
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        let reused = store.vault.reusedIDs
        let real = Array(store.vault.logins.sorted { $0.updated > $1.updated }.prefix(3))
        let logins = real.isEmpty ? ["", "", ""].enumerated().map { Login(site: " ", password: "\($0.offset)") } : real
        let issues = store.vault.logins.filter { Strength.isWeak($0.password) || reused.contains($0.id) }.count
        let mid = Double(logins.count - 1) / 2
        Sleeve(w: w, h: h, label: "KEYS") {
            ForEach(Array(logins.enumerated()), id: \.element.id) { i, l in
                KeyView(letter: l.site.first.map { String($0).uppercased() } ?? " ",
                        colors: keyPalettes[i % keyPalettes.count],
                        cuts: KeyView.cuts(for: l.password),
                        warn: !real.isEmpty && (Strength.isWeak(l.password) || reused.contains(l.id)),
                        w: w * 0.21, h: h * 0.86)
                    .opacity(real.isEmpty ? 0.45 : 1)
                    .rotationEffect(.degrees((Double(i) - mid) * 12), anchor: .bottom)
                    .offset(x: CGFloat(Double(i) - mid) * w * 0.17, y: -h * 0.14)
            }
        } info: {
            if real.isEmpty {
                Button("Add a password") { ui.sheet = .login(Login()) }.buttonStyle(.glass)
            } else {
                Label(issues == 0 ? "All healthy" : "\(issues) need attention",
                      systemImage: issues == 0 ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(issues == 0 ? Color.green : Color.orange)
            }
        }
    }
}

// MARK: - Notes: a spiral notepad with the latest note typed on it, a pencil beside it

struct PaperObject: View {
    let w: CGFloat
    let h: CGFloat
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState
    @State private var caret = true

    var body: some View {
        let top = store.vault.notes.max { $0.updated < $1.updated }
        Sleeve(w: w, h: h, label: "NOTES") {
            Pencil(length: h * 0.92).rotationEffect(.degrees(16), anchor: .bottom).offset(x: w * 0.33, y: -h * 0.04)
            Notepad(title: top.map { $0.title.isEmpty ? "Untitled" : $0.title } ?? "A fresh sheet",
                    text: top.map { $0.body } ?? "Everything you type stays encrypted on this Mac.",
                    date: top?.updated, w: w * 0.5, h: h * 0.84)
                .rotationEffect(.degrees(-4), anchor: .bottom)
                .offset(x: -w * 0.04, y: -h * 0.1)
                .opacity(top == nil ? 0.75 : 1)
        } info: {
            if let top {
                HStack(spacing: 2) {
                    Text(top.title.isEmpty ? "Untitled" : top.title).lineLimit(1)
                    Rectangle().fill(Route.notes.tint).frame(width: 2, height: 17).opacity(caret ? 1 : 0)
                }
                .font(TypeFace.semibold(16))
                .padding(.horizontal, 24)
                .onAppear { withAnimation(.easeInOut(duration: 0.55).repeatForever()) { caret = false } }
            } else {
                Button("Start typing") { store.newNote(ui) }.buttonStyle(.glass)
            }
        }
    }
}

// MARK: - Search across everything

struct SearchResults: View {
    let query: String
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var ui: UIState

    var body: some View {
        let v = store.vault
        let notes = v.notes.filter { "\($0.title) \($0.body)".localizedCaseInsensitiveContains(query) }
        let cards = v.cards.filter { "\($0.nickname) \($0.holder) \($0.brand)".localizedCaseInsensitiveContains(query) }
        let logins = v.logins.filter { "\($0.site) \($0.username)".localizedCaseInsensitiveContains(query) }
        let codes = v.otps.filter { "\($0.issuer) \($0.account)".localizedCaseInsensitiveContains(query) }
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                if notes.isEmpty && cards.isEmpty && logins.isEmpty && codes.isEmpty {
                    EmptyHint(symbol: "magnifyingglass", title: "No results for “\(query)”").frame(height: 180)
                }
                group(.notes, notes.map { ($0.id, $0.title.isEmpty ? "Untitled" : $0.title, relativeDay($0.updated)) }) { ui.note = $0 }
                group(.cards, cards.map { ($0.id, $0.nickname.isEmpty ? $0.brand : $0.nickname, "•••• \($0.last4)") }) { ui.card = $0 }
                group(.passwords, logins.map { ($0.id, $0.site, $0.username) }) { ui.login = $0 }
                group(.codes, codes.map { ($0.id, $0.issuer, $0.account) }) { _ in }
            }
            .padding(16)
        }
        .frame(maxHeight: 420)
        .fixedSize(horizontal: false, vertical: true)
        .glassPanel(28)
    }

    @ViewBuilder
    private func group(_ r: Route, _ rows: [(UUID, String, String)], select: @escaping (UUID) -> Void) -> some View {
        if !rows.isEmpty {
            Text(r.title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).padding(.top, 10).padding(.leading, 8)
            ForEach(rows, id: \.0) { id, title, sub in
                Button { select(id); ui.go(r) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: r.symbol).foregroundStyle(r.tint).frame(width: 22)
                        Text(title).font(.system(size: 14, weight: .medium))
                        Text(sub).font(.system(size: 13)).foregroundStyle(.secondary)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 9)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
