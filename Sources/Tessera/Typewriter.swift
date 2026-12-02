import SwiftUI
import AppKit

// MARK: - Typewriter type

enum TypeFace {
    static func body(_ size: CGFloat) -> Font { .custom("AmericanTypewriter", size: size) }
    static func semibold(_ size: CGFloat) -> Font { .custom("AmericanTypewriter-Semibold", size: size) }
    static func bold(_ size: CGFloat) -> Font { .custom("AmericanTypewriter-Bold", size: size) }
    static func ns(_ size: CGFloat) -> NSFont {
        NSFont(name: "AmericanTypewriter", size: size) ?? .monospacedSystemFont(ofSize: size, weight: .regular)
    }
    static let ink = Color.dynamic(light: 0x2B2A33, dark: 0xEDE8DC)
    static let paper = Color.dynamic(light: 0xFFFCF4, dark: 0x25242C)
    static let rule = Color.dynamic(light: 0xA9CBEA, dark: 0x3A3D4E)
    static let red = Color(hex: 0xE0605A)
}

extension Color {
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { ap in
            let h = ap.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255, blue: CGFloat(h & 0xFF) / 255, alpha: 1)
        })
    }
}

// MARK: - Editor: an NSTextView where every typed letter strikes the page

/// Each typed character drops onto the page and inks in, like a typebar hitting paper.
/// Rules are drawn at the exact fixed line height, with a red margin line on the left.
final class TypewriterTextView: NSTextView {
    var lineStep: CGFloat = 30

    override func draw(_ dirtyRect: NSRect) {
        if let font {
            let o = textContainerOrigin
            NSColor.labelColor.withAlphaComponent(0.075).setFill()
            // Fixed line height puts the baseline at the bottom of each line fragment.
            var y = o.y + lineStep + font.descender + 4
            if dirtyRect.minY > y { y += floor((dirtyRect.minY - y) / lineStep) * lineStep }
            while y < dirtyRect.maxY {
                NSRect(x: dirtyRect.minX, y: y, width: dirtyRect.width, height: 1).fill()
                y += lineStep
            }
            NSColor.systemRed.withAlphaComponent(0.4).setFill()
            NSRect(x: o.x - 14, y: dirtyRect.minY, width: 1.2, height: dirtyRect.height).fill()
        }
        super.draw(dirtyRect)
    }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        super.insertText(string, replacementRange: replacementRange)
        let s = (string as? String) ?? (string as? NSAttributedString)?.string ?? ""
        guard s.count == 1, let ch = s.first, !ch.isWhitespace,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let len = (s as NSString).length
        strike(NSRange(location: selectedRange().location - len, length: len))
    }

    private func strike(_ range: NSRange) {
        guard let lm = layoutManager, let ts = textStorage, range.location >= 0, NSMaxRange(range) <= ts.length else { return }
        lm.ensureLayout(forCharacterRange: range)
        let g = lm.glyphIndexForCharacter(at: range.location)
        let frag = lm.lineFragmentRect(forGlyphAt: g, effectiveRange: nil)
        let loc = lm.location(forGlyphAt: g)
        let glyph = ts.attributedSubstring(from: range)
        let font = (glyph.attribute(.font, at: 0, effectiveRange: nil) as? NSFont) ?? TypeFace.ns(17)
        let o = textContainerOrigin
        let size = glyph.size()
        let landed = NSRect(x: o.x + frag.minX + loc.x, y: o.y + frag.minY + loc.y - font.ascender,
                            width: size.width + 2, height: font.ascender - font.descender + 2)

        let v = GlyphView(glyph)
        v.frame = landed.offsetBy(dx: 0, dy: -10)
        v.alphaValue = 0
        addSubview(v)
        lm.addTemporaryAttribute(.foregroundColor, value: NSColor.clear, forCharacterRange: range)
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.1
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            v.animator().frame = landed
            v.animator().alphaValue = 1
        }, completionHandler: { [weak self] in
            v.removeFromSuperview()
            guard let ts = self?.textStorage else { return }
            // Clear over the whole text: the struck range may have moved if the user kept editing.
            lm.removeTemporaryAttribute(.foregroundColor, forCharacterRange: NSRange(location: 0, length: ts.length))
        })
    }
}

private final class GlyphView: NSView {
    let glyph: NSAttributedString
    init(_ glyph: NSAttributedString) { self.glyph = glyph; super.init(frame: .zero) }
    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) { glyph.draw(at: .zero) }
}

