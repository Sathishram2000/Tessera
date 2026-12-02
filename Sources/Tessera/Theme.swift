import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - Sections

enum Route: String, CaseIterable, Identifiable, Hashable {
    case home, notes, cards, passwords, codes
    var id: Self { self }

    var title: String {
        switch self {
        case .home: "Home"
        case .notes: "Notes"
        case .cards: "Cards"
        case .passwords: "Passwords"
        case .codes: "Codes"
        }
    }

    var symbol: String {
        switch self {
        case .home: "circle.hexagongrid.fill"
        case .notes: "note.text"
        case .cards: "creditcard.fill"
        case .passwords: "key.fill"
        case .codes: "lock.rotation"
        }
    }

    var tint: Color {
        switch self {
        case .home: Color(hex: 0x6E6BFF)
        case .notes: Color(hex: 0xF29A38)
        case .cards: Color(hex: 0xF0508C)
        case .passwords: Color(hex: 0x23B47E)
        case .codes: Color(hex: 0x7B5CFF)
        }
    }

    /// Four hues the living background is woven from.
    var hues: [Color] {
        let hex: [UInt32] = switch self {
        case .home: [0x7C7BFF, 0x4FC3F7, 0xF48FB1, 0xB39DDB]
        case .notes: [0xFFC857, 0xF29A38, 0xFF7A6B, 0xFFE3A3]
        case .cards: [0xF0508C, 0xA45CFF, 0xFF8FB8, 0xFFB38A]
        case .passwords: [0x23B47E, 0x34C3D6, 0x9BE38C, 0x4D8DFF]
        case .codes: [0x7B5CFF, 0x45B8FF, 0xC48BFF, 0x5BE0D0]
        }
        return hex.map(Color.init(hex:))
    }
}

// MARK: - Living background

/// A slowly drifting mesh gradient — the thing Liquid Glass refracts.
struct LivingBackground: View {
    let route: Route
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { ctx in
            let t = Float(ctx.date.timeIntervalSinceReferenceDate / 7)
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5 + 0.12 * sin(t * 0.7), 0], [1, 0],
                    [0, 0.5 + 0.12 * sin(t)], [0.5 + 0.16 * cos(t * 0.8), 0.5 + 0.16 * sin(t * 1.1)], [1, 0.5 + 0.12 * cos(t)],
                    [0, 1], [0.5 + 0.12 * cos(t * 0.6), 1], [1, 1],
                ],
                colors: colors
            )
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.9), value: route)
    }

    private var colors: [Color] {
        let dark = scheme == .dark
        let h = route.hues.map { dark ? $0.mix(with: .black, by: 0.5) : $0.mix(with: .white, by: 0.35) }
        let base: Color = dark ? Color(hex: 0x0B0B12) : Color(hex: 0xF7F7FB)
        return [h[0], base, h[1],
                h[3], h[0].mix(with: base, by: 0.55), base,
                h[2], h[1].mix(with: base, by: 0.5), h[3]]
    }
}

// MARK: - Glass helpers

extension View {
    func glassPanel(_ radius: CGFloat = 26, tint: Color? = nil, interactive: Bool = false) -> some View {
        var glass = Glass.regular.interactive(interactive)
        if let tint { glass = glass.tint(tint.opacity(0.22)) }
        return glassEffect(glass, in: .rect(cornerRadius: radius))
    }
}

struct SectionLabel: View {
    let text: String
    var trailing: String? = nil
    var body: some View {
        HStack {
            Text(text).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
            Spacer()
            if let trailing { Text(trailing).font(.system(size: 12)).foregroundStyle(.tertiary) }
        }
    }
}

/// Initial-letter monogram with a stable colour derived from the name.
struct Monogram: View {
    let name: String
    var size: CGFloat = 36

