package app.tessera.android

import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import android.os.Bundle
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import android.os.PersistableBundle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.material.icons.filled.NorthEast
import androidx.compose.material.icons.filled.Warning
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.blur
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.QrCodeScanner
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class MainActivity : androidx.fragment.app.FragmentActivity() {
    private lateinit var app: AppState
    private var awaySince = 0L

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        app = AppState(VaultStore(applicationContext), applicationContext)
        app.unlock = ::unlock
        setContent {
            val dark = isSystemInDarkTheme()
            MaterialTheme(colorScheme = if (dark) darkColorScheme() else lightColorScheme()) {
                CompositionLocalProvider(LocalApp provides app, LocalDark provides dark) {
                    // the vault isn't even composed until the fingerprint / phone lock lets you in
                    if (app.locked) LockScreen() else Root()
                }
            }
        }
    }

    override fun onStop() { super.onStop(); awaySince = System.currentTimeMillis() }

    override fun onStart() {
        super.onStart()
        // away longer than a minute (not just the camera prompt or a quick hop to Wallet) → lock again
        if (awaySince > 0 && System.currentTimeMillis() - awaySince > 60_000) app.locked = true
        awaySince = 0
    }

    /** Fingerprint (or face), falling back to the phone's PIN / pattern / password. */
    private fun unlock() {
        val auth = if (Build.VERSION.SDK_INT >= 30) BiometricManager.Authenticators.BIOMETRIC_STRONG or BiometricManager.Authenticators.DEVICE_CREDENTIAL
            else BiometricManager.Authenticators.BIOMETRIC_WEAK or BiometricManager.Authenticators.DEVICE_CREDENTIAL
        if (BiometricManager.from(this).canAuthenticate(auth) != BiometricManager.BIOMETRIC_SUCCESS) {
            // no screen lock set up on this phone: nothing to check against
            app.locked = false; return
        }
        val prompt = BiometricPrompt(this, ContextCompat.getMainExecutor(this), object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) { app.locked = false; app.lockError = null }
            override fun onAuthenticationError(code: Int, msg: CharSequence) { app.lockError = msg.toString() }
        })
        prompt.authenticate(BiometricPrompt.PromptInfo.Builder()
            .setTitle("Unlock Tessera")
            .setSubtitle("Use your fingerprint, or your phone's PIN, pattern or password")
            .setAllowedAuthenticators(auth)
            .build())
    }
}

sealed interface Sheet {
    data class CardEdit(val card: Card) : Sheet
    data class LoginEdit(val login: Login) : Sheet
    data object Code : Sheet
}

/** Navigation + selection, shared by every screen (the Android twin of the Mac's UIState). */
class AppState(val store: VaultStore, private val context: Context) {
    var route by mutableStateOf(Route.Home)
    var homeFocus by mutableStateOf(Route.Notes)
    var openId by mutableStateOf<String?>(null)
    var sheet by mutableStateOf<Sheet?>(null)
    var syncing by mutableStateOf(false)
    var query by mutableStateOf("")
    var toast by mutableStateOf<String?>(null)
    var now by mutableLongStateOf(System.currentTimeMillis())
    var locked by mutableStateOf(true)
    var lockError by mutableStateOf<String?>(null)
    var unlock: () -> Unit = {}

    fun go(r: Route, id: String? = null) { route = r; openId = id; query = "" }

    fun flash(message: String) { toast = message }

    /** Copies with Android's "sensitive" flag (hidden from clipboard previews), cleared after 30 s. */
    fun copy(text: String, label: String, sensitive: Boolean = true) {
        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        val clip = ClipData.newPlainText(label, text)
        if (sensitive) clip.description.extras = PersistableBundle().apply {
            putBoolean(if (Build.VERSION.SDK_INT >= 33) ClipDescription.EXTRA_IS_SENSITIVE else "android.content.extra.IS_SENSITIVE", true)
        }
        cm.setPrimaryClip(clip)
        flash("$label copied" + if (sensitive) " · clears in 30s" else "")
        if (sensitive && Build.VERSION.SDK_INT >= 28) {
            android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                if (cm.primaryClip?.getItemAt(0)?.text?.toString() == text) cm.clearPrimaryClip()
            }, 30_000)
        }
    }

    fun newNote() { val n = Note(); store.update { it.copy(notes = listOf(n) + it.notes) }; go(Route.Notes, n.id) }
}

val LocalApp = staticCompositionLocalOf<AppState> { error("no app") }
val LocalDark = staticCompositionLocalOf { true }

fun relativeDay(ms: Double): String {
    val d = Date(ms.toLong())
    val cal = java.util.Calendar.getInstance()
    val today = cal.get(java.util.Calendar.DAY_OF_YEAR) to cal.get(java.util.Calendar.YEAR)
    cal.time = d
    val that = cal.get(java.util.Calendar.DAY_OF_YEAR) to cal.get(java.util.Calendar.YEAR)
    return when {
        that == today -> SimpleDateFormat("h:mm a", Locale.getDefault()).format(d)
        that.second == today.second && today.first - that.first == 1 -> "Yesterday"
        else -> SimpleDateFormat("d MMM", Locale.getDefault()).format(d)
    }
}