struct TypewriterEditor: NSViewRepresentable {
    @Binding var text: String
    var fontSize: CGFloat = 17
    var lineHeight: CGFloat = 30
    var focusOnAppear = false

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder

        let tv = TypewriterTextView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        tv.minSize = .zero
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]
        tv.textContainer?.widthTracksTextView = true
        tv.drawsBackground = false
        tv.isRichText = false
        tv.allowsUndo = true
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.textContainerInset = NSSize(width: 30, height: 6)
        tv.insertionPointColor = NSColor(Route.notes.tint)
        tv.lineStep = lineHeight
        tv.typingAttributes = attributes
        tv.string = text
        tv.textStorage?.setAttributes(attributes, range: NSRange(location: 0, length: tv.textStorage?.length ?? 0))
        tv.delegate = context.coordinator
        scroll.documentView = tv
        if focusOnAppear { DispatchQueue.main.async { tv.window?.makeFirstResponder(tv) } }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let tv = scroll.documentView as? TypewriterTextView, tv.string != text else { return }
        tv.string = text
        tv.textStorage?.setAttributes(attributes, range: NSRange(location: 0, length: tv.textStorage?.length ?? 0))
    }

    private var attributes: [NSAttributedString.Key: Any] {
        let ps = NSMutableParagraphStyle()
        ps.minimumLineHeight = lineHeight
        ps.maximumLineHeight = lineHeight
        return [.font: TypeFace.ns(fontSize), .paragraphStyle: ps, .foregroundColor: NSColor.labelColor]
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: TypewriterEditor
        init(_ parent: TypewriterEditor) { self.parent = parent }
        func textDidChange(_ n: Notification) {
            guard let tv = n.object as? NSTextView else { return }
            parent.text = tv.string
        }
    }
}

// MARK: - Index card

/// Red rubber stamp: TODAY / YESTERDAY / DEC 02.
struct DateStamp: View {
    let date: Date
    var size: CGFloat = 9

    var body: some View {
        let cal = Calendar.current
        let text = cal.isDateInToday(date) ? "TODAY" : cal.isDateInYesterday(date) ? "YESTERDAY"
            : date.formatted(.dateTime.month(.abbreviated).day(.twoDigits)).uppercased()
        Text(text)
            .font(TypeFace.bold(size)).tracking(1)
            .foregroundStyle(TypeFace.red.opacity(0.85))
            .padding(.horizontal, size * 0.6).padding(.vertical, size * 0.25)
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(TypeFace.red.opacity(0.75), lineWidth: 1.2))
            .rotationEffect(.degrees(-7))
    }
}

/// Blue ruled lines at a fixed step, the first one under the first baseline.
struct RuledLines: View {
    var step: CGFloat
    var first: CGFloat
    var body: some View {
        Canvas { ctx, size in
            var y = first
            while y < size.height {
                ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.8)), with: .color(TypeFace.rule))
                y += step
            }
        }
    }
}

/// A 3×5 index card: typed title, red heading rule, blue lines, rubber date stamp.
struct IndexCard: View {
    let title: String
    let preview: String
    let date: Date?
    var scale: CGFloat = 1

    var body: some View {
        let step = 19 * scale
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                Text(title.isEmpty ? "Untitled" : title)
                    .font(TypeFace.semibold(16 * scale)).foregroundStyle(TypeFace.ink).lineLimit(1)
                Spacer(minLength: 4)
                if let date { DateStamp(date: date, size: 8 * scale) }
            }
            .padding(.horizontal, 14 * scale).padding(.top, 12 * scale).padding(.bottom, 7 * scale)
            Rectangle().fill(TypeFace.red.opacity(0.6)).frame(height: 1.2)
            Text(preview.isEmpty ? " " : preview)
                .font(TypeFace.body(12 * scale)).foregroundStyle(TypeFace.ink.opacity(0.72))
                .lineSpacing(step - 14.5 * scale)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, 14 * scale).padding(.top, 4 * scale)
                .background(alignment: .top) { RuledLines(step: step, first: 4 * scale + step - 2 * scale) }
                .clipped()
        }
        .background(TypeFace.paper)
        .clipShape(RoundedRectangle(cornerRadius: 4 * scale, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 8 * scale, x: 1, y: 5 * scale)
    }
}
