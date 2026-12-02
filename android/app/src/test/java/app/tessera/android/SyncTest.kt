package app.tessera.android

import com.google.zxing.BinaryBitmap
import com.google.zxing.MultiFormatReader
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.common.HybridBinarizer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Decodes a vault the Mac app encrypted (`Tessera --sync-vector`), including reading its QR image. */
class SyncTest {
    private val lines = javaClass.getResource("/sync-vector.txt")!!.readText().trim().lines()
    private val code = lines[0]
    private val frames = lines.drop(1)

    @Test fun qrImageFromMacDecodesToFirstFrame() {
        // P5 greyscale image the Mac rendered from the exact QR it shows on screen
        val bytes = javaClass.getResource("/sync-vector.pgm")!!.readBytes()
        val header = String(bytes, 0, 32, Charsets.US_ASCII).split(Regex("\\s+"))
        val side = header[1].toInt()
        val pixels = bytes.copyOfRange(bytes.size - side * side, bytes.size)
        val text = MultiFormatReader().decode(BinaryBitmap(HybridBinarizer(PlanarYUVLuminanceSource(pixels, side, side, 0, 0, side, side, false)))).text
        assertEquals(frames[0], text)
    }

    @Test fun framesInAnyOrderOpenWithCode() {
        val a = Sync.Assembler()
        frames.reversed().forEach { assertTrue(a.add(it)) }
        assertTrue(a.complete)
        val v = Sync.open(a.blob(), "k7qf-m2xr")
        assertEquals("Groceries", v.notes.single().title)
        assertEquals("Milk, eggs ✓\nBread", v.notes.single().body)
        assertEquals(1_700_000_000_000.0, v.notes.single().updated, 1.0)
        assertEquals("4242", v.cards.single().last4)
        assertEquals("VISA", v.cards.single().brand)
        assertEquals("Tr0ub4dor&3", v.logins.single().password)
        assertEquals("JBSWY3DPEHPK3PXP", v.otps.single().secret)
        assertEquals(30, v.otps.single().period)
    }

    @Test(expected = Sync.WrongCode::class) fun wrongCodeIsRejected() {
        val a = Sync.Assembler(); frames.forEach { a.add(it) }
        Sync.open(a.blob(), "AAAA2222")
    }

    @Test fun otherQrCodesAreIgnored() {
        val a = Sync.Assembler()
        assertTrue(!a.add("https://example.com"))
        assertTrue(!a.add("TSR1:abc:x:2:zz"))
    }

    @Test fun totpMatchesRfc6238() {
        val rfc = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"
        assertEquals("94287082", TOTP.code(rfc, 59_000, 8))
        assertEquals("07081804", TOTP.code(rfc, 1_111_111_109_000, 8))
        assertEquals(null, TOTP.code("not base32!"))
    }

    @Test fun strengthMatchesMac() {
        assertTrue(Strength.isWeak("password"))
        assertTrue(!Strength.isWeak("Tr0ub4dor&3-horse-staple"))
        assertEquals("Instantly", Strength.crackTime("abc"))
        assertEquals("Millennia+", Strength.crackTime("Xk9#mP2\$vL8q!Rt4zQ"))
    }
}
