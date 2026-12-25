import SwiftUI

// Bill Lense's motion: one ease-out curve, springs for presses and dialogs, and a few slow endless loops (Loops.swift).

extension Animation {
    /// cubic-bezier(.22, 1, .36, 1), the curve behind every entrance and page slide.
    static func ease(_ seconds: Double, delay: Double = 0) -> Animation { .timingCurve(0.22, 1, 0.36, 1, duration: seconds).delay(delay) }
}

/// Animates in once: fades while sliding from (x, y) and growing from `scale`.
private struct Enter: ViewModifier {
    let delay: Double, seconds: Double, x: CGFloat, y: CGFloat, scale: CGFloat, animation: Animation?
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(shown ? 1 : scale)
            .opacity(shown ? 1 : 0)
            .offset(x: shown ? 0 : x, y: shown ? 0 : y)
            .onAppear { withAnimation(animation?.delay(delay) ?? .ease(seconds, delay: delay)) { shown = true } }
    }
}

extension View {
    func enter(_ delay: Double = 0, _ seconds: Double = 0.6, x: CGFloat = 0, y: CGFloat = 24, scale: CGFloat = 1) -> some View {
        modifier(Enter(delay: delay, seconds: seconds, x: x, y: y, scale: scale, animation: nil))
    }
    /// Staggered list entrance; `order` past the fifth no longer adds delay.
    func rise(_ order: Int) -> some View { enter(Double(min(order, 5)) * 0.06) }
    /// Pops in from half size, overshooting.
    func pop(_ delay: Double = 0, scale: CGFloat = 0.5) -> some View {
        modifier(Enter(delay: delay, seconds: 0, x: 0, y: 0, scale: scale, animation: .interpolatingSpring(stiffness: 300, damping: 18)))
    }
    /// Rings spreading out from a circle.
    func pulse(_ color: Color = DS.lime, reach: CGFloat = 12) -> some View {
        background { PulseLayer(color: color, reach: reach).padding(-reach).allowsHitTesting(false).accessibilityHidden(true) }
    }
}

/// The four-point star that keeps turning.
struct Star: View {
    var size: CGFloat
    var body: some View {
        StarLayer().frame(width: size, height: size).allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Number that counts up from 0.
struct CountUp: View {
    let value: Int
    let format: (Int) -> String
    @State private var shown = 0.0
    init(_ value: Int, format: @escaping (Int) -> String) { self.value = value; self.format = format }

    var body: some View {
        Counting(n: shown, format: format)
            .onAppear { withAnimation(.ease(1.4, delay: 0.2)) { shown = Double(value) } }
            .onChange(of: value) { _, v in withAnimation(.ease(0.6)) { shown = Double(v) } }
            .accessibilityElement().accessibilityLabel(format(value))
    }

    private struct Counting: View, Animatable {
        var n: Double
        let format: (Int) -> String
        var animatableData: Double { get { n } set { n = newValue } }
        var body: some View { Text(format(Int(n.rounded()))).monospacedDigit() }
    }
}

// MARK: - Page slides

/// The new page slides in over the old one, which shifts 30% and dims; going back plays it in reverse.
struct PageSlide: ViewModifier {
    /// Set just before navigating. Read while the transition runs, because a leaving view can no longer be updated.
    static var forward = true
    enum Role { case entering, leaving }
    let role: Role
    let active: Bool

    func body(content: Content) -> some View {
        let beneath = (role == .entering) != Self.forward
        content
            .opacity(active && beneath ? 0.4 : 1)
            .modifier(Shift(fraction: !active ? 0 : beneath ? -0.3 : 1))
    }

    private struct Shift: GeometryEffect {
        var fraction: CGFloat
        var animatableData: CGFloat { get { fraction } set { fraction = newValue } }
        func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: size.width * fraction, y: 0)) }
    }
}

extension AnyTransition {
    static var page: AnyTransition {
        .asymmetric(insertion: .modifier(active: PageSlide(role: .entering, active: true), identity: PageSlide(role: .entering, active: false)),
                    removal: .modifier(active: PageSlide(role: .leaving, active: true), identity: PageSlide(role: .leaving, active: false)))
    }
}

// MARK: - Silk: light drifting over a card, and a fading corner of pixels

struct Silk: View {
    var base: Color = DS.silk

    var body: some View {
        base
            .overlay {
                SilkLayer()
            }
            .overlay {
                Canvas { ctx, size in
                    let cell = 11.0, shades = [[0.05, 0.20], [0.14, 0]]
                    for col in 0..<11 { for row in 0..<9 {
                        let fade = min(max((Double(10 - col) / 10 + Double(8 - row) / 8) / 2 - 0.3, 0) / 0.5, 1)
                        let a = shades[col % 2][row % 2] * fade
                        guard a > 0 else { continue }
                        ctx.fill(Path(CGRect(x: size.width - Double(col + 1) * cell, y: size.height - Double(row + 1) * cell, width: cell, height: cell)), with: .color(.white.opacity(a)))
                    } }
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}
