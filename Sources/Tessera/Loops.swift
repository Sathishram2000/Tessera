import SwiftUI
import AppKit

// The endless loops run in Core Animation: the system's compositor plays them, so an idle window costs the app
// next to nothing. The same loops in SwiftUI kept a whole CPU core busy.

/// Holds layers that move by themselves. Clicks pass straight through.
final class LoopView: NSView {
    var place: (CGRect) -> Void = { _ in }
    var start: () -> Void = {}

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        place(bounds)
        CATransaction.commit()
        restart()
    }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); restart() }
    func restart() { if window != nil, bounds.width > 0 { start() } }
}

private func loop(_ path: String, _ from: Any, _ to: Any, _ seconds: Double, back: Bool = true) -> CABasicAnimation {
    let a = CABasicAnimation(keyPath: path)
    a.fromValue = from; a.toValue = to; a.duration = seconds
    a.autoreverses = back; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
    a.timingFunction = CAMediaTimingFunction(name: back ? .easeInEaseOut : .easeOut)
    return a
}

struct StarLayer: NSViewRepresentable {
    @Environment(\.accessibilityReduceMotion) private var still

    func makeNSView(context: Context) -> LoopView {
        let v = LoopView(), star = CAShapeLayer(), still = still
        star.fillColor = NSColor(white: 0.9, alpha: 1).cgColor
        v.layer?.addSublayer(star)
        v.place = { b in
            star.bounds = CGRect(origin: .zero, size: b.size)
            star.position = CGPoint(x: b.midX, y: b.midY)
            // four points joined by curves that bend towards the middle
            let p = CGMutablePath(), w = b.width, c = w / 2, n = w * 0.05
            let tips = [CGPoint(x: c, y: 0), CGPoint(x: w, y: c), CGPoint(x: c, y: w), CGPoint(x: 0, y: c)]
            p.move(to: tips[0])
            for i in 0..<4 {
                let a = tips[i], z = tips[(i + 1) % 4], mid = CGPoint(x: c + (a.x + z.x - w) * n / w, y: c + (a.y + z.y - w) * n / w)
                p.addCurve(to: z, control1: CGPoint(x: a.x + (mid.x - a.x) * 0.55, y: a.y + (mid.y - a.y) * 0.55),
                           control2: CGPoint(x: z.x + (mid.x - z.x) * 0.55, y: z.y + (mid.y - z.y) * 0.55))
            }
            star.path = p
        }
        v.start = {
            guard !still else { return }
            star.add(loop("transform.rotation.z", 0, -Double.pi / 2, 2), forKey: "turn")
            star.add(loop("transform.scale", 1, 1.2, 2), forKey: "grow")
        }
        return v
    }
    func updateNSView(_ v: LoopView, context: Context) {}
}

struct PulseLayer: NSViewRepresentable {
    let color: Color
    let reach: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still

    func makeNSView(context: Context) -> LoopView {
        let v = LoopView(), ring = CALayer(), still = still, reach = reach
        ring.opacity = 0
        v.layer?.addSublayer(ring)
        v.place = { b in ring.frame = b; ring.cornerRadius = b.width / 2 }
        v.start = { [weak v] in
            guard !still, let v else { return }
            ring.add(loop("transform.scale", 1 - 2 * reach / v.bounds.width, 1, 2, back: false), forKey: "spread")
            ring.add(loop("opacity", 0.45, 0, 2, back: false), forKey: "fade")
        }
        return v
    }
    func updateNSView(_ v: LoopView, context: Context) { v.layer?.sublayers?.first?.backgroundColor = NSColor(color).cgColor }
}

/// A dark icon that keeps nudging sideways, like Bill Lense's send icon.
struct NudgeGlyph: NSViewRepresentable {
    let name: String
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still

    func makeNSView(context: Context) -> LoopView {
        let v = LoopView(), icon = CALayer(), still = still
        v.layer?.addSublayer(icon)
        v.place = { icon.frame = $0 }
        v.start = { if !still { icon.add(loop("transform.translation.x", 0, 3, 0.6), forKey: "nudge") } }
        return v
    }
    func updateNSView(_ v: LoopView, context: Context) {
        let image = Glyph.image(name, size)
        v.layer?.sublayers?.first?.contents = image?.layerContents(forContentsScale: image?.recommendedLayerContentsScale(2) ?? 2)
    }
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: LoopView, context: Context) -> CGSize? { CGSize(width: size, height: size) }
}

