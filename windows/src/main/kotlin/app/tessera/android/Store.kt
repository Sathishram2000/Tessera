package app.tessera.android

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.sun.jna.platform.win32.Crypt32Util
import java.io.File
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

val isWindows = System.getProperty("os.name").startsWith("Windows")

/**
 * The vault on disk: AES-256-GCM, same as the other apps. The key is wrapped with Windows DPAPI, so only this
 * Windows account on this PC can unwrap it. Files live in %APPDATA%\Tessera.
 */
class DeskStore {
    private val dir = File(System.getenv("APPDATA") ?: (System.getProperty("user.home") + "/.tessera-dev"), "Tessera").apply { mkdirs() }
    private val file = File(dir, "vault.bin")
    private val keyFile = File(dir, "key.bin")
    var vault by mutableStateOf(Vault())
        private set
    var loadError by mutableStateOf<String?>(null)
        private set
    private var key: ByteArray? = null

    fun load() {
        try {
            if (file.exists()) vault = json.decodeFromString(Vault.serializer(), String(open(file.readBytes()), Charsets.UTF_8))
        } catch (e: Exception) {
            loadError = "Couldn't open the vault: ${e.message}. The file was left untouched at ${file.path}."   // never overwrite it
        }
    }

    fun update(change: (Vault) -> Vault) {
        if (loadError != null) return
        vault = change(vault)
        val tmp = File(dir, "vault.tmp")
        tmp.writeBytes(seal(json.encodeToString(Vault.serializer(), vault).toByteArray(Charsets.UTF_8)))
        if (!tmp.renameTo(file)) { file.delete(); tmp.renameTo(file) }
    }

    private fun key(): ByteArray {
        key?.let { return it }
        val k = if (keyFile.exists()) unwrap(keyFile.readBytes())
        else ByteArray(32).also { SecureRandom().nextBytes(it); keyFile.writeBytes(wrap(it)) }
        key = k
        return k
    }

    // shortcut: off Windows (only for trying the app on a dev machine) the key file is stored unwrapped
    private fun wrap(k: ByteArray) = if (isWindows) Crypt32Util.cryptProtectData(k) else k
    private fun unwrap(b: ByteArray) = if (isWindows) Crypt32Util.cryptUnprotectData(b) else b

    private fun seal(data: ByteArray): ByteArray {
        val iv = ByteArray(12).also { SecureRandom().nextBytes(it) }
        val c = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, SecretKeySpec(key(), "AES"), GCMParameterSpec(128, iv)) }
        return iv + c.doFinal(data)
    }

    private fun open(blob: ByteArray): ByteArray {
        val c = Cipher.getInstance("AES/GCM/NoPadding")
        c.init(Cipher.DECRYPT_MODE, SecretKeySpec(key(), "AES"), GCMParameterSpec(128, blob, 0, 12))
        return c.doFinal(blob, 12, blob.size - 12)
    }
}
