package app.tessera.android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ChartTest {
    private val now = 1_750_000_000_000L
    private val day = 86_400_000.0

    @Test fun activityCountsPerDayAndMarksTheBusiest() {
        val c = activityChart(listOf(now.toDouble(), now - 3 * day, now - 3 * day, now - 40 * day), now)!!
        assertEquals(14, c.values.size)
        assertEquals(1f, c.values[13]); assertEquals(2f, c.values[10]); assertEquals(10, c.marked)
        assertEquals("3 in all", c.bottom.second)   // the 40-day-old one is out of range
    }

    @Test fun nothingToDrawMeansNoChart() {
        assertNull(activityChart(emptyList(), now)); assertNull(activityChart(listOf(now - 40 * day), now))
        assertNull(strengthChart(listOf(Login(site = "a", password = "x"))))
    }

    @Test fun strengthMarksTheWeakest() {
        val c = strengthChart(listOf(Login(site = "good", password = "v9#Kq2!mZx7Lw@4p", updated = 1.0), Login(site = "bad", password = "abc", updated = 2.0)))!!
        assertEquals(1, c.marked); assertEquals("Weakest · bad", c.top.first)
    }
}
