package app.tessera.android

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.util.UUID
import java.util.zip.Inflater
import javax.crypto.Cipher
import javax.crypto.Mac
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

// Shared by the Android and Windows apps: models, TOTP, password strength, QR sync.

// MARK: Models — field names match the Mac app's JSON exactly, so a synced vault decodes as-is.

private fun newId() = UUID.randomUUID().toString().uppercase()
private fun now() = System.currentTimeMillis().toDouble()

@Serializable
data class Note(val id: String = newId(), val title: String = "", val body: String = "", val updated: Double = now())

@Serializable
data class Card(
    val id: String = newId(), val nickname: String = "", val holder: String = "", val number: String = "",
    val expiry: String = "", val cvv: String = "", val style: Int = 0, val updated: Double = 0.0,   // 0: saved before 2.2
) {
    val digits get() = number.filter { it.isDigit() }
    val last4 get() = digits.takeLast(4)
    val brand
        get() = when (digits.firstOrNull()) {
            '4' -> "VISA"; '5', '2' -> "mastercard"; '3' -> "AMEX"; '6' -> "RuPay"; else -> "CARD"
        }
    val grouped get() = digits.chunked(4).joinToString(" ")
}

@Serializable
data class Login(val id: String = newId(), val site: String = "", val username: String = "", val password: String = "", val updated: Double = now())

@Serializable
data class OTPAccount(
    val id: String = newId(), val issuer: String = "", val account: String = "", val secret: String = "",
    val digits: Int = 6, val period: Int = 30,
)

@Serializable
data class Vault(
    val notes: List<Note> = emptyList(), val cards: List<Card> = emptyList(),
    val logins: List<Login> = emptyList(), val otps: List<OTPAccount> = emptyList(),
) {
    val count get() = notes.size + cards.size + logins.size + otps.size
    /** Logins whose password is shared with another login. */
    val reusedIds: Set<String>
        get() = logins.groupBy { it.password }.values.filter { it.size > 1 }.flatten().map { it.id }.toSet()
}

/** What a sync brought in. */
class Merged(val vault: Vault, val added: Int, val updated: Int)

/**
 * Adds what is missing here and takes the other side's copy of an item only when it was changed later there.
 * Nothing is ever removed, so an item deleted on one device comes back if the other still has it. (The Mac's Vault.merging does the same.)
 */
fun Vault.merging(other: Vault): Merged {
    var added = 0; var updated = 0
    fun <T> take(mine: List<T>, theirs: List<T>, id: (T) -> String, changed: (T) -> Double): List<T> {
        val sent = theirs.associateBy(id)
        val have = mine.mapTo(HashSet(), id)
        // more than 1 ms: the trip through JSON can shift a date by a hair
        val kept = mine.map { m -> sent[id(m)]?.takeIf { changed(it) > changed(m) + 1 }?.also { updated++ } ?: m }
        return kept + sent.values.filter { id(it) !in have }.also { added += it.size }
    }
    val v = Vault(take(notes, other.notes, { it.id }, { it.updated }), take(cards, other.cards, { it.id }, { it.updated }),
        take(logins, other.logins, { it.id }, { it.updated }), take(otps, other.otps, { it.id }, { 0.0 }))   // codes can't be edited, only added
    return Merged(v, added, updated)
}

val json = Json { ignoreUnknownKeys = true; encodeDefaults = true }

// MARK: TOTP (RFC 6238, HMAC-SHA1)

object TOTP {
    private const val ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"

    fun base32(s: String): ByteArray? {
        var bits = 0; var value = 0
        val out = ByteArrayOutputStream()
        for (ch in s.uppercase()) {
            if (ch == '=' || ch == ' ' || ch == '-') continue
            val idx = ALPHABET.indexOf(ch)
            if (idx < 0) return null
            value = (value shl 5) or idx; bits += 5
            if (bits >= 8) { out.write((value shr (bits - 8)) and 0xFF); bits -= 8; value = value and ((1 shl bits) - 1) }
        }
        return out.toByteArray().takeIf { it.isNotEmpty() }
    }

