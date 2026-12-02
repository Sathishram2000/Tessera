package app.tessera.android

import android.content.ClipboardManager
import android.content.Context
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.ContentPaste
import androidx.compose.material.icons.filled.Nfc
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** A glass panel that slides up from the bottom, with Cancel / Save. */
@Composable
fun FormPanel(title: String, tint: Color, canSave: Boolean, saveLabel: String = "Save", onSave: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    val app = LocalApp.current
    val dark = LocalDark.current
    Column(
        Modifier.fillMaxWidth().imePadding()
            .background(if (dark) hex(0x16161F) else hex(0xF7F7FB), RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp))
            .border(1.dp, Color.White.copy(alpha = if (dark) 0.15f else 0.8f), RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp))
            .navigationBarsPadding().padding(22.dp).verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Box(Modifier.align(Alignment.CenterHorizontally).size(40.dp, 5.dp).background(LocalContentColor().copy(alpha = 0.2f), RoundedCornerShape(50)))
        Text(title, fontSize = 24.sp, fontWeight = FontWeight.Bold, color = LocalContentColor())
        content()
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            GlassButton("Cancel", modifier = Modifier.weight(1f)) { app.sheet = null }
            Box(Modifier.weight(1f).background(if (canSave) tint else tint.copy(alpha = 0.35f), RoundedCornerShape(50))
                .clickable(enabled = canSave) { onSave(); app.sheet = null }.padding(vertical = 13.dp), contentAlignment = Alignment.Center) {
                Text(saveLabel, color = Color.White, fontWeight = FontWeight.SemiBold, fontSize = 15.sp)
            }
        }
    }
}

/** Labelled field on a soft panel that lights up in the section colour when focused. */
@Composable
fun GlassField(
    label: String, value: String, onChange: (String) -> Unit, tint: Color, prompt: String = "", mono: Boolean = false,
    secure: Boolean = false, keyboard: KeyboardType = KeyboardType.Text, modifier: Modifier = Modifier, trailing: @Composable (() -> Unit)? = null,
) {
    var focused by remember { mutableStateOf(false) }
    Column(modifier) {
        Text(label.uppercase(), fontSize = 10.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.2.sp, color = LocalContentColor().copy(alpha = 0.55f))
        Spacer(Modifier.height(6.dp))
        Row(
            Modifier.fillMaxWidth().background(LocalContentColor().copy(alpha = if (focused) 0.08f else 0.05f), RoundedCornerShape(12.dp))
                .border(if (focused) 1.5.dp else 1.dp, if (focused) tint.copy(alpha = 0.8f) else LocalContentColor().copy(alpha = 0.08f), RoundedCornerShape(12.dp))
                .padding(horizontal = 14.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.weight(1f)) {
                if (value.isEmpty()) Text(prompt, fontSize = 15.sp, color = LocalContentColor().copy(alpha = 0.35f), fontFamily = if (mono) FontFamily.Monospace else FontFamily.Default)
                TextInput(value, onChange, singleLine = true,
                    textStyle = TextStyle(fontSize = 15.sp, color = LocalContentColor(), fontFamily = if (mono) FontFamily.Monospace else FontFamily.Default),
                    cursorBrush = SolidColor(tint), visualTransformation = if (secure) PasswordVisualTransformation() else VisualTransformation.None,
                    keyboardOptions = KeyboardOptions(keyboardType = keyboard),
                    modifier = Modifier.fillMaxWidth().onFocusChanged { focused = it.isFocused })
            }
            trailing?.invoke()
        }
    }
}

