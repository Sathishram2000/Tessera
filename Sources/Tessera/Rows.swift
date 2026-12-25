import SwiftUI

// MARK: - Rows

/// The blue → black → lime rotation of small circles.
private func rotation(_ i: Int) -> (fill: Color, ink: Color) {
    switch i % 3 { case 0: (DS.blue, .white); case 1: (Color(hex: "#121212")!, .white); default: (DS.lime, DS.ink) }
}

private func initial(_ s: String) -> String { s.first.map { String($0).uppercased() } ?? "?" }

/// Compact row on Home: coloured circle, two lines, something at the end.
struct SmallRow<Trailing: View>: View {
    let index: Int
    let title: String
    let subtitle: String
    var symbol: String? = nil
    var letter = ""
    @ViewBuilder var trailing: Trailing

    var body: some View {
        let (fill, ink) = rotation(index)
        HStack(spacing: 13) {
            Circle().fill(fill).frame(width: 46, height: 46).overlay {
                if let symbol { Glyph(symbol, size: 22) } else { Text(initial(letter)).font(.ds(19, .bold)) }
            }
            .foregroundStyle(ink)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.ds(16, .semibold))
                if !subtitle.isEmpty { Text(subtitle).font(.ds(13)).foregroundStyle(DS.muted) }
            }
            Spacer(minLength: 4)
            HStack(spacing: 10) { trailing }.fixedSize()
        }
        .lineLimit(1)
        .foregroundStyle(DS.text)
        .padding(11).padding(.trailing, 5)
        .background(DS.row, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Big card in the section lists, cycling blue, black and grey, with a round button of its own. The open one wears a blue ring.
struct BigRow<Badge: View>: View {
    let index: Int
    let title: String
    let subtitle: String
    var detail = ""
    var value = ""
    let selected: Bool
    let actionSymbol: String
    let actionLabel: String
    let open: () -> Void
    let action: () -> Void
    @ViewBuilder var badge: Badge

    var body: some View {
        let grey = index % 3 == 2
        Button(action: open) {
            HStack(spacing: 15) {
                Circle().fill(.white).frame(width: 72, height: 72).overlay { badge }.foregroundStyle(DS.ink)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.ds(18))
                    Text(subtitle).font(.ds(14, .regular)).monospacedDigit().opacity(0.85)
                    if !detail.isEmpty { Text(detail).font(.ds(14, .regular)).opacity(0.85) }
                    if !value.isEmpty { Text(value).font(.ds(21, .semibold)).monospacedDigit().contentTransition(.numericText()) }
                }
                .lineLimit(1)
                Spacer(minLength: 54)
            }
            .padding(9)
            .foregroundStyle(grey ? DS.text : .white)
            .background([DS.blue, DS.card, DS.surface][index % 3], in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(PressStyle(lift: 1.008, down: 0.98))
        .overlay(alignment: .trailing) {
            Button(action: action) {
                Glyph(actionSymbol, size: 20).foregroundStyle(grey ? DS.text : .white).frame(width: 44, height: 44)
                    .background(grey ? DS.raised : .white.opacity(0.16), in: Circle())
            }
            .buttonStyle(PressStyle(lift: 1.06, down: 0.88)).help(actionLabel).accessibilityLabel(actionLabel).padding(.trailing, 13)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 32, style: .continuous).strokeBorder(DS.blue, lineWidth: 2.5).padding(-5)
                .opacity(selected ? 1 : 0).scaleEffect(selected ? 1 : 0.97).animation(DS.spring, value: selected).allowsHitTesting(false)
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Ring that drains with the seconds left; amber at the end.
struct TimerRing: View {
    let left: Int
    let period: Int
    var color: Color = DS.blue
    var width: CGFloat = 3
    var label: CGFloat = 12

    var body: some View {
        CountdownArc(left: left, period: period, color: left <= 5 ? DS.amber : color, width: width)
            .overlay { if label > 0 { Text("\(left)").font(.ds(label, .bold)).monospacedDigit() } }
            .accessibilityLabel("\(left) seconds left")
    }
}

/// Line on a black detail screen: white circle, label over value, buttons.
struct DetailRow<Buttons: View>: View {
    let symbol: String
    let label: String
    let value: String
    var ink: Color = .white
    var mono = false
    @ViewBuilder var buttons: Buttons

    var body: some View {
        HStack(spacing: 13) {
            CircleIcon(symbol: symbol, tone: .white, size: 48)
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.ds(12, .semibold)).foregroundStyle(Color(white: 0.6))
                Text(value.isEmpty ? "—" : value).font(mono ? .system(size: 16, weight: .semibold, design: .monospaced) : .ds(17, .semibold))
                    .monospacedDigit().foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.6).textSelection(.enabled)
            }
            Spacer(minLength: 8)
            buttons
        }
        .padding(6).frame(minHeight: 60)
        .background(DS.line, in: Capsule(style: .circular))
    }
}

