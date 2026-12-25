import SwiftUI

struct Clip: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var date = Date()
    var pinned = false
    var app: String?  // bundle id of the app it was copied from
}

// MARK: - What kind of thing was copied

extension Clip {
    enum Kind { case link, color, code, number, text }

    var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var preview: String {
        trimmed.split(whereSeparator: \.isNewline).prefix(3).map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ⏎ ")
    }

    var kind: Kind {
        let t = trimmed
        if t.range(of: #"^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$"#, options: .regularExpression) != nil { return .color }
        if !t.contains(where: \.isWhitespace), let u = URL(string: t), let s = u.scheme, ["http", "https"].contains(s), u.host != nil { return .link }
        if Double(t.replacingOccurrences(of: ",", with: "")) != nil { return .number }
        let codeHints = ["{", "};", "=>", "->", "func ", "def ", "const ", "import ", "</", "()"]
        if codeHints.contains(where: t.contains), t.contains(where: \.isNewline) || t.hasSuffix(";") || t.hasSuffix("}") { return .code }
        return .text
    }

    var age: String {
        date.timeIntervalSinceNow > -5 ? "Just now" : date.formatted(.relative(presentation: .numeric, unitsStyle: .abbreviated))
    }

    var sizeLabel: String {
        let lines = trimmed.split(whereSeparator: \.isNewline).count
        return lines > 1 ? "\(lines) lines" : "\(text.count) chars"
    }
}

extension Clip.Kind {
    var symbol: String {
        switch self {
        case .link: "link"
        case .color: "paintpalette"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .number: "number"
        case .text: "text.alignleft"
        }
    }
    var tint: Color {
        switch self {
        case .link: DS.blue
        case .color: .pink
        case .code: .purple
        case .number: .orange
        case .text: DS.ink
        }
    }
}

extension Color {
    /// "#RGB", "#RRGGBB" or "#RRGGBBAA".
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        guard s.count == 6 || s.count == 8, let v = UInt64(s, radix: 16) else { return nil }
        let rgb = s.count == 8 ? v >> 8 : v
        let a = s.count == 8 ? Double(v & 0xFF) / 255 : 1
        self.init(.sRGB, red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255,
                  blue: Double(rgb & 0xFF) / 255, opacity: a)
    }
}
