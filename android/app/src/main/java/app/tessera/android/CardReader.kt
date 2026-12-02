package app.tessera.android

import android.nfc.tech.IsoDep
import java.security.SecureRandom

/**
 * Reads the card number and expiry from a contactless payment card's chip (EMV over NFC),
 * the same public data a shop terminal sees before a payment. The security code is not on the chip.
 * Nothing is paid or authorised: we only SELECT the payment app and READ its records.
 */
object CardReader {
    data class Result(val number: String, val expiry: String, val holder: String)

    fun read(dep: IsoDep): Result? {
        dep.timeout = 5000
        dep.connect()
        try {
            val tlv = mutableListOf<Tlv>()
            // 1. Payment directory (PPSE) lists the card's payment apps
            val ppse = dep.transceive(apdu(0xA4, 0x04, 0x00, "2PAY.SYS.DDF01".toByteArray()))
            val aids = if (ok(ppse)) Tlv.find(Tlv.parse(body(ppse)), 0x4F).map { it.value } else emptyList()
            for (aid in aids.ifEmpty { KNOWN_AIDS }) {
                val sel = dep.transceive(apdu(0xA4, 0x04, 0x00, aid))
                if (!ok(sel)) continue
                val fci = Tlv.parse(body(sel))
                tlv += fci
                // 2. Get processing options with a filled-in PDOL, then read the records it points to
                val pdol = Tlv.find(fci, 0x9F38).firstOrNull()?.value
                val gpo = dep.transceive(apdu(0xA8, 0x00, 0x00, byteArrayOf(0x83.toByte(), pdolData(pdol).size.toByte()) + pdolData(pdol), cla = 0x80))
                val afl = if (ok(gpo)) {
                    val g = Tlv.parse(body(gpo)); tlv += g
                    Tlv.find(g, 0x94).firstOrNull()?.value ?: Tlv.find(g, 0x80).firstOrNull()?.value?.let { if (it.size > 2) it.copyOfRange(2, it.size) else null }
                } else null
                if (afl != null) {
                    for (i in 0 until afl.size / 4) {
                        val sfi = (afl[i * 4].toInt() and 0xFF) shr 3
                        for (rec in (afl[i * 4 + 1].toInt() and 0xFF)..(afl[i * 4 + 2].toInt() and 0xFF)) {
                            val r = dep.transceive(byteArrayOf(0x00, 0xB2.toByte(), rec.toByte(), ((sfi shl 3) or 4).toByte(), 0x00))
                            if (ok(r)) tlv += Tlv.parse(body(r))
                        }
                    }
                } else {
                    // Some cards reject our GPO; their records usually still sit in the first few files.
                    for (sfi in 1..4) for (rec in 1..4) {
                        val r = dep.transceive(byteArrayOf(0x00, 0xB2.toByte(), rec.toByte(), ((sfi shl 3) or 4).toByte(), 0x00))
                        if (ok(r)) tlv += Tlv.parse(body(r))
                    }
                }
                extract(tlv)?.let { return it }
            }
            return extract(tlv)
        } finally {
            runCatching { dep.close() }
        }
    }

    /** Pulls PAN / expiry / name out of whatever the card returned. */
    fun extract(tlv: List<Tlv>): Result? {
        val name = Tlv.find(tlv, 0x5F20).firstOrNull()?.value?.let { String(it, Charsets.ISO_8859_1).trim().replace("/", " ").trim() } ?: ""
        Tlv.find(tlv, 0x57).firstOrNull()?.let { t2 ->
            // Track 2: PAN 'D' YYMM ...
            val hex = t2.value.toHex()
            val d = hex.indexOf('D')
            if (d in 12..19 && hex.length >= d + 5) return Result(hex.substring(0, d), "${hex.substring(d + 3, d + 5)}/${hex.substring(d + 1, d + 3)}", name)
        }
        val pan = Tlv.find(tlv, 0x5A).firstOrNull()?.value?.toHex()?.trimEnd('F') ?: return null
        val exp = Tlv.find(tlv, 0x5F24).firstOrNull()?.value?.toHex() ?: return null   // YYMMDD
        if (pan.length < 12 || exp.length < 4) return null
        return Result(pan, "${exp.substring(2, 4)}/${exp.substring(0, 2)}", name)
    }