struct RowButton: View {
    let symbol: String
    let label: String
    let action: () -> Void
    init(_ symbol: String, _ label: String, action: @escaping () -> Void) { self.symbol = symbol; self.label = label; self.action = action }
    var body: some View { CircleButton(symbol: symbol, label: label, tone: .raisedDark, size: 44, action: action) }
}

/// Selectable row in the clipboard and fill-login windows; the chosen one turns blue.
struct PillRow<Badge: View, Trailing: View>: View {
    let title: String
    var titleFont: Font = .ds(16, .semibold)
    let subtitle: String
    var selected = false
    var height: CGFloat = 70
    @ViewBuilder var badge: Badge
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 13) {
            badge.frame(width: height - 22, height: height - 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(titleFont)
                Text(subtitle).font(.ds(13)).opacity(selected ? 0.85 : 0.6)
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            trailing
        }
        .foregroundStyle(selected ? .white : DS.text)
        .padding(.horizontal, 11)
        .frame(height: height)
        .background(selected ? DS.blue : DS.row, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .animation(.ease(0.25), value: selected)
    }
}

extension Note {
    var name: String { title.isEmpty ? "Untitled" : title }
    var preview: String {
        let p = body.split(separator: "\n").prefix(2).joined(separator: " · ")
        return p.isEmpty ? "A blank page" : p
    }
    var words: Int { body.split(whereSeparator: \.isWhitespace).count }
}

extension OTPAccount {
    func secondsLeft(at date: Date) -> Int {
        let p = max(period, 1)
        return p - Int(date.timeIntervalSince1970) % p
    }
}

/// White circle with the clip's kind, or the colour itself.
struct ClipBadge: View {
    let clip: Clip
    var icon: CGFloat = 22
    var body: some View {
        Circle().fill(.white).overlay {
            if clip.kind == .color, let c = Color(hex: clip.trimmed) { Circle().fill(c).padding(5) }
            else { Glyph(clip.kind.symbol, size: icon).foregroundStyle(clip.kind.tint) }
        }
    }
}

struct ClipRow: View {
    let clip: Clip
    let selected: Bool
    /// Position in the clipboard window, for its ⌘1–9 label.
    var index: Int? = nil

    var body: some View {
        let kind = clip.kind
        PillRow(title: clip.preview, titleFont: kind == .code ? .system(size: 13, weight: .medium, design: .monospaced) : .ds(16, .semibold),
                subtitle: "\(clip.age) · \(clip.sizeLabel)",
                selected: selected) {
            ClipBadge(clip: clip)
                .overlay(alignment: .bottomTrailing) {
                    if let app = AppInfo.lookup(clip.app) { Image(nsImage: app.icon).resizable().frame(width: 20, height: 20).help(app.name) }
                }
        } trailing: {
            if clip.pinned {
                Glyph("pin.fill", size: 16).foregroundStyle(selected ? DS.lime : DS.blue).accessibilityLabel("Pinned").transition(.scale)
            }
            if let index, index < 9 {
                Text("⌘\(index + 1)").font(.ds(13, .bold)).foregroundStyle(selected ? DS.ink : DS.muted)
                    .padding(.horizontal, 9).frame(height: 26)
                    .background(selected ? DS.lime : DS.raised, in: Capsule(style: .circular))
            }
        }
    }
}

// MARK: - Payment card

/// Fill and text colour per saved card style (0–4). The order is shared with the phone apps' colours.
let cardStyles: [(fill: Color, text: Color)] = [
    (Color(hex: "#0D0D0D")!, .white), (DS.blue, .white), (DS.lime, DS.ink),
    (Color(hex: "#C9CCD3")!, DS.ink), (Color(hex: "#08216B")!, .white),
]

