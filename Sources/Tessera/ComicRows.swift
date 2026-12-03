import SwiftUI

// MARK: - Sidebar rows: each section's list is made of the thing itself.
// Notes are taped paper slips, cards sit in a wallet stack, keys hang as luggage tags, codes are ticket stubs.

/// Lifts a row a little under the pointer.
struct HoverLift: ViewModifier {
    @State private var over = false
    func body(content: Content) -> some View {
        content.offset(y: over ? -2 : 0)
            .onHover { h in withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { over = h } }
    }
}

// MARK: Notes — paper slip with a strip of tape, typewritten, date-stamped

struct NoteSlip: View {
    let note: Note
    let selected: Bool
    let index: Int

    var body: some View {
        let words = note.body.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
        let preview = note.body.split(separator: "\n").prefix(2).joined(separator: " · ")
        VStack(alignment: .leading, spacing: 6) {
            Text(note.title.isEmpty ? "Untitled" : note.title)
                .font(NoteDetail.typewriter(16, bold: true)).lineLimit(1)
            Text(preview.isEmpty ? "A blank page…" : preview)
                .font(NoteDetail.typewriter(12)).opacity(0.65).lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Text(relativeDay(note.updated).uppercased())
                    .font(NoteDetail.typewriter(10, bold: true)).foregroundStyle(NoteDetail.margin)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(NoteDetail.margin, lineWidth: 1.5))
                    .rotationEffect(.degrees(-3))
                Spacer()
                Text("\(words) word\(words == 1 ? "" : "s")").font(NoteDetail.typewriter(11)).opacity(0.5)
            }
            .padding(.top, 2)
        }
        .foregroundStyle(NoteDetail.type)
        .padding(.leading, 26).padding(.trailing, 14).padding(.vertical, 13)
        .background(alignment: .leading) {
            // red margin rule; thick and pink when this note is open
            Rectangle().fill(selected ? Ink.pink : NoteDetail.margin.opacity(0.6))
                .frame(width: selected ? 7 : 2).padding(.leading, selected ? 0 : 14)
        }
        .comicBox(NoteDetail.paper, radius: 3, shadow: selected ? 6 : 3)
        .overlay(alignment: .top) {
            // strip of tape holding the slip down
            Rectangle().fill(Ink.yellow.opacity(0.8)).frame(width: 54, height: 15)
                .overlay(Rectangle().strokeBorder(Ink.ink.opacity(0.25), lineWidth: 1))
                .rotationEffect(.degrees(index % 2 == 0 ? -5 : 4)).offset(x: index % 2 == 0 ? -40 : 50, y: -8)
        }
        .rotationEffect(.degrees(selected ? 0 : (index % 2 == 0 ? -0.8 : 0.7)))
        .offset(x: selected ? 6 : 0)
        .padding(.top, 10)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: selected)
    }
}

// MARK: Wallet — cards stacked in slots; the open one slides out

struct WalletSlot: View {
    let card: Card
    let selected: Bool

    var body: some View {
        let fill = cardFills[card.style % cardFills.count]
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text((card.nickname.isEmpty ? card.brand : card.nickname).uppercased()).font(.display(18)).lineLimit(1)
                Spacer()
                Text("•• \(card.last4)").font(.system(size: 15, weight: .bold, design: .monospaced))
            }
            HStack(alignment: .center) {
                Rectangle().fill(Ink.yellow).frame(width: 30, height: 22)
                    .overlay(Rectangle().strokeBorder(Ink.ink, lineWidth: 2))
                    .overlay(Rectangle().fill(Ink.ink).frame(height: 2))
                Spacer()
            }
            .padding(.top, 26)   // below the strip that peeks out of the wallet
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                Text(card.holder.isEmpty ? " " : card.holder.uppercased()).font(.display(12)).lineLimit(1).opacity(0.85)
                Spacer()
                Text(card.expiry).font(.system(size: 12, weight: .bold, design: .monospaced)).opacity(0.85)
                Text(card.brand.uppercased()).font(.display(20)).padding(.leading, 8)
            }
        }
        .foregroundStyle(onFill(fill))
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(height: 128)
        .background(Dots().mask(LinearGradient(colors: [.black, .clear], startPoint: .topTrailing, endPoint: .center)))
        .comicBox(fill, radius: 11, shadow: selected ? 6 : 3)
        .offset(x: selected ? 18 : 0, y: selected ? -4 : 0)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: selected)
    }
}

// MARK: Keys — luggage tag on a string, stamped with its health

struct KeyTagShape: InsettableShape {
    var inset: CGFloat = 0
    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let c = min(22, r.height * 0.34)
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - c))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        p.closeSubpath()
        let hole = 13 + inset * 2
        return p.subtracting(Path(ellipseIn: CGRect(x: rect.minX + 17 - inset, y: rect.midY - hole / 2, width: hole, height: hole)))
    }
    func inset(by amount: CGFloat) -> KeyTagShape { var s = self; s.inset += amount; return s }
}