    var body: some View {
        let hue = Double(name.lowercased().unicodeScalars.reduce(0) { $0 &+ Int($1.value) * 31 } % 360) / 360
        Text(String(name.prefix(1)).uppercased())
            .font(.system(size: size * 0.44, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                LinearGradient(colors: [Color(hue: hue, saturation: 0.55, brightness: 0.95), Color(hue: (hue + 0.08).truncatingRemainder(dividingBy: 1), saturation: 0.75, brightness: 0.75)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .rect(cornerRadius: size * 0.3)
            )
    }
}

/// Countdown ring for TOTP codes.
struct CountdownRing: View {
    let remaining: Int
    let period: Int
    var tint: Color = Route.codes.tint
    var size: CGFloat = 28

    var body: some View {
        let urgent = remaining <= 5
        ZStack {
            Circle().stroke(.primary.opacity(0.1), lineWidth: 3)
            Circle()
                .trim(from: 0, to: Double(remaining) / Double(period))
                .stroke(urgent ? Color.red : tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: remaining)
            Text("\(remaining)").font(.system(size: size * 0.36, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(urgent ? .red : .secondary)
        }
        .frame(width: size, height: size)
    }
}

/// A labelled value with copy (and optional reveal) glass buttons.
struct FieldRow: View {
    let label: String
    let value: String
    var secret = false
    var mono = false
    var onCopy: (() -> Void)? = nil
    @State private var reveal = false

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                Text(value.isEmpty ? "—" : (secret && !reveal ? String(repeating: "•", count: 12) : value))
                    .font(mono ? .system(size: 15, design: .monospaced) : .system(size: 15))
                    .textSelection(.enabled)
                    .lineLimit(1)
            }
            Spacer()
            if secret && !value.isEmpty {
                Button { reveal.toggle() } label: { Image(systemName: reveal ? "eye.slash" : "eye") }
                    .buttonStyle(.glass).help(reveal ? "Hide" : "Show")
            }
            if let onCopy, !value.isEmpty {
                Button(action: onCopy) { Image(systemName: "doc.on.doc") }
                    .buttonStyle(.glass).help("Copy \(label.lowercased())")
            }
        }
        .padding(.vertical, 8)
    }
}

struct EmptyHint: View {
    let symbol: String
    let title: String
    var message: String = ""
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 34, weight: .light)).foregroundStyle(.secondary)
            Text(title).font(.system(size: 16, weight: .semibold))
            if !message.isEmpty { Text(message).font(.system(size: 13)).foregroundStyle(.secondary) }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Selectable row background used inside glass list panels (no glass-on-glass).
struct RowBackground: View {
    let selected: Bool
    let tint: Color
    var body: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(selected ? tint.opacity(0.22) : .clear)
    }
}

func relativeDay(_ d: Date) -> String {
    let cal = Calendar.current
    if cal.isDateInToday(d) { return d.formatted(date: .omitted, time: .shortened) }
    if cal.isDateInYesterday(d) { return "Yesterday" }
    return d.formatted(.dateTime.month(.abbreviated).day())
}

// MARK: - Payment card

let cardStyles: [[Color]] = [
    [Color(hex: 0xFF5F9E), Color(hex: 0x8E5CFF)],
    [Color(hex: 0x38B6FF), Color(hex: 0x6A5BFF)],
    [Color(hex: 0xFFB347), Color(hex: 0xFF5F6D)],
    [Color(hex: 0x2BD9A0), Color(hex: 0x1E9BD7)],
    [Color(hex: 0x3A3B4A), Color(hex: 0x14151C)],
]

struct CardFace: View {
    let card: Card
    var revealed = false
    var scale: CGFloat = 1

