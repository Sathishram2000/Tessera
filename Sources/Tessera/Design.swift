import SwiftUI
import AppKit

// MARK: - Tokens

/// Bill Lense's look: white or black screens, blue and lime accents, circles, capsules and one ease-out curve.
enum DS {
    static let blue = Color(hex: "#1F5CFF")!
    static let lime = Color(hex: "#D4F33C")!
    static let ink = Color(hex: "#121212")!
    /// Controls and rows on the always-black screens.
    static let control = Color(hex: "#3A3A3A")!
    static let line = Color(hex: "#2A2A2A")!
    static let amber = Color(hex: "#FFB86B")!
    static let pink = Color(hex: "#D6336C")!
    static let danger = Color(hex: "#E03131")!

    static let background = pick("#FFFFFF", "#121212")
    static let surface = pick("#F0F1F3", "#2A2A2A")
    static let row = pick("#F6F7F9", "#212121")
    static let sheet = pick("#F2F3F5", "#1C1C1C")
    /// Fields and controls sitting on a sheet or panel.
    static let raised = pick("#FFFFFF", "#3A3A3A")
    static let text = pick("#121212", "#FFFFFF")
    static let muted = pick("#6B6F78", "#A5A8AE")
    /// Black cards: lifted a little in dark mode so they stay visible on the black window.
    static let card = pick("#121212", "#2A2A2A")
    static let silk = pick("#0D0D0D", "#262626")

    static let spring = Animation.interpolatingSpring(stiffness: 380, damping: 28)

    private static func pick(_ light: String, _ dark: String) -> Color {
        let l = NSColor(Color(hex: light)!), d = NSColor(Color(hex: dark)!)
        return Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? d : l })
    }
}

/// A fill together with the text colour that reads on it.
enum Tone {
    case plain, raised, raisedDark, dark, blue, lime, white, danger

    var fill: Color {
        switch self {
        case .plain: DS.surface
        case .raised: DS.raised
        case .raisedDark: DS.control
        case .dark: DS.ink
        case .blue: DS.blue
        case .lime: DS.lime
        case .white: .white
        case .danger: DS.danger
        }
    }
    var text: Color {
        switch self {
        case .plain, .raised: DS.text
        case .raisedDark, .dark, .blue, .danger: .white
        case .lime, .white: DS.ink
        }
    }
}

extension Font {
    /// Bill Lense's typeface, Urbanist, shipped inside the app; the system font stands in if it can't be loaded.
    static func ds(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        guard hasUrbanist else { return .system(size: size, weight: weight) }
        let cut = switch weight { case .regular: "Regular"; case .medium: "Medium"; case .semibold: "SemiBold"; case .heavy: "ExtraBold"; default: "Bold" }
        return .custom("Urbanist-\(cut)", fixedSize: size)
    }

    private static let hasUrbanist: Bool = {
        // the app's own copy; a bare `swift build` binary run from the repository uses the repository's
        let folders = [Bundle.main.resourceURL?.appendingPathComponent("Fonts"), URL(fileURLWithPath: "Resources/Fonts")]
        let files = folders.compactMap { $0 }.lazy
            .map { (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil))?.filter { $0.pathExtension == "ttf" } ?? [] }
            .first { !$0.isEmpty } ?? []
        files.forEach { CTFontManagerRegisterFontsForURL($0 as CFURL, .process, nil) }
        return NSFont(name: "Urbanist-Medium", size: 12) != nil
    }()
}

// MARK: - Sections

enum Route: String, CaseIterable, Identifiable, Hashable {
    case home, notes, cards, passwords, codes, clips
    var id: Self { self }
    var order: Int { Self.allCases.firstIndex(of: self)! }

    /// "3 keys"
    func counted(_ n: Int) -> String {
        let one = switch self { case .home: "item"; case .notes: "note"; case .cards: "card"; case .passwords: "key"; case .codes: "code"; case .clips: "clip" }
        return "\(n) \(one)\(n == 1 ? "" : "s")"
    }