    /** Terminal answers for the card's PDOL: contactless-capable reader, zero amount, random number. */
    fun pdolData(pdol: ByteArray?): ByteArray {
        if (pdol == null) return ByteArray(0)
        val out = mutableListOf<Byte>()
        var i = 0
        while (i < pdol.size) {
            var tag = pdol[i].toInt() and 0xFF
            if (tag and 0x1F == 0x1F) { do { i++; tag = (tag shl 8) or (pdol[i].toInt() and 0xFF) } while (pdol[i].toInt() and 0x80 != 0) }
            i++
            val len = pdol[i].toInt() and 0xFF; i++
            val v = ByteArray(len)
            when (tag) {
                0x9F66 -> byteArrayOf(0x36, 0x20, 0x40, 0x00).copyInto(v, 0, 0, minOf(4, len))   // TTQ: contactless EMV, online capable
                0x9F37 -> SecureRandom().nextBytes(v)                                            // unpredictable number
                0x9F1A, 0x5F2A -> byteArrayOf(0x03, 0x56).copyInto(v, 0, 0, minOf(2, len))       // country / currency (any valid code works)
            }
            out += v.toList()
        }
        return out.toByteArray()
    }

    private fun apdu(ins: Int, p1: Int, p2: Int, data: ByteArray, cla: Int = 0x00) =
        byteArrayOf(cla.toByte(), ins.toByte(), p1.toByte(), p2.toByte(), data.size.toByte()) + data + byteArrayOf(0x00)

    private fun ok(r: ByteArray) = r.size >= 2 && r[r.size - 2] == 0x90.toByte() && r[r.size - 1] == 0x00.toByte()
    private fun body(r: ByteArray) = r.copyOfRange(0, r.size - 2)
    private fun ByteArray.toHex() = joinToString("") { "%02X".format(it) }
    private fun hex(s: String) = s.chunked(2).map { it.toInt(16).toByte() }.toByteArray()

    /** Fallback when there's no payment directory: Visa, Mastercard, Maestro, RuPay, Amex, Discover. */
    private val KNOWN_AIDS = listOf("A0000000031010", "A0000000041010", "A0000000043060", "A0000005241010", "A00000002501", "A0000001523010").map { hex(it) }
}

/** Minimal BER-TLV, enough for EMV responses. Constructed tags are parsed into [children]. */
class Tlv(val tag: Int, val value: ByteArray, val children: List<Tlv>) {
    companion object {
        fun parse(b: ByteArray): List<Tlv> {
            val out = mutableListOf<Tlv>()
            var i = 0
            while (i < b.size) {
                if (b[i] == 0x00.toByte() || b[i] == 0xFF.toByte()) { i++; continue }   // padding
                val first = b[i].toInt() and 0xFF
                var tag = first
                if (first and 0x1F == 0x1F) { do { i++; if (i >= b.size) return out; tag = (tag shl 8) or (b[i].toInt() and 0xFF) } while (b[i].toInt() and 0x80 != 0) }
                i++
                if (i >= b.size) return out
                var len = b[i].toInt() and 0xFF; i++
                if (len and 0x80 != 0) {
                    val n = len and 0x7F; len = 0
                    repeat(n) { if (i < b.size) { len = (len shl 8) or (b[i].toInt() and 0xFF); i++ } }
                }
                if (i + len > b.size) return out
                val v = b.copyOfRange(i, i + len)
                out += Tlv(tag, v, if (first and 0x20 != 0) parse(v) else emptyList())
                i += len
            }
            return out
        }

        fun find(list: List<Tlv>, tag: Int): List<Tlv> = list.flatMap { (if (it.tag == tag) listOf(it) else emptyList()) + find(it.children, tag) }
    }
}
