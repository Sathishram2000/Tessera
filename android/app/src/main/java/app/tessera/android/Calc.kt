package app.tessera.android

/** Notes calculator: type `12*3+4=` and the answer appears after the `=`. */
object Calc {
    private const val MATH = "0123456789.,+-*/×÷%() "

    /** If [text][at] is a just-typed "=" ending a line of arithmetic, returns the new text and where the caret goes. */
    fun afterEquals(text: String, at: Int): Pair<String, Int>? {
        if (at !in text.indices || text[at] != '=') return null
        if (text.substring(at + 1).substringBefore('\n').isNotBlank()) return null   // only at a line's end
        var start = at
        while (start > 0 && text[start - 1] in MATH) start--   // the arithmetic run right before "=", e.g. "rent: 1200+300"
        val v = eval(text.substring(start, at)) ?: return null
        val ans = " " + format(v)
        return text.substring(0, at + 1) + ans + text.substring(at + 1) to at + 1 + ans.length
    }

    /** + − × ÷ with precedence, brackets, unary minus and `%` (as /100). Needs at least one operator. */
    fun eval(src: String): Double? {
        val s = src.replace(",", "").filter { !it.isWhitespace() }
        if (s.none { it.isDigit() } || s.drop(1).none { it in "+-*/×÷%" }) return null
        var i = 0
        fun number(): Double? {
            val st = i
            while (i < s.length && (s[i].isDigit() || s[i] == '.')) i++
            return if (i > st) s.substring(st, i).toDoubleOrNull() else null
        }
        lateinit var expr: () -> Double?
        fun factor(): Double? {
            if (i >= s.length) return null
            if (s[i] == '-') { i++; return factor()?.let { -it } }
            if (s[i] == '+') { i++; return factor() }
            var v = if (s[i] == '(') {
                i++
                val e = expr() ?: return null
                if (i >= s.length || s[i] != ')') return null
                i++; e
            } else number() ?: return null
            if (i < s.length && s[i] == '%') { i++; v /= 100 }
            return v
        }
        fun term(): Double? {
            var v = factor() ?: return null
            while (i < s.length && s[i] in "*/×÷") {
                val op = s[i++]
                val r = factor() ?: return null
                if (op == '/' || op == '÷') { if (r == 0.0) return null; v /= r } else v *= r
            }
            return v
        }
        expr = {
            var v = term()
            while (v != null && i < s.length && (s[i] == '+' || s[i] == '-')) {
                val op = s[i++]
                val r = term()
                v = if (r == null) null else if (op == '+') v + r else v - r
            }
            v
        }
        val v = expr() ?: return null
        return if (i == s.length && v.isFinite()) v else null
    }

    fun format(v: Double): String =
        if (v == Math.rint(v) && Math.abs(v) < 1e15) v.toLong().toString()
        else String.format(java.util.Locale.US, "%.10f", v).trimEnd('0')
}