    var title: String {
        switch self {
        case .home: "Home"
        case .notes: "Notes"
        case .cards: "Wallet"
        case .passwords: "Keys"
        case .codes: "Codes"
        case .clips: "Clipboard"
        }
    }

    var symbol: String {
        switch self {
        case .home: "circle.grid.cross.fill"
        case .notes: "note.text"
        case .cards: "creditcard"
        case .passwords: "key"
        case .codes: "lock.rotation"
        case .clips: "doc.on.clipboard"
        }
    }
}

// MARK: - Motion

/// Springs down while pressed, lifts slightly on hover.
struct PressStyle: ButtonStyle {
    var lift: CGFloat = 1.02
    var down: CGFloat = 0.97
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle()).modifier(Springy(pressed: configuration.isPressed, lift: lift, down: down))
    }
}

private struct Springy: ViewModifier {
    let pressed: Bool
    var lift: CGFloat = 1.02
    var down: CGFloat = 0.95
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled

    func body(content: Content) -> some View {
        content
            .opacity(enabled ? 1 : 0.4)
            .scaleEffect(pressed ? down : hovering && enabled ? lift : 1)
            .animation(DS.spring, value: pressed)
            .animation(DS.spring, value: hovering)
            .onHover { hovering = $0 }
    }
}

private struct RespectReduceMotion: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content.transaction { if reduceMotion { $0.animation = nil } }
    }
}

extension View {
    func respectReduceMotion() -> some View { modifier(RespectReduceMotion()) }

    /// Body of the borderless pop-up windows.
    func floatingWindow(_ fill: Color = DS.background) -> some View {
        foregroundStyle(DS.text)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .respectReduceMotion()
    }
}

// MARK: - Buttons

struct CircleIcon: View {
    let symbol: String
    var tone: Tone = .plain
    var size: CGFloat = 46

    var body: some View {
        Circle().fill(tone.fill).frame(width: size, height: size)
            .overlay {
                Glyph(symbol, size: (size * 0.46).rounded()).foregroundStyle(tone.text)
            }
    }
}

struct CircleButton: View {
    let symbol: String
    let label: String
    var tone: Tone = .plain
    var size: CGFloat = 46
    let action: () -> Void

    var body: some View {
        Button(action: action) { CircleIcon(symbol: symbol, tone: tone, size: size) }
            .buttonStyle(PressStyle(lift: 1.05, down: 0.9))
            .help(label)
            .accessibilityLabel(label)
    }
}

/// Thin-ringed circle used on dark screens.
struct RingButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 46
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Glyph(symbol, size: (size * 0.46).rounded()).foregroundStyle(.white)
                .frame(width: size, height: size)
                .overlay { Circle().strokeBorder(Color(white: 0.74), lineWidth: 1.5) }
        }
        .buttonStyle(PressStyle(lift: 1.05, down: 0.9))
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Plain capsule button.
struct PillStyle: ButtonStyle {
    let tone: Tone
    let height: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ds(height > 36 ? 15 : 13, .bold)).lineLimit(1).fixedSize()
            .foregroundStyle(tone.text)
            .padding(.horizontal, height * 0.45)
            .frame(minHeight: height)
            .background(tone.fill, in: Capsule(style: .circular))
            .contentShape(Capsule(style: .circular))
            .modifier(Springy(pressed: configuration.isPressed))
    }
}

extension ButtonStyle where Self == PillStyle {
    static func pill(_ tone: Tone = .plain, height: CGFloat = 40) -> PillStyle { PillStyle(tone: tone, height: height) }
}

/// The bar at the bottom of every dark screen: an outlined circle, a label, and the pulsing lime action.
struct ActionBar: View {
    let title: String
    var symbol = "chevron.right"
    let leadingSymbol: String
    let leadingLabel: String
    let leadingAction: () -> Void
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.ds(16, .semibold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 74)
                .overlay(alignment: .trailing) {
                    NudgeGlyph(name: symbol, size: 24)
                        .frame(width: 62, height: 62).background(DS.lime, in: Circle())
                        .pulse(DS.lime.opacity(enabled ? 1 : 0))
                        .padding(.trailing, 6)
                }
                .background(DS.control, in: Capsule(style: .circular))
                .clipShape(Capsule(style: .circular))
        }
        .buttonStyle(PressStyle(lift: 1))
        .overlay(alignment: .leading) {
            RingButton(symbol: leadingSymbol, label: leadingLabel, size: 62, action: leadingAction).padding(.leading, 6)
        }
    }
}