/// Click flips it to the back, where the security code is.
struct PaymentCard: View {
    let card: Card
    var revealed = false
    var width: CGFloat = 400
    @Binding var flipped: Bool

    var body: some View {
        Button { flipped.toggle() } label: {
            ZStack {
                face(back: false).opacity(flipped ? 0 : 1)
                face(back: true).rotation3DEffect(.degrees(180), axis: (0, 1, 0)).opacity(flipped ? 1 : 0)
            }
            .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (0, 1, 0), perspective: 0.3)
            .animation(.interpolatingSpring(stiffness: 120, damping: 15), value: flipped)
        }
        .buttonStyle(PressStyle(lift: 1.01))
        .help(flipped ? "Click to flip back" : "Click to flip")
        .accessibilityLabel("\(card.brand) card ending \(card.last4). Flip")
    }

    private func face(back: Bool) -> some View {
        let style = cardStyles[card.style % cardStyles.count]
        let s = width / 400
        return VStack(alignment: .leading, spacing: 0) {
            if back {
                Rectangle().fill(.black.opacity(0.85)).frame(height: 44 * s).padding(.horizontal, -24 * s).padding(.top, 6 * s)
                HStack(spacing: 8 * s) {
                    Text(card.holder.isEmpty ? " " : card.holder).font(.ds(13 * s)).lineLimit(1)
                        .foregroundStyle(DS.ink.opacity(0.7))
                        .padding(.horizontal, 14 * s).frame(maxWidth: .infinity, alignment: .leading).frame(height: 34 * s)
                        .background(.white, in: Capsule(style: .circular))
                    Text(card.cvv.isEmpty ? "—" : card.cvv).font(.system(size: 16 * s, weight: .semibold, design: .monospaced))
                        .foregroundStyle(DS.ink).frame(width: 74 * s, height: 34 * s).background(.white, in: Capsule(style: .circular))
                }
                .padding(.top, 18 * s)
                Spacer(minLength: 0)
                Text(card.grouped).font(.system(size: 20 * s, weight: .medium, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.6)
                Text("Valid thru \(card.expiry)").font(.ds(13 * s)).opacity(0.75).padding(.top, 4)
            } else {
                HStack {
                    Text(card.nickname.isEmpty ? "Card" : card.nickname).font(.ds(16 * s)).opacity(0.8).lineLimit(1)
                    Spacer()
                    Text(card.brand).font(.ds(21 * s, .bold))
                }
                Spacer(minLength: 0)
                Text(revealed ? card.grouped : "••••  ••••  ••••  \(card.last4)")
                    .font(.ds(27 * s, .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                HStack(spacing: 14 * s) {
                    Text(card.holder.isEmpty ? " " : card.holder).lineLimit(1)
                    Text(card.expiry).monospacedDigit().opacity(0.8)
                }
                .font(.ds(14 * s))
            }
        }
        .foregroundStyle(style.text)
        .padding(24 * s)
        .frame(width: width, height: width / 1.586)
        .background(Silk(base: style.fill))
        .clipShape(RoundedRectangle(cornerRadius: 26 * s, style: .continuous))
    }
}

/// A card in the wallet stack: its top strip shows, the open one slides out.
struct WalletSlot: View {
    let card: Card
    let selected: Bool

    var body: some View {
        let style = cardStyles[card.style % cardStyles.count]
        VStack(alignment: .leading) {
            HStack(alignment: .firstTextBaseline) {
                Text(card.nickname.isEmpty ? card.brand : card.nickname).font(.ds(19, .semibold))
                Spacer()
                Text("•• \(card.last4)").font(.ds(16, .semibold)).monospacedDigit()
            }
            Spacer(minLength: 0)
            HStack {
                Text(card.holder.isEmpty ? " " : card.holder)
                Spacer()
                Text(card.expiry).monospacedDigit()
                Text(card.brand).font(.ds(16, .medium)).padding(.leading, 6)
            }
            .font(.ds(12))
        }
        .lineLimit(1)
        .foregroundStyle(style.text)
        .padding(.horizontal, 20).padding(.vertical, 18)
        .frame(height: 160)
        .background(Silk(base: style.fill))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(DS.background, lineWidth: 2) }
        .offset(x: selected ? 14 : 0)
        .animation(DS.spring, value: selected)
    }
}