    fun code(secret: String, timeMillis: Long = System.currentTimeMillis(), digits: Int = 6, period: Int = 30): String? {
        val key = base32(secret) ?: return null
        if (period <= 0) return null
        val counter = ByteBuffer.allocate(8).putLong(timeMillis / 1000 / period).array()
        val mac = Mac.getInstance("HmacSHA1").apply { init(SecretKeySpec(key, "HmacSHA1")) }.doFinal(counter)
        val off = mac.last().toInt() and 0x0F
        val bin = ((mac[off].toInt() and 0x7F) shl 24) or ((mac[off + 1].toInt() and 0xFF) shl 16) or
            ((mac[off + 2].toInt() and 0xFF) shl 8) or (mac[off + 3].toInt() and 0xFF)
        var mod = 1L; repeat(digits) { mod *= 10 }
        return (bin.toLong() % mod).toString().padStart(digits, '0')
    }

    fun secondsLeft(period: Int, timeMillis: Long = System.currentTimeMillis()) = period - ((timeMillis / 1000) % period).toInt()

    /** otpauth://totp/Issuer:account?secret=...&issuer=... (parsed by hand: labels often hold unencoded spaces) */
    fun parse(uri: String): OTPAccount? = runCatching { read(uri) }.getOrNull()   // broken %-escapes throw

    private fun read(uri: String): OTPAccount? {
        val u = uri.trim()
        if (!u.startsWith("otpauth://totp/", ignoreCase = true)) return null
        val rest = u.substring("otpauth://totp/".length)
        fun dec(s: String) = java.net.URLDecoder.decode(s.replace("+", "%2B"), "UTF-8")
        val label = dec(rest.substringBefore('?'))
        val q = rest.substringAfter('?', "").split('&').filter { '=' in it }
            .associate { it.substringBefore('=').lowercase() to dec(it.substringAfter('=')) }
        val secret = q["secret"] ?: return null
        if (base32(secret) == null) return null
        // Anything else would save fine and then show wrong codes.
        if ((q["algorithm"] ?: "SHA1").uppercase() !in setOf("SHA1", "HMACSHA1")) return null
        val digits = (q["digits"] ?: "6").toIntOrNull()?.takeIf { it in 6..8 } ?: return null
        val period = (q["period"] ?: "30").toIntOrNull()?.takeIf { it in 1..3600 } ?: return null
        val parts = label.split(":", limit = 2)
        return OTPAccount(
            issuer = q["issuer"] ?: if (parts.size == 2) parts[0] else "",
            account = (if (parts.size == 2) parts[1] else label).trim(),
            secret = secret,
            digits = digits,
            period = period,
        )
    }
}

fun spaced(code: String) = code.substring(0, code.length / 2) + " " + code.substring(code.length / 2)

// MARK: Password strength — same rules as the Mac app

object Strength {
    fun score(p: String): Int {
        var s = 0
        if (p.length >= 12) s++
        if (p.length >= 16) s++
        if (p.any { it.isUpperCase() } && p.any { it.isLowerCase() }) s++
        if (p.any { it.isDigit() }) s++
        if (p.any { !it.isLetterOrDigit() }) s++
        return minOf(s, 4)
    }

    fun isWeak(p: String) = score(p) < 3

    fun generate(length: Int = 20): String {
        val chars = "abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#$%^&*-_=+?"
        val rnd = java.security.SecureRandom()
        return (1..length).map { chars[rnd.nextInt(chars.length)] }.joinToString("")
    }

    fun crackTime(p: String): String {
        var pool = 0
        if (p.any { it.isLowerCase() }) pool += 26
        if (p.any { it.isUpperCase() }) pool += 26
        if (p.any { it.isDigit() }) pool += 10
        if (p.any { !it.isLetterOrDigit() }) pool += 33
        val secs = Math.pow(2.0, p.length * (Math.log(maxOf(pool, 2).toDouble()) / Math.log(2.0))) / 1e11 / 2
        if (secs < 1) return "Instantly"
        if (secs > 3_155_760_000.0 * 100) return "Millennia+"
        val units = listOf(1.0 to ("second" to "seconds"), 60.0 to ("minute" to "minutes"), 3600.0 to ("hour" to "hours"),
            86400.0 to ("day" to "days"), 31_557_600.0 to ("year" to "years"), 3_155_760_000.0 to ("century" to "centuries"))
        val (unit, names) = units.last { secs >= it.first }
        val n = (secs / unit).toInt()
        return "$n ${if (n == 1) names.first else names.second}"
    }
}