struct KeyTagRow: View {
    let login: Login
    let selected: Bool
    let reused: Bool

    var body: some View {
        let weak = Strength.isWeak(login.password)
        let (stamp, stampColor): (String, Color) = weak ? ("WEAK", Ink.pink) : reused ? ("REUSED", Ink.orange) : ("SAFE", Ink.forest)
        let fill = selected ? Ink.yellow : Ink.teal
        let tag = KeyTagShape()
        HStack(spacing: 12) {
            Spacer().frame(width: 30)
            Text((login.site.first.map(String.init) ?? "?").uppercased())
                .font(.display(20)).foregroundStyle(.white)
                .frame(width: 36, height: 36).background(Ink.ink, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(login.site.uppercased()).font(.display(19)).lineLimit(1)
                Text(login.username.isEmpty ? "no username" : login.username).font(.system(size: 12, weight: .medium)).opacity(0.75).lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(stamp).font(.display(13)).foregroundStyle(stampColor)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(stampColor, lineWidth: 2))
                .background(.white.opacity(0.85), in: .rect(cornerRadius: 3))
                .rotationEffect(.degrees(-8))
        }
        .foregroundStyle(Ink.ink)
        .padding(.vertical, 12).padding(.trailing, 14)
        .background(tag.fill(fill))
        .background(tag.fill(Ink.ink).offset(x: selected ? 5 : 3, y: selected ? 5 : 3))
        .overlay(tag.strokeBorder(Ink.ink, lineWidth: Ink.line))
        .overlay(alignment: .leading) {
            // the string through the hole
            Capsule().fill(Ink.ink).frame(width: 26, height: 3).rotationEffect(.degrees(-25)).offset(x: 4, y: -9)
        }
        .rotationEffect(.degrees(selected ? -1.5 : 0), anchor: .leading)
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: selected)
    }
}

// MARK: Codes — ticket stub with the live code and a draining strip

struct TicketShape: InsettableShape {
    var inset: CGFloat = 0
    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let n = 10 + inset
        return Path(roundedRect: r, cornerRadius: 4)
            .subtracting(Path(ellipseIn: CGRect(x: rect.minX - n, y: rect.midY - n, width: n * 2, height: n * 2)))
            .subtracting(Path(ellipseIn: CGRect(x: rect.maxX - n, y: rect.midY - n, width: n * 2, height: n * 2)))
    }
    func inset(by amount: CGFloat) -> TicketShape { var s = self; s.inset += amount; return s }
}

struct CodeTicket: View {
    let account: OTPAccount
    let date: Date
    let selected: Bool

    var body: some View {
        let code = TOTP.code(secret: account.secret, date: date, digits: account.digits, period: account.period)
        let left = account.period - Int(date.timeIntervalSince1970) % max(account.period, 1)
        let fill = selected ? Ink.yellow : Ink.violet
        let fg = onFill(fill)
        let ticket = TicketShape()
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text((account.issuer.isEmpty ? "Account" : account.issuer).uppercased()).font(.display(16)).lineLimit(1)
                Spacer()
                Text("\(left)s").font(.display(14)).foregroundStyle(left <= 5 ? Ink.pink : fg.opacity(0.8))
            }
            Text(code.map(spaced) ?? "––– –––").font(.system(size: 26, weight: .heavy, design: .monospaced)).contentTransition(.numericText())
            // perforation + draining strip
            Line().stroke(fg.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])).frame(height: 1)
            GeometryReader { g in
                Rectangle().fill(left <= 5 ? Ink.pink : (selected ? Ink.violet : Ink.yellow))
                    .frame(width: g.size.width * CGFloat(left) / CGFloat(max(account.period, 1)))
                    .animation(.linear(duration: 1), value: left)
            }
            .frame(height: 7).background(Ink.ink.opacity(0.35))
            Text(account.account).font(.system(size: 11, weight: .medium)).opacity(0.75).lineLimit(1)
        }
        .foregroundStyle(fg)
        .padding(.horizontal, 22).padding(.vertical, 12)
        .background(ticket.fill(fill))
        .background(ticket.fill(Ink.ink).offset(x: selected ? 5 : 3, y: selected ? 5 : 3))
        .overlay(ticket.strokeBorder(Ink.ink, lineWidth: Ink.line))
    }
}

struct Line: Shape {
    func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: r.minX, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
}

/// White halftone dots, the print texture on cards.
struct Dots: View {
    var body: some View {
        Canvas { ctx, size in
            var p = Path()
            for y in stride(from: 5.0, to: size.height, by: 9) {
                for x in stride(from: 5.0, to: size.width, by: 9) { p.addEllipse(in: CGRect(x: x - 1.6, y: y - 1.6, width: 3.2, height: 3.2)) }
            }
            ctx.fill(p, with: .color(.white.opacity(0.22)))
        }
    }
}
