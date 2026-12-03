package app.tessera.android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CalcTest {
    @Test fun answers() {
        assertEquals("1+1= 2" to 6, Calc.afterEquals("1+1=", 3))
        assertEquals("rent: 1,200 + 300*2= 1800\nnext", Calc.afterEquals("rent: 1,200 + 300*2=\nnext", 19)?.first)
        assertEquals("(2+3)×4 - 10% = 19.9", Calc.afterEquals("(2+3)×4 - 10% =", 14)?.first)
        assertEquals("7/2= 3.5", Calc.afterEquals("7/2=", 3)?.first)
    }
    @Test fun ignoresNonMath() {
        assertNull(Calc.afterEquals("a = b", 2))
        assertNull(Calc.afterEquals("42=", 2))
        assertNull(Calc.afterEquals("1/0=", 3))
        assertNull(Calc.afterEquals("1+1=x", 3))
    }
}