// MARK: Sync — writes and reads the looping QR frames (format documented in the Mac app's Sync.swift)

object Sync {
    private const val ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    private const val ROUNDS = 200_000

    class WrongCode : Exception("That code doesn't match")

    private const val SLICE = 450   // blob bytes per QR, same as the Mac

    fun normalize(code: String) = code.uppercase().filter { it in ALPHABET }

    fun newCode(): String { val r = java.security.SecureRandom(); return (1..8).map { ALPHABET[r.nextInt(ALPHABET.length)] }.joinToString("") }

    private fun key(code: String, salt: ByteArray) = SecretKeySpec(
        SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(PBEKeySpec(normalize(code).toCharArray(), salt, ROUNDS, 256)).encoded, "AES")

    /** The vault as looping QR frames `TSR1:<session>:<i>:<n>:<base64>`, exactly what the Mac shows. A smaller [slice] makes coarser codes that a webcam reads more easily. */
    fun frames(v: Vault, code: String, slice: Int = SLICE): List<String> {
        val deflater = java.util.zip.Deflater(java.util.zip.Deflater.BEST_COMPRESSION, true)   // raw DEFLATE, like Apple's .zlib
        deflater.setInput(json.encodeToString(Vault.serializer(), v).toByteArray(Charsets.UTF_8)); deflater.finish()
        val packed = ByteArrayOutputStream().also { out -> val buf = ByteArray(8192); while (!deflater.finished()) out.write(buf, 0, deflater.deflate(buf)) }.toByteArray()
        deflater.end()
        val rnd = java.security.SecureRandom()
        val salt = ByteArray(16).also(rnd::nextBytes)
        val nonce = ByteArray(12).also(rnd::nextBytes)
        val sealed = Cipher.getInstance("AES/GCM/NoPadding").run { init(Cipher.ENCRYPT_MODE, key(code, salt), GCMParameterSpec(128, nonce)); doFinal(packed) }
        val blob = salt + nonce + sealed
        val session = "%08x".format(rnd.nextInt())
        val parts = blob.toList().chunked(slice).map { it.toByteArray() }
        return parts.mapIndexed { i, p -> "TSR1:$session:$i:${parts.size}:${java.util.Base64.getEncoder().encodeToString(p)}" }
    }

    /** Collects frames of one session in any order; frames from another session restart it. */
    class Assembler {
        var session: String? = null; private set
        var total = 0; private set
        private val parts = HashMap<Int, ByteArray>()
        val received get() = parts.size
        val complete get() = total > 0 && parts.size == total

        /** Returns true if the text was a Tessera frame. */
        fun add(text: String): Boolean {
            val p = text.split(":", limit = 5)
            if (p.size != 5 || p[0] != "TSR1") return false
            val i = p[2].toIntOrNull() ?: return false
            val n = p[3].toIntOrNull() ?: return false
            if (n < 1 || i !in 0 until n) return false
            val data = try { java.util.Base64.getDecoder().decode(p[4]) } catch (e: IllegalArgumentException) { return false }
            if (p[1] != session || n != total) { session = p[1]; parts.clear() }
            total = n
            parts[i] = data
            return true
        }

        fun blob(): ByteArray = (0 until total).fold(ByteArray(0)) { acc, i -> acc + parts.getValue(i) }
    }

    fun open(blob: ByteArray, code: String): Vault {
        require(blob.size > 16 + 12 + 16)
        val salt = blob.copyOfRange(0, 16)
        val key = key(code, salt)
        val packed = try {
            Cipher.getInstance("AES/GCM/NoPadding").run {
                init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, blob, 16, 12))
                doFinal(blob, 28, blob.size - 28)
            }
        } catch (e: javax.crypto.AEADBadTagException) { throw WrongCode() }
        val inflater = Inflater(true).apply { setInput(packed) }   // raw DEFLATE, as Apple's .zlib writes it
        val out = ByteArrayOutputStream()
        val buf = ByteArray(8192)
        while (!inflater.finished()) {
            val n = inflater.inflate(buf)
            if (n == 0 && (inflater.needsInput() || inflater.needsDictionary())) break
            out.write(buf, 0, n)
        }
        inflater.end()
        return json.decodeFromString(Vault.serializer(), out.toString(Charsets.UTF_8.name()))
    }
}
