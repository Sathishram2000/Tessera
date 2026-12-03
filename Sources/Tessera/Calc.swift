import Foundation

/// Notes calculator: type `12*3+4=` and the answer appears after the `=`.
enum Calc {
    private static let mathChars = Set("0123456789.,+-*/×÷%() ")

    /// If the character at `at` is a just-typed "=" ending a line of arithmetic, returns the text with the answer inserted.
    static func afterEquals(_ text: String, at: Int) -> String? {
        let ch = Array(text)
        guard ch.indices.contains(at), ch[at] == "=" else { return nil }
        if ch[(at + 1)...].prefix(while: { $0 != "\n" }).contains(where: { !$0.isWhitespace }) { return nil }   // only at a line's end
        var start = at
        while start > 0, mathChars.contains(ch[start - 1]) { start -= 1 }   // the arithmetic run right before "=", e.g. "rent: 1200+300"
        guard let v = eval(String(ch[start..<at])) else { return nil }
        return String(ch[...at]) + " " + format(v) + String(ch[(at + 1)...])
    }

    /// Evaluates + − × ÷ with precedence, brackets, unary minus and `%` (as /100). Needs at least one operator.
    static func eval(_ src: String) -> Double? {
        let s = Array(src.replacingOccurrences(of: ",", with: "").filter { !$0.isWhitespace })
        guard s.contains(where: \.isNumber), s.dropFirst().contains(where: { "+-*/×÷%".contains($0) }) else { return nil }
        var i = 0
        func number() -> Double? {
            let st = i
            while i < s.count, s[i].isNumber || s[i] == "." { i += 1 }
            return i > st ? Double(String(s[st..<i])) : nil
        }
        func factor() -> Double? {
            guard i < s.count else { return nil }
            if s[i] == "-" { i += 1; return factor().map { -$0 } }
            if s[i] == "+" { i += 1; return factor() }
            var v: Double
            if s[i] == "(" {
                i += 1
                guard let e = expr(), i < s.count, s[i] == ")" else { return nil }
                i += 1; v = e
            } else {
                guard let n = number() else { return nil }
                v = n
            }
            if i < s.count, s[i] == "%" { i += 1; v /= 100 }
            return v
        }
        func term() -> Double? {
            guard var v = factor() else { return nil }
            while i < s.count, "*/×÷".contains(s[i]) {
                let op = s[i]; i += 1
                guard let r = factor() else { return nil }
                if op == "/" || op == "÷" { guard r != 0 else { return nil }; v /= r } else { v *= r }
            }
            return v
        }
        func expr() -> Double? {
            guard var v = term() else { return nil }
            while i < s.count, s[i] == "+" || s[i] == "-" {
                let op = s[i]; i += 1
                guard let r = term() else { return nil }
                v = op == "+" ? v + r : v - r
            }
            return v
        }
        guard let v = expr(), i == s.count, v.isFinite else { return nil }
        return v
    }

    static func format(_ v: Double) -> String {
        if v == v.rounded(), abs(v) < 1e15 { return String(Int64(v)) }
        var t = String(format: "%.10f", v)
        while t.hasSuffix("0") { t.removeLast() }
        return t
    }
}
