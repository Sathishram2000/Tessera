package app.tessera.android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CardReaderTest {
    private fun hex(s: String) = s.replace(" ", "").chunked(2).map { it.toInt(16).toByte() }.toByteArray()

    @Test fun readsTrack2FromGpoTemplate() {
        // 77 { 82 AIP, 57 Track2 = 4111111111111111 D 2912 201 ... F }
        val gpo = hex("77 16 82 02 20 00 57 10 41 11 11 11 11 11 11 11 D2 91 22 01 00 00 00 0F")
        val r = CardReader.extract(Tlv.parse(gpo))!!
        assertEquals("4111111111111111", r.number)
        assertEquals("12/29", r.expiry)
    }

    @Test fun readsPanAndExpiryFromRecord() {
        // 70 { 5A PAN (odd length, F-padded), 5F24 expiry YYMMDD, 5F20 name }
        val rec = hex("70 1D 5A 08 60 81 23 45 67 89 01 2F 5F 24 03 27 08 31 5F 20 0A 53 41 4D 50 4C 45 2F 55 53 52")
        val r = CardReader.extract(Tlv.parse(rec))!!
        assertEquals("608123456789012", r.number)
        assertEquals("08/27", r.expiry)
        assertEquals("SAMPLE USR", r.holder)
    }

    @Test fun nothingUsefulGivesNull() {
        assertNull(CardReader.extract(Tlv.parse(hex("6F 05 84 03 A0 00 00"))))
    }

    @Test fun pdolIsFilledToRequestedLengths() {
        // 9F66 (4) 9F02 (6) 9F37 (4) 5F2A (2)
        val d = CardReader.pdolData(hex("9F 66 04 9F 02 06 9F 37 04 5F 2A 02"))
        assertEquals(16, d.size)
        assertEquals(0x36, d[0].toInt())
        assertEquals(0x03, d[14].toInt()); assertEquals(0x56, d[15].toInt())
    }
}
