package app.tessera.android

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.security.KeyStore
import java.util.UUID
import java.util.zip.Inflater
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.Mac
import javax.crypto.SecretKey
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

// MARK: Storage — AES-GCM with a key that never leaves the Android Keystore.

class VaultStore(context: Context) {
    private val file = File(context.filesDir, "vault.bin")
    var vault by mutableStateOf(Vault())
        private set
    var loadError by mutableStateOf<String?>(null)
        private set

    init {
        try {
            if (file.exists()) vault = json.decodeFromString(Vault.serializer(), String(open(file.readBytes()), Charsets.UTF_8))
        } catch (e: Exception) {
            // Never overwrite a vault we couldn't read.
            loadError = "Couldn't open the vault: ${e.message}"
        }
    }

    fun update(change: (Vault) -> Vault) {
        if (loadError != null) return
        vault = change(vault)
        val tmp = File(file.parentFile, "vault.tmp")
        tmp.writeBytes(seal(json.encodeToString(Vault.serializer(), vault).toByteArray(Charsets.UTF_8)))
        tmp.renameTo(file)
    }

    /** Takes what is new from a synced vault. */
    fun merge(v: Vault): Merged {
        // The vault here couldn't be read: keep that file aside and start again from the synced one.
        if (loadError != null) { file.renameTo(File(file.parentFile, "vault.unreadable")); loadError = null }
        return vault.merging(v).also { m -> update { m.vault } }
    }

    private fun key(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        gen.init(
            KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256).build()
        )
        return gen.generateKey()
    }

    private fun seal(data: ByteArray): ByteArray {
        val c = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, key()) }
        return c.iv + c.doFinal(data)
    }

    private fun open(blob: ByteArray): ByteArray {
        val c = Cipher.getInstance("AES/GCM/NoPadding")
        c.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, blob, 0, 12))
        return c.doFinal(blob, 12, blob.size - 12)
    }

    private companion object { const val ALIAS = "tessera-vault" }
}
