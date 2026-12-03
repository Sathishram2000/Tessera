import SwiftUI
import AppKit

// MARK: - Comic page design system
// Flat colour, thick ink outlines, hard offset shadows and poster lettering. No glass, no blur.

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    /// Follows the system appearance without needing the environment.
    static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { a in
            let h = a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255, blue: CGFloat(h & 0xFF) / 255, alpha: 1)
        })
    }
}

enum Ink {
    static let ink = Color(hex: 0x121114)          // outlines + shadows, both modes
    static let bg = Color.dyn(0xFBF3E2, 0x2A2731)
    static let paper = Color.dyn(0xFFFFFF, 0x3A3642)
    static let text = Color.dyn(0x121114, 0xF6EEDC)
    static let yellow = Color(hex: 0xFFD23F)
    static let pink = Color(hex: 0xF0457A)
    static let teal = Color(hex: 0x37CFAC)
    static let violet = Color(hex: 0x7C6BFF)
    static let forest = Color(hex: 0x1F4A40)
    static let orange = Color(hex: 0xFF8A3D)
    static let line: CGFloat = 2.5
}

extension Font {
    /// Poster lettering: black, italic, condensed. Callers uppercase the text.
    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .black).italic().width(.condensed) }
}

// MARK: - Sections

enum Route: String, CaseIterable, Identifiable, Hashable {
    case home, notes, cards, passwords, codes
    var id: Self { self }

    var title: String {
        switch self {
        case .home: "Home"
        case .notes: "Notes"
        case .cards: "Wallet"
        case .passwords: "Keys"
        case .codes: "Codes"
        }
    }

    var symbol: String {
        switch self {
        case .home: "square.grid.2x2.fill"
        case .notes: "note.text"
        case .cards: "creditcard.fill"
        case .passwords: "key.fill"
        case .codes: "lock.rotation"
        }
    }

    var tint: Color {
        switch self {
        case .home, .cards: Ink.pink
        case .notes: Ink.yellow
        case .passwords: Ink.teal
        case .codes: Ink.violet
        }
    }
}

// MARK: - Boxes

extension View {
    /// The comic box: flat fill, ink outline, hard shadow knocked down-right.
    func comicBox(_ fill: Color, radius: CGFloat = 5, shadow: CGFloat = 4) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(fill)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Ink.ink, lineWidth: Ink.line))
            .background(shape.fill(Ink.ink).offset(x: shadow, y: shadow))
    }
}

/// Ink caption box: "1 · LIVE CODES" in the panel's accent colour.
struct Tag: View {
    let text: String
    var color: Color = Ink.yellow
    var body: some View {
        Text(text.uppercased()).font(.display(15)).foregroundStyle(color).lineLimit(1)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(Ink.ink)
    }
}

/// A comic panel with an optional caption tag tucked into its top-left corner.
struct Panel<Content: View>: View {
    var fill: Color = Ink.paper
    var tag: String? = nil
    var tagColor: Color = Ink.yellow
    var fg: Color = Ink.text
    var pad: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let tag { Tag(text: tag, color: tagColor) }
            content.padding(pad).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .foregroundStyle(fg)
        .comicBox(fill)
    }
}

/// Display-lettered button; pressing knocks it into its shadow.
struct ComicButtonStyle: ButtonStyle {
    var fill: Color = Ink.paper
    var text: Color? = nil      // nil: the colour that reads on the fill
    var size: CGFloat = 17
    var height: CGFloat = 40

    func makeBody(configuration c: Configuration) -> some View {
        let down = c.isPressed
        let text = text ?? (fill == Ink.paper ? Ink.text : onFill(fill))
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return c.label
            .font(.display(size)).textCase(.uppercase).foregroundStyle(text).lineLimit(1)
            .padding(.horizontal, 16).frame(minHeight: height)
            .background(fill).clipShape(shape)
            .overlay(shape.strokeBorder(Ink.ink, lineWidth: Ink.line))
            .background(shape.fill(Ink.ink).offset(x: down ? -2 : 4, y: down ? -2 : 4))
            .offset(x: down ? 3 : 0, y: down ? 3 : 0)
            .contentShape(shape)
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: down)
    }
}

extension ButtonStyle where Self == ComicButtonStyle {
    static func comic(_ fill: Color = Ink.paper, text: Color? = nil, size: CGFloat = 17, height: CGFloat = 40) -> ComicButtonStyle {
        ComicButtonStyle(fill: fill, text: text, size: size, height: height)
    }
}

/// Speech bubble with a tail at the bottom-left.
struct BubbleShape: Shape {
    func path(in r: CGRect) -> Path {
        let t: CGFloat = 12, rad: CGFloat = 18, b = r.maxY - t
        var p = Path()
        p.move(to: CGPoint(x: r.minX + rad, y: r.minY))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: b), radius: rad)
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: b), tangent2End: CGPoint(x: r.minX, y: b), radius: rad)
        p.addLine(to: CGPoint(x: r.minX + 52, y: b))
        p.addLine(to: CGPoint(x: r.minX + 30, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + 34, y: b))
        p.addArc(tangent1End: CGPoint(x: r.minX, y: b), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: rad)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY), radius: rad)
        p.closeSubpath()
        return p
    }
}