@Composable
fun CardForm(initial: Card) {
    val app = LocalApp.current
    var c by remember { mutableStateOf(initial) }
    val tint = Route.Cards.tint
    val nfc = rememberCardTap { r -> c = c.copy(number = r.number.chunked(4).joinToString(" "), expiry = r.expiry, holder = c.holder.ifBlank { r.holder }) }
    FormPanel(if (initial.number.isEmpty()) "Add a card" else "Edit card", tint, c.digits.length >= 12, onSave = {
        app.store.update { v -> v.copy(cards = if (v.cards.any { it.id == c.id }) v.cards.map { if (it.id == c.id) c else it } else v.cards + c) }
        app.openId = c.id; app.route = Route.Cards
    }) {
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { CardFace(c, 280.dp, revealed = true) }
        TapHint(nfc, tint)
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
            cardStyles.forEachIndexed { i, s ->
                Box(Modifier.padding(5.dp).size(28.dp).background(androidx.compose.ui.graphics.Brush.linearGradient(s), CircleShape)
                    .border(if (c.style == i) 2.5.dp else 0.dp, Color.White, CircleShape).clickable { c = c.copy(style = i) })
            }
        }
        GlassField("Nickname", c.nickname, { c = c.copy(nickname = it) }, tint, "Travel card")
        GlassField("Name on card", c.holder, { c = c.copy(holder = it) }, tint, "As printed")
        GlassField("Card number", c.number, { c = c.copy(number = it) }, tint, "4242 4242 4242 4242", mono = true, keyboard = KeyboardType.Number)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            GlassField("Expires", c.expiry, { c = c.copy(expiry = it) }, tint, "MM/YY", mono = true, modifier = Modifier.weight(1f))
            GlassField("Security code", c.cvv, { c = c.copy(cvv = it) }, tint, "123", mono = true, secure = true, keyboard = KeyboardType.NumberPassword, modifier = Modifier.weight(1f))
        }
    }
}

@Composable
fun LoginForm(initial: Login) {
    val app = LocalApp.current
    var l by remember { mutableStateOf(initial) }
    var show by remember { mutableStateOf(false) }
    val tint = Route.Passwords.tint
    FormPanel(if (initial.site.isEmpty()) "Add a password" else "Edit password", tint, l.site.isNotBlank() && l.password.isNotEmpty(), onSave = {
        val saved = l.copy(updated = System.currentTimeMillis().toDouble())
        app.store.update { v -> v.copy(logins = if (v.logins.any { it.id == saved.id }) v.logins.map { if (it.id == saved.id) saved else it } else v.logins + saved) }
        app.openId = saved.id; app.route = Route.Passwords
    }) {
        GlassField("Website or app", l.site, { l = l.copy(site = it) }, tint, "github.com")
        GlassField("Username or email", l.username, { l = l.copy(username = it) }, tint, "you@example.com", keyboard = KeyboardType.Email)
        GlassField("Password", l.password, { l = l.copy(password = it) }, tint, "", mono = true, secure = !show) {
            Icon(if (show) Icons.Filled.VisibilityOff else Icons.Filled.Visibility, null, tint = LocalContentColor().copy(alpha = 0.6f),
                modifier = Modifier.size(20.dp).clickable { show = !show })
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            GlassButton("Generate strong", Icons.Filled.AutoAwesome, tint) { l = l.copy(password = Strength.generate()); show = true }
            Spacer(Modifier.weight(1f))
            if (l.password.isNotEmpty()) StrengthBar(Strength.score(l.password))
        }
    }
}

@Composable
fun CodeForm() {
    val app = LocalApp.current
    val ctx = LocalContext.current
    var byLink by remember { mutableStateOf(true) }
    var uri by remember { mutableStateOf("") }
    var acc by remember { mutableStateOf(OTPAccount()) }
    var showKey by remember { mutableStateOf(false) }
    val parsed = if (byLink) TOTP.parse(uri) else null
    val draft = parsed ?: acc
    val valid = if (byLink) parsed != null else TOTP.base32(acc.secret) != null
    val tint = Route.Codes.tint
    FormPanel("Add a code", tint, valid, "Add code", onSave = {
        app.store.update { v -> v.copy(otps = v.otps + draft) }
        app.openId = draft.id; app.route = Route.Codes
    }) {
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
            TokenFob(draft.issuer.ifEmpty { "Your token" }, if (valid) TOTP.code(draft.secret, app.now, draft.digits, draft.period) else null,
                TOTP.secondsLeft(draft.period, app.now), draft.period, codePalettes[0], 130.dp, 205.dp)
        }
        Row(Modifier.fillMaxWidth().glass(RoundedCornerShape(50), LocalDark.current, strong = true).padding(4.dp)) {
            listOf(true to "Setup link", false to "Setup key").forEach { (link, label) ->
                Box(Modifier.weight(1f).background(if (byLink == link) tint.copy(alpha = 0.25f) else Color.Transparent, RoundedCornerShape(50))
                    .clickable { byLink = link }.padding(vertical = 9.dp), contentAlignment = Alignment.Center) {
                    Text(label, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = LocalContentColor().copy(alpha = if (byLink == link) 1f else 0.6f))
                }
            }
        }
        if (byLink) {
            GlassField("Setup link", uri, { uri = it }, tint, "otpauth://totp/…", mono = true)
            Row(verticalAlignment = Alignment.CenterVertically) {
                GlassButton("Paste", Icons.Filled.ContentPaste) {
                    val cm = ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    cm.primaryClip?.getItemAt(0)?.text?.toString()?.trim()?.let { uri = it }
                }
                Spacer(Modifier.width(12.dp))
                if (uri.isNotEmpty()) Text(if (parsed == null) "Not a valid otpauth:// link" else "Link recognised", fontSize = 12.sp,
                    color = if (parsed == null) hex(0xFF453A) else hex(0x34C759))
            }
        } else {
            GlassField("Issuer", acc.issuer, { acc = acc.copy(issuer = it) }, tint, "GitHub")
            GlassField("Account", acc.account, { acc = acc.copy(account = it) }, tint, "you@example.com")
            GlassField("Setup key", acc.secret, { acc = acc.copy(secret = it) }, tint, "JBSW Y3DP EHPK 3PXP", mono = true, secure = !showKey) {
                Icon(if (showKey) Icons.Filled.VisibilityOff else Icons.Filled.Visibility, null, tint = LocalContentColor().copy(alpha = 0.6f),
                    modifier = Modifier.size(20.dp).clickable { showKey = !showKey })
            }
            if (acc.secret.isNotEmpty() && TOTP.base32(acc.secret) == null)
                Text("Setup keys use only letters A–Z and digits 2–7", fontSize = 12.sp, color = hex(0xFF453A))
        }
    }
}

