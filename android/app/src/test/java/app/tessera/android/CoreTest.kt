package app.tessera.android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class CoreTest {
    @Test fun framesRoundTrip() {
        val v = Vault(notes = listOf(Note(title = "Sync ✓", body = "long note ".repeat(300))), otps = listOf(OTPAccount(issuer = "GitHub", secret = "JBSWY3DPEHPK3PXP")))
        val code = Sync.newCode()
        val frames = Sync.frames(v, code)
        assertTrue(frames.isNotEmpty() && frames.all { it.startsWith("TSR1:") })
        val a = Sync.Assembler(); frames.reversed().forEach { a.add(it) }
        assertTrue(a.complete)
        val back = Sync.open(a.blob(), code.lowercase())
        assertEquals("Sync ✓", back.notes.first().title)
        assertEquals("JBSWY3DPEHPK3PXP", back.otps.first().secret)
    }

    @Test fun parsesOtpauth() {
        val a = TOTP.parse("otpauth://totp/GitHub:me%40mail.com?secret=JBSWY3DPEHPK3PXP&issuer=GitHub")!!
        assertEquals("GitHub", a.issuer); assertEquals("me@mail.com", a.account)
        assertEquals("Acme Co", TOTP.parse("otpauth://totp/Acme Co:sam?secret=JBSWY3DPEHPK3PXP")!!.issuer)
        assertNull(TOTP.parse("https://example.com"))
        // a scanned QR can hold anything: never crash, never save an account whose codes would be wrong
        val ok = "otpauth://totp/A:b?secret=JBSWY3DPEHPK3PXP"
        for (bad in listOf("&issuer=%zz", "&digits=0", "&digits=99", "&digits=x", "&period=0", "&algorithm=SHA256")) assertNull(bad, TOTP.parse(ok + bad))
        assertEquals(8, TOTP.parse("$ok&algorithm=SHA1&digits=8&period=60")!!.digits)
    }
}