struct Bubble: View {
    let text: String
    var fill: Color = .white
    var body: some View {
        Text(text).font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 24)
            .background(BubbleShape().fill(fill))
            .overlay(BubbleShape().stroke(Ink.ink, lineWidth: Ink.line))
    }
}

/// "Password strength 72%" over an outlined bar.
struct PowerBar: View {
    let label: String
    let fraction: Double
    var tint: Color = Ink.yellow
    var showPercent = true

    var body: some View {
        let f = min(max(fraction, 0), 1)
        VStack(alignment: .leading, spacing: 6) {
            Text(showPercent ? "\(label) \(Int((f * 100).rounded()))%" : label).font(.system(size: 13, weight: .semibold))
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Rectangle().fill(.white)
                    Rectangle().fill(tint).frame(width: g.size.width * f)
                }
                .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: 2))
            }
            .frame(height: 20)
            .animation(.linear(duration: 0.9), value: f)
        }
    }
}

/// The pink hero background: lighter rays fanning out from the left.
struct Sunburst: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Ink.pink))
            let c = CGPoint(x: size.width * 0.12, y: size.height * 0.55), r = max(size.width, size.height) * 1.6
            for i in stride(from: 0, to: 36, by: 2) {
                let a0 = Double(i) * .pi / 18, a1 = Double(i + 1) * .pi / 18
                var p = Path()
                p.move(to: c)
                p.addLine(to: CGPoint(x: c.x + r * cos(a0), y: c.y + r * sin(a0)))
                p.addLine(to: CGPoint(x: c.x + r * cos(a1), y: c.y + r * sin(a1)))
                p.closeSubpath()
                ctx.fill(p, with: .color(Color(hex: 0xF46A95)))
            }
        }
    }
}

/// Warm newsprint with a halftone dot grid.
struct Halftone: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let dark = scheme == .dark
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(dark ? Color(hex: 0x2A2731) : Color(hex: 0xFBF3E2)))
            let dot = dark ? Color.white.opacity(0.06) : Color(hex: 0xE6D9BC)
            var p = Path()
            for y in stride(from: 7.0, to: size.height, by: 14) {
                for x in stride(from: 7.0, to: size.width, by: 14) { p.addEllipse(in: CGRect(x: x - 1.3, y: y - 1.3, width: 2.6, height: 2.6)) }
            }
            ctx.fill(p, with: .color(dot))
        }
        .ignoresSafeArea()
    }
}

/// Poster text with an ink outline and a hard ink shadow ("12", "TESSERA!").
struct OutlinedText: View {
    let text: String
    let size: CGFloat
    var fill: Color = Ink.yellow
    var drop: CGFloat = 4

    var body: some View {
        let t = Text(text).font(.display(size))
        let o = max(1.5, size / 30)
        ZStack {
            t.foregroundStyle(Ink.ink).offset(x: drop, y: drop)
            ForEach(0..<8, id: \.self) { i in
                let a = Double(i) * .pi / 4
                t.foregroundStyle(Ink.ink).offset(x: o * cos(a), y: o * sin(a))
            }
            t.foregroundStyle(fill)
        }
        .fixedSize()
    }
}

struct Logo: View {
    var body: some View { OutlinedText(text: "TESSERA!", size: 36, drop: 3).rotationEffect(.degrees(-3)) }
}

/// Small ink-outlined square in a section colour: a letter or a symbol.
struct IconSquare: View {
    var letter: String? = nil
    var symbol: String? = nil
    var fill: Color
    var size: CGFloat = 34

    var body: some View {
        Group {
            if let letter { Text(letter.prefix(1).uppercased()).font(.display(size * 0.55)) }
            else { Image(systemName: symbol ?? "circle").font(.system(size: size * 0.42, weight: .bold)) }
        }
        .foregroundStyle(fill == Ink.forest || fill == Ink.violet ? .white : Ink.ink)
        .frame(width: size, height: size)
        .background(fill)
        .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: 2))
    }
}

/// A list row: outlined box, yellow when selected.
struct RowBox<Content: View>: View {
    var selected = false
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 12) { content }
            .foregroundStyle(selected ? Ink.ink : Ink.text)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Ink.yellow : Ink.paper)
            .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: 2))
            .contentShape(.rect)
    }
}

/// Labelled outlined field; focus lights the border and a thick bar underneath in the section colour.
struct ComicField<Accessory: View>: View {
    let label: String
    @Binding var text: String
    var prompt = ""
    var mono = false
    var secure = false
    var tint: Color = Ink.yellow
    @ViewBuilder var accessory: Accessory
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased()).font(.display(13)).foregroundStyle(Ink.text.opacity(0.75))
            HStack(spacing: 8) {
                Group {
                    if secure { SecureField("", text: $text, prompt: Text(prompt)) }
                    else { TextField("", text: $text, prompt: Text(prompt)) }
                }
                .textFieldStyle(.plain)
                .font(.system(size: 15, design: mono ? .monospaced : .default))
                .foregroundStyle(Ink.text)
                .focused($focused)
                accessory
            }
            .padding(.horizontal, 12).frame(height: 40)
            .background(Ink.paper)
            .overlay(alignment: .bottom) { if focused { Rectangle().fill(tint).frame(height: 4) } }
            .overlay(Rectangle().strokeBorder(focused ? tint : Ink.ink, lineWidth: Ink.line))
        }
    }
}