// MARK: Tap a contactless card on the phone to fill the form

enum class TapState { Unavailable, Off, Waiting, Reading, Read, Failed }

/** Turns on NFC reader mode while the form is open; [onRead] gets the card number and expiry from the chip. */
@Composable
fun rememberCardTap(onRead: (CardReader.Result) -> Unit): TapState {
    val ctx = LocalContext.current
    val activity = ctx as? android.app.Activity
    val adapter = remember { android.nfc.NfcAdapter.getDefaultAdapter(ctx) }
    var state by remember { mutableStateOf(if (adapter == null) TapState.Unavailable else if (!adapter.isEnabled) TapState.Off else TapState.Waiting) }
    val latest = androidx.compose.runtime.rememberUpdatedState(onRead)
    androidx.compose.runtime.DisposableEffect(adapter, activity) {
        if (adapter != null && adapter.isEnabled && activity != null) {
            val main = android.os.Handler(android.os.Looper.getMainLooper())
            adapter.enableReaderMode(activity, { tag ->
                val dep = android.nfc.tech.IsoDep.get(tag)
                main.post { state = TapState.Reading }
                val result = dep?.let { runCatching { CardReader.read(it) }.getOrNull() }
                main.post {
                    if (result != null) { latest.value(result); state = TapState.Read } else state = TapState.Failed
                }
            }, android.nfc.NfcAdapter.FLAG_READER_NFC_A or android.nfc.NfcAdapter.FLAG_READER_NFC_B or android.nfc.NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK, null)
        }
        onDispose { if (adapter != null && activity != null) runCatching { adapter.disableReaderMode(activity) } }
    }
    return state
}

@Composable
fun TapHint(state: TapState, tint: Color) {
    if (state == TapState.Unavailable) return
    val (text, color) = when (state) {
        TapState.Off -> "Turn on NFC in Settings to add a card by tapping it" to LocalContentColor().copy(alpha = 0.6f)
        TapState.Waiting -> "Tap your contactless card on the back of the phone to fill this in" to LocalContentColor()
        TapState.Reading -> "Reading the card… keep it still" to tint
        TapState.Read -> "Card read — add the security code and name" to hex(0x34C759)
        else -> "Couldn't read that card. Hold it flat on the back for a second" to hex(0xFF9F0A)
    }
    Row(Modifier.fillMaxWidth().glass(RoundedCornerShape(16.dp), LocalDark.current, tint.copy(alpha = 0.25f), strong = true).padding(14.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.Filled.Nfc, null, tint = if (state == TapState.Read) hex(0x34C759) else tint, modifier = Modifier.size(22.dp))
        Spacer(Modifier.width(10.dp))
        Text(text, fontSize = 13.sp, color = color)
    }
}