// MARK: - Cards

struct SectionTitle: View {
    let title: String
    var detail: String?
    init(_ title: String, detail: String? = nil) { self.title = title; self.detail = detail }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.ds(20, .semibold)).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            if let detail {
                Text(detail).font(.ds(13, .semibold)).monospacedDigit().foregroundStyle(DS.muted).contentTransition(.numericText())
            }
        }
        .lineLimit(1)
    }
}

/// Rounded card with an optional title.
struct Panel<Content: View>: View {
    var title: String? = nil
    var detail: String? = nil
    var tone: Tone = .plain
    var pad: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title { SectionTitle(title, detail: detail) }
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .foregroundStyle(tone.text)
        .padding(pad)
        .background(tone.fill, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

/// Black card whose blue button sits in a notch cut from the corner.
struct HeroCard<Content: View>: View {
    let caption: String
    var symbol = "arrow.up.right"
    let label: String
    let action: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        ZStack(alignment: .leading) {
            Silk()
            VStack(alignment: .leading, spacing: 6) {
                Text(caption).font(.ds(16)).foregroundStyle(Color(white: 0.79))
                content
            }
            .foregroundStyle(.white)
            .padding(.leading, 24)
            .padding(.trailing, 76)
        }
        .clipShape(Notched())
        .overlay(alignment: .topTrailing) { CircleButton(symbol: symbol, label: label, tone: .blue, size: 56, action: action).shadow(color: DS.blue.opacity(0.35), radius: 10, y: 6) }
    }

    private struct Notched: Shape {
        func path(in r: CGRect) -> Path {
            let notch = 66.0, corner = 26.0
            let w = r.maxX, h = r.maxY
            return Path { p in
                p.move(to: CGPoint(x: corner, y: 0))
                p.addArc(tangent1End: CGPoint(x: w - notch, y: 0), tangent2End: CGPoint(x: w - notch, y: notch), radius: 12)
                p.addArc(tangent1End: CGPoint(x: w - notch, y: notch), tangent2End: CGPoint(x: w, y: notch), radius: 26)
                p.addArc(tangent1End: CGPoint(x: w, y: notch), tangent2End: CGPoint(x: w, y: h), radius: 12)
                p.addArc(tangent1End: CGPoint(x: w, y: h), tangent2End: CGPoint(x: 0, y: h), radius: corner)
                p.addArc(tangent1End: CGPoint(x: 0, y: h), tangent2End: .zero, radius: corner)
                p.addArc(tangent1End: .zero, tangent2End: CGPoint(x: w, y: 0), radius: corner)
                p.closeSubpath()
            }
        }
    }
}

/// Blue or grey card: caption, text, a corner button and a full-width pill.
struct FeatureCard: View {
    let caption: String
    let text: String
    let button: String
    let corner: String
    let cornerLabel: String
    var featured = true
    let action: () -> Void
    let cornerAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(caption).font(.ds(14)).opacity(0.85).lineLimit(1).padding(.trailing, 44)
            Text(text).font(.ds(18, .semibold)).lineLimit(3).minimumScaleFactor(0.8).padding(.trailing, 30)
            Spacer(minLength: 6)
            Button(action: action) { WidePill(title: button, tone: featured ? .lime : .dark) }.buttonStyle(PressStyle())
        }
        .foregroundStyle(featured ? .white : DS.text)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(featured ? DS.blue : DS.surface, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(alignment: .topTrailing) {
            CircleButton(symbol: corner, label: cornerLabel, tone: .white, size: 38, action: cornerAction).padding(10)
        }
    }
}