extension ComicField where Accessory == EmptyView {
    init(label: String, text: Binding<String>, prompt: String = "", mono: Bool = false, secure: Bool = false, tint: Color = Ink.yellow) {
        self.init(label: label, text: text, prompt: prompt, mono: mono, secure: secure, tint: tint) { EmptyView() }
    }
}

/// Four outlined boxes filling with strength.
let strengthNames = ["Very weak", "Weak", "Fair", "Strong", "Very strong"]

struct StrengthBoxes: View {
    let score: Int
    var body: some View {
        let colors = [Ink.pink, Ink.orange, Ink.yellow, Ink.teal]
        HStack(spacing: 5) {
            ForEach(0..<4, id: \.self) { i in
                Rectangle().fill(i < score ? colors[max(score - 1, 0)] : .clear)
                    .frame(width: 30, height: 12)
                    .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: 2))
            }
            Text(strengthNames[score].uppercased()).font(.display(14)).padding(.leading, 6)
        }
    }
}

// MARK: - Payment card, comic style

let cardFills: [Color] = [Ink.pink, Ink.violet, Ink.teal, Ink.orange, Ink.forest]

/// A flat comic card: colour fill, ink border, hard shadow. Click flips it to the back.
struct ComicCard: View {
    let card: Card
    var revealed = false
    var width: CGFloat = 400
    @State private var flipped = false

    var body: some View {
        ZStack {
            face(back: false).opacity(flipped ? 0 : 1)
            face(back: true).rotation3DEffect(.degrees(180), axis: (0, 1, 0)).opacity(flipped ? 1 : 0)
        }
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (0, 1, 0), perspective: 0.3)
        .animation(.spring(response: 0.6, dampingFraction: 0.72), value: flipped)
        .onTapGesture { flipped.toggle() }
        .help(flipped ? "Click to flip back" : "Click to flip")
    }

    private func face(back: Bool) -> some View {
        let fill = cardFills[card.style % cardFills.count]
        let fg: Color = fill == Ink.forest || fill == Ink.violet ? .white : Ink.ink
        let s = width / 400
        return VStack(alignment: .leading, spacing: 0) {
            if back {
                Rectangle().fill(Ink.ink).frame(height: 44 * s).padding(.horizontal, -20 * s).padding(.top, 14 * s)
                HStack(spacing: 0) {
                    Rectangle().fill(.white).frame(height: 34 * s)
                        .overlay(alignment: .leading) {
                            Text(card.holder.isEmpty ? " " : card.holder).font(.system(size: 13 * s).italic()).foregroundStyle(Ink.ink.opacity(0.6)).padding(.leading, 10)
                        }
                    Text(card.cvv.isEmpty ? "—" : card.cvv).font(.system(size: 16 * s, weight: .bold, design: .monospaced)).foregroundStyle(Ink.ink)
                        .frame(width: 70 * s, height: 34 * s).background(Ink.yellow)
                        .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: 2))
                }
                .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: 2))
                .padding(.top, 16 * s)
                Spacer(minLength: 0)
                Text(card.grouped).font(.system(size: 20 * s, weight: .bold, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.6)
                Text("VALID THRU \(card.expiry)").font(.display(14 * s)).padding(.top, 4)
            } else {
                HStack {
                    Text((card.nickname.isEmpty ? "Card" : card.nickname).uppercased()).font(.display(18 * s)).lineLimit(1)
                    Spacer()
                    Text(card.brand.uppercased()).font(.display(26 * s))
                }
                Spacer(minLength: 0)
                Rectangle().fill(Ink.yellow).frame(width: 44 * s, height: 32 * s)
                    .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: 2))
                    .overlay(Rectangle().fill(Ink.ink).frame(height: 2))
                Spacer(minLength: 0)
                Text(revealed ? card.grouped : "••••  ••••  ••••  \(card.last4)")
                    .font(.system(size: 22 * s, weight: .bold, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                HStack(alignment: .bottom) {
                    Text(card.holder.isEmpty ? " " : card.holder.uppercased()).font(.display(14 * s)).lineLimit(1)
                    Spacer()
                    Text(card.expiry).font(.system(size: 14 * s, weight: .bold, design: .monospaced))
                }
            }
        }
        .foregroundStyle(fg)
        .padding(20 * s)
        .frame(width: width, height: width / 1.586)
        .comicBox(fill, radius: 12 * s, shadow: 6 * s)
    }
}

// MARK: - Small helpers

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

/// Fill + the text colour that reads on it.
func onFill(_ c: Color) -> Color { c == Ink.forest || c == Ink.violet ? .white : Ink.ink }
