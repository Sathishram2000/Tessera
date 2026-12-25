import SwiftUI

/// What the line chart plots, and the point its pill highlights.
struct ChartData: Hashable {
    let values: [Double]
    let marked: Int
    let top: [String], bottom: [String]   // small label, big label

    /// How many of these dates fall on each of the last 14 days; nil when none do.
    static func activity(_ dates: [Date], of noun: String = "change", now: Date = .now) -> ChartData? {
        let cal = Calendar.current, today = cal.startOfDay(for: now)
        let days = (-13...1).map { cal.date(byAdding: .day, value: $0, to: today)! }   // calendar days, so a clock change can't shift them
        let counts = zip(days, days.dropFirst()).map { a, b in dates.filter { $0 >= a && $0 < b }.count }
        // the latest of equals
        guard let best = counts.indices.max(by: { (counts[$0], $0) < (counts[$1], $1) }), counts[best] > 0 else { return nil }
        let day = best == 13 ? "today" : days[best].formatted(.dateTime.day().month(.abbreviated))
        return ChartData(values: counts.map(Double.init), marked: best,
                         top: ["Busiest day · \(day)", "\(counts[best]) \(noun)\(counts[best] == 1 ? "" : "s")"], bottom: ["Last 14 days", "\(counts.reduce(0, +)) in all"])
    }

    /// Strength of every key, oldest first, marking the weakest; needs two to draw a line.
    static func strength(_ logins: [Login]) -> ChartData? {
        guard logins.count > 1 else { return nil }
        let sorted = logins.sorted { $0.updated < $1.updated }, scores = sorted.map { Strength.score($0.password) }
        let weakest = scores.indices.min { scores[$0] < scores[$1] }!
        return ChartData(values: scores.map(Double.init), marked: weakest,
                         top: ["Weakest · \(sorted[weakest].site)", StrengthMeter.names[scores[weakest]]], bottom: ["Average", "\(scores.reduce(0, +) * 25 / scores.count)%"])
    }
}

/// The pill drops down, the line draws itself, then the dots and labels pop in.
struct LineChart: View {
    let data: ChartData
    @State private var on = false

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, n = data.values.count
            let base = h - 58, peak = max(data.values.max() ?? 1, 1)
            let pts = data.values.enumerated().map { CGPoint(x: w * (0.14 + Double($0.offset) / Double(n - 1) * 0.72), y: base - $0.element / peak * (base - 46)) }
            let mark = pts[data.marked], low = CGPoint(x: mark.x, y: h - 26)
            let right = mark.x < w * 0.55   // labels go on whichever side has room
            ZStack(alignment: .topLeading) {
                Capsule(style: .circular).fill(DS.surface).frame(width: 56, height: h).offset(x: mark.x - 28)
                    .scaleEffect(y: on ? 1 : 0, anchor: .top).animation(.ease(0.7, delay: 0.5), value: on)
                Path { $0.move(to: CGPoint(x: 0, y: base)); $0.addLine(to: CGPoint(x: w, y: base)) }
                    .stroke(DS.muted.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                Curve(points: pts, floor: h * 0.94)
                    .fill(LinearGradient(colors: [DS.blue.opacity(0.28), DS.blue.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .opacity(on ? 1 : 0).animation(.easeOut(duration: 0.8).delay(1), value: on)
                Curve(points: pts).trim(to: on ? 1 : 0)
                    .stroke(DS.blue, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .animation(.easeInOut(duration: 1.4).delay(0.3), value: on)
                dot(mark, 20, hollow: true, 1.2, right); dot(low, 14, hollow: false, 1.35, right)
                label(data.top, mark, w, right, 1.3, 12); label(data.bottom, low, w, right, 1.45, -12)
            }
        }
        .onAppear { on = true }
        .accessibilityElement().accessibilityLabel((data.top + data.bottom).joined(separator: ", "))
    }

    private func dot(_ p: CGPoint, _ size: CGFloat, hollow: Bool, _ delay: Double, _ right: Bool) -> some View {
        ZStack {
            Rectangle().fill(DS.text).frame(width: 26, height: 2).offset(x: right ? 22 : -22)
            Circle().fill(DS.text).overlay { if hollow { Circle().fill(DS.background).padding(4) } }.frame(width: size, height: size)
        }
        .scaleEffect(on ? 1 : 0).animation(.interpolatingSpring(stiffness: 400, damping: 15).delay(delay), value: on)
        .position(p)
    }

    private func label(_ text: [String], _ p: CGPoint, _ w: CGFloat, _ right: Bool, _ delay: Double, _ from: CGFloat) -> some View {
        VStack(alignment: right ? .leading : .trailing, spacing: 0) {
            Text(text[0]).font(.ds(12, .medium)).foregroundStyle(DS.muted)
            Text(text[1]).font(.ds(18, .semibold))
        }
        .lineLimit(1)
        .background(DS.background.opacity(0.85).padding(-3).blur(radius: 5))   // keeps the words readable over the line
        .frame(width: max(0, (right ? w - p.x : p.x) - 42), alignment: right ? .leading : .trailing)
        .position(x: right ? (p.x + 40 + w) / 2 : (p.x - 40) / 2, y: p.y)
        .enter(delay, 0.5, x: from, y: 0)
    }

    private struct Curve: Shape {
        let points: [CGPoint]
        var floor: CGFloat?
        func path(in r: CGRect) -> Path {
            Path { p in
                p.move(to: CGPoint(x: 0, y: points[0].y)); p.addLine(to: points[0])
                for (a, b) in zip(points, points.dropFirst()) {
                    let dx = (b.x - a.x) / 2
                    p.addCurve(to: b, control1: CGPoint(x: a.x + dx, y: a.y), control2: CGPoint(x: b.x - dx, y: b.y))
                }
                p.addLine(to: CGPoint(x: r.maxX, y: points.last!.y))
                if let floor { p.addLine(to: CGPoint(x: r.maxX, y: floor)); p.addLine(to: CGPoint(x: 0, y: floor)); p.closeSubpath() }
            }
        }
    }
}