/// Full-width capsule label.
struct WidePill: View {
    let title: String
    var tone: Tone = .lime
    var body: some View {
        Text(title).font(.ds(16, .semibold)).lineLimit(1).foregroundStyle(tone.text)
            .frame(maxWidth: .infinity).frame(height: 44)
            .background(tone.fill, in: Capsule(style: .circular))
    }
}

// MARK: - Small pieces

/// Small capsule label: "SAFE", "⌘1".
struct Chip: View {
    let text: String
    var tone: Tone = .lime
    var body: some View {
        Text(text).font(.ds(13, .bold)).monospacedDigit().lineLimit(1).fixedSize()
            .foregroundStyle(tone.text)
            .padding(.horizontal, 10).frame(height: 26)
            .background(tone.fill, in: Capsule(style: .circular))
    }
}

/// White circle holding the first letter of a site or account.
struct LetterBadge: View {
    let text: String
    var tone: Tone = .white
    var body: some View {
        Circle().fill(tone.fill)
            .overlay { Text(text.first.map { String($0).uppercased() } ?? "?").font(.ds(22, .bold)).foregroundStyle(tone.text) }
    }
}

/// Barcode-like ticks, lit up to `fraction`.
struct TickBar: View {
    let fraction: Double
    var lit: Color = DS.lime
    var off: Color = .white.opacity(0.3)
    private static let heights = [22, 40, 30, 58, 34, 66, 44, 54, 28, 48, 24]