/// Two soft glows drifting over a card.
struct SilkLayer: NSViewRepresentable {
    @Environment(\.accessibilityReduceMotion) private var still

    func makeNSView(context: Context) -> LoopView {
        let v = LoopView(), sheet = CALayer(), still = still
        v.layer?.masksToBounds = true
        v.layer?.addSublayer(sheet)
        let glows: [(x: CGFloat, y: CGFloat, rx: CGFloat, ry: CGFloat, alpha: CGFloat)] = [(0.4, 0.7, 0.6, 0.3, 0.28), (0.6, 0.45, 0.5, 0.2, 0.12)]
        for g in glows {
            let l = CAGradientLayer()
            l.type = .radial
            l.colors = [NSColor(white: 1, alpha: g.alpha).cgColor, NSColor(white: 1, alpha: 0).cgColor]
            l.startPoint = CGPoint(x: 0.5, y: 0.5); l.endPoint = CGPoint(x: 1, y: 1)
            sheet.addSublayer(l)
        }
        v.place = { b in
            let w = b.width * 1.8, h = b.height * 1.8
            sheet.transform = CATransform3DIdentity
            sheet.bounds = CGRect(x: 0, y: 0, width: w, height: h)
            sheet.position = CGPoint(x: b.midX, y: b.midY)
            sheet.transform = CATransform3DMakeRotation(12 * .pi / 180, 0, 0, 1)
            for (l, g) in zip(sheet.sublayers ?? [], glows) {
                l.bounds = CGRect(x: 0, y: 0, width: w * g.rx * 1.4, height: h * g.ry * 1.4)
                l.position = CGPoint(x: w * g.x, y: h * g.y)
            }
        }
        v.start = { [weak v] in
            guard !still, let b = v?.bounds else { return }
            sheet.add(loop("transform.rotation.z", 12 * Double.pi / 180, 4 * Double.pi / 180, 9), forKey: "turn")
            sheet.add(loop("position", CGPoint(x: b.midX, y: b.midY), CGPoint(x: b.midX + b.width * 0.108, y: b.midY - b.height * 0.072), 9), forKey: "drift")
        }
        return v
    }
    func updateNSView(_ v: LoopView, context: Context) {}
}

/// The arc of a countdown: drains smoothly until the code changes.
struct CountdownArc: NSViewRepresentable {
    let left: Int
    let period: Int
    let color: Color
    let width: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still

    final class Last { var left = -1 }
    func makeCoordinator() -> Last { Last() }

    func makeNSView(context: Context) -> LoopView {
        let v = LoopView(), arc = CAShapeLayer(), width = width
        arc.fillColor = nil; arc.lineWidth = width; arc.lineCap = .round
        v.layer?.addSublayer(arc)
        v.place = { b in
            arc.frame = b
            let p = CGMutablePath()
            p.addArc(center: CGPoint(x: b.midX, y: b.midY), radius: b.width / 2 - width / 2, startAngle: .pi / 2, endAngle: -1.5 * .pi, clockwise: true)
            arc.path = p
        }
        return v
    }
    func updateNSView(_ v: LoopView, context: Context) {
        guard let arc = v.layer?.sublayers?.first as? CAShapeLayer else { return }
        let total = Double(max(period, 1)), seconds = left, still = still
        arc.strokeColor = NSColor(color).cgColor
        CATransaction.begin(); CATransaction.setDisableActions(true)
        arc.strokeEnd = Double(left) / total
        CATransaction.commit()
        let last = context.coordinator.left
        context.coordinator.left = left
        v.start = {
            guard !still else { return }
            let a = CABasicAnimation(keyPath: "strokeEnd")
            a.fromValue = Double(seconds) / total; a.toValue = 0; a.duration = Double(seconds)
            arc.add(a, forKey: "drain")
        }
        // one animation covers the whole period; begin again only when the clock jumped (a new code, sleep)
        if left != last && left != last - 1 { v.restart() }
    }
}