    var body: some View {
        let colors = cardStyles[card.style % cardStyles.count]
        let shape = RoundedRectangle(cornerRadius: 16 * scale, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(card.nickname.isEmpty ? "Card" : card.nickname).font(.system(size: 14 * scale, weight: .semibold)).lineLimit(1)
                Spacer()
                Text(card.brand).font(.system(size: 17 * scale, weight: .heavy)).italic()
            }
            Spacer(minLength: 0)
            RoundedRectangle(cornerRadius: 5 * scale)
                .fill(LinearGradient(colors: [Color(hex: 0xF6E27A), Color(hex: 0xC9A646)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 36 * scale, height: 27 * scale)
            Spacer(minLength: 0)
            Text(revealed ? card.grouped : "••••  ••••  ••••  \(card.last4)")
                .font(.system(size: 18 * scale, weight: .medium, design: .monospaced))
                .lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                Text(card.holder.isEmpty ? " " : card.holder.uppercased()).font(.system(size: 11 * scale, weight: .semibold)).lineLimit(1)
                Spacer()
                Text(card.expiry).font(.system(size: 11 * scale, weight: .semibold, design: .monospaced))
            }
        }
        .foregroundStyle(.white)
        .padding(18 * scale)
        .aspectRatio(1.586, contentMode: .fit)
        .background {
            ZStack {
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(.white.opacity(0.14)).scaleEffect(1.2).offset(x: 130 * scale, y: -90 * scale)
                LinearGradient(colors: [.white.opacity(0.28), .clear], startPoint: .topLeading, endPoint: .center)
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.3), lineWidth: 0.8))
        .shadow(color: colors[1].opacity(0.3), radius: 14 * scale, y: 8 * scale)
    }
}

/// "123456" → "123 456"
func spaced(_ code: String) -> String {
    code.prefix(code.count / 2) + " " + code.suffix(code.count - code.count / 2)
}

/// A card you flip in 3D: front shows the masked number, back reveals number and CVV.
struct FlipCard: View {
    let card: Card
    @State private var flipped = false

    var body: some View {
        ZStack {
            CardFace(card: card).opacity(flipped ? 0 : 1)
            CardBack(card: card)
                .rotation3DEffect(.degrees(180), axis: (0, 1, 0))
                .opacity(flipped ? 1 : 0)
        }
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (0, 1, 0), perspective: 0.35)
        .animation(.spring(response: 0.65, dampingFraction: 0.72), value: flipped)
        .onTapGesture { flipped.toggle() }
        .help(flipped ? "Click to flip back" : "Click to flip and reveal")
    }
}

struct CardBack: View {
    let card: Card

    var body: some View {
        let colors = cardStyles[card.style % cardStyles.count]
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        VStack(alignment: .leading, spacing: 14) {
            Rectangle().fill(.black.opacity(0.75)).frame(height: 38).padding(.horizontal, -18).padding(.top, 8)
            HStack(spacing: 0) {
                Rectangle().fill(.white.opacity(0.85)).frame(height: 32)
                    .overlay(alignment: .leading) {
                        Text(card.holder.isEmpty ? " " : card.holder).font(.system(size: 13, design: .serif)).italic()
                            .foregroundStyle(.black.opacity(0.55)).padding(.leading, 10)
                    }
                Text(card.cvv.isEmpty ? "—" : card.cvv)
                    .font(.system(size: 15, weight: .bold, design: .monospaced)).foregroundStyle(.black)
                    .frame(width: 64, height: 32).background(.white)
            }
            Spacer(minLength: 0)
            Text(card.grouped).font(.system(size: 18, weight: .medium, design: .monospaced))
                .lineLimit(1).minimumScaleFactor(0.6).textSelection(.enabled)
            HStack {
                Text("VALID THRU \(card.expiry)").font(.system(size: 11, weight: .semibold, design: .monospaced))
                Spacer()
                Text(card.brand).font(.system(size: 15, weight: .heavy)).italic()
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18).padding(.bottom, 18)
        .aspectRatio(1.586, contentMode: .fit)
        .background(LinearGradient(colors: colors.reversed(), startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.3), lineWidth: 0.8))
        .shadow(color: colors[1].opacity(0.3), radius: 14, y: 8)
    }
}