    var body: some View {
        Canvas { ctx, size in
            let step = 7.0, n = max(1, Int(size.width / step))
            for i in 0..<n {
                let h = size.height * Double(Self.heights[i % Self.heights.count]) / 66
                let r = CGRect(x: Double(i) * step, y: size.height - h, width: 3, height: h)
                ctx.fill(Path(roundedRect: r, cornerRadius: 1.5), with: .color(Double(i) < fraction * Double(n) ? lit : off))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Tall capsule with a white fill hanging from the top: the sliders in Settings.
struct ColumnTrack: View {
    let symbol: String
    let value: String
    let fraction: Double
    var circle: CGFloat = 74
    var height: CGFloat = 262
    var grabbed = false
    var focused = false
    var track: Color = DS.surface

    static func shortest(circle: CGFloat) -> CGFloat { circle * 1.5 }
    static func longest(height: CGFloat) -> CGFloat { height - 50 }

    var body: some View {
        let low = Self.shortest(circle: circle), high = Self.longest(height: height)
        let fill = low + (high - low) * min(max(fraction, 0), 1)
        ZStack(alignment: .top) {
            Capsule(style: .circular).fill(track).overlay { if focused { Capsule(style: .circular).strokeBorder(DS.lime, lineWidth: 2) } }
            Capsule(style: .circular).fill(.white)
                .overlay(alignment: .bottom) {
                    TickBar(fraction: 0, off: Color(white: 0.75)).frame(height: circle * 0.9).padding(.horizontal, 6)
                }
                .overlay(alignment: .top) {
                    CircleIcon(symbol: symbol, tone: .blue, size: circle)
                        .overlay { Circle().strokeBorder(DS.ink, lineWidth: 1.5) }
                        .padding(.top, 4)
                }
                .clipShape(Capsule(style: .circular))
                .frame(height: fill)
                .padding(4)
            CircleIcon(symbol: "chevron.up.chevron.down", tone: .lime, size: 28)
                .scaleEffect(grabbed ? 1.25 : 1)
                .offset(y: fill - 12)
            Text(value).font(.ds(15)).monospacedDigit().lineLimit(1).fixedSize()
                .foregroundStyle(.white)
                .contentTransition(.numericText())
                .offset(y: fill + 22)
        }
        .frame(height: height)
    }
}

struct SearchField: View {
    let prompt: String
    @Binding var text: String
    var height: CGFloat = 46

    var body: some View {
        HStack(spacing: 10) {
            Glyph("magnifyingglass", size: 19).foregroundStyle(DS.muted)
            TextField("", text: $text, prompt: Text(prompt)).textFieldStyle(.plain).font(.ds(15)).accessibilityLabel(prompt)
            if !text.isEmpty {
                Button { text = "" } label: { Glyph("xmark", size: 15).foregroundStyle(DS.muted) }
                    .buttonStyle(.plain).accessibilityLabel("Clear search").transition(.scale.combined(with: .opacity))
            }
        }
        .foregroundStyle(DS.text)
        .padding(.horizontal, 16)
        .frame(height: height)
        .background(DS.surface, in: Capsule(style: .circular))
        .animation(DS.spring, value: text.isEmpty)
    }
}

/// Labelled capsule field; focus draws a blue ring.
struct Field<Accessory: View>: View {
    let label: String
    @Binding var text: String
    var prompt = ""
    var mono = false
    var secure = false
    var autofocus = false
    @ViewBuilder var accessory: Accessory
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.ds(13, .semibold)).foregroundStyle(DS.muted).padding(.leading, 18)
            HStack(spacing: 8) {
                Group {
                    if secure { SecureField("", text: $text, prompt: Text(prompt)) }
                    else { TextField("", text: $text, prompt: Text(prompt)) }
                }
                .textFieldStyle(.plain)
                .font(mono ? .system(size: 14, weight: .medium, design: .monospaced) : .ds(16, .semibold))
                .foregroundStyle(DS.text)
                .focused($focused)
                .accessibilityLabel(label)
                accessory
            }
            .padding(.leading, 18).padding(.trailing, 12).frame(height: 50)
            .background(DS.raised, in: Capsule(style: .circular))
            .overlay { Capsule(style: .circular).strokeBorder(DS.blue, lineWidth: 2).opacity(focused ? 1 : 0) }
            .animation(.ease(0.25), value: focused)
        }
        .onAppear { if autofocus { DispatchQueue.main.async { focused = true } } }
    }
}

extension Field where Accessory == EmptyView {
    init(label: String, text: Binding<String>, prompt: String = "", mono: Bool = false, secure: Bool = false, autofocus: Bool = false) {
        self.init(label: label, text: text, prompt: prompt, mono: mono, secure: secure, autofocus: autofocus) { EmptyView() }
    }
}

/// Two or more choices in a capsule; the blue fill slides to the picked one.
struct Tabs<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var pick: Value
    @Namespace private var space

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { value, title in
                let on = value == pick
                Button { withAnimation(.ease(0.35)) { pick = value } } label: {
                    Text(title).font(.ds(15, .bold)).foregroundStyle(on ? .white : DS.text)
                        .frame(maxWidth: .infinity).frame(height: 42)
                        .background { if on { Capsule(style: .circular).fill(DS.blue).matchedGeometryEffect(id: "tab", in: space) } }
                        .contentShape(Capsule(style: .circular))
                }
                .buttonStyle(PressStyle(lift: 1)).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(5).background(DS.raised, in: Capsule(style: .circular))
    }
}

struct RevealButton: View {
    @Binding var show: Bool
    var body: some View {
        Button { show.toggle() } label: {
            Glyph(show ? "eye.slash" : "eye", size: 20).foregroundStyle(DS.muted)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(show ? "Hide" : "Show")
    }
}

/// Four capsules filling with strength.
struct StrengthMeter: View {
    let score: Int
    static let names = ["Very weak", "Weak", "Fair", "Strong", "Very strong"]

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<4, id: \.self) { i in
                Capsule(style: .circular).fill(i < score ? (score < 3 ? DS.amber : DS.blue) : DS.muted.opacity(0.3)).frame(width: 30, height: 8)
            }
            Text(Self.names[score]).font(.ds(14, .bold)).padding(.leading, 6)
        }
        .animation(DS.spring, value: score)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Text helpers

func relativeDay(_ d: Date) -> String {
    let cal = Calendar.current
    if cal.isDateInToday(d) { return d.formatted(date: .omitted, time: .shortened) }
    if cal.isDateInYesterday(d) { return "Yesterday" }
    return d.formatted(.dateTime.month(.abbreviated).day())
}

/// "123456" → "123 456"
func spaced(_ code: String) -> String {
    code.prefix(code.count / 2) + " " + code.suffix(code.count - code.count / 2)
}
