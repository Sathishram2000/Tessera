package app.tessera.android

import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.alpha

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

/** Comic modal that slides up from the bottom: caption tag, fields, CANCEL / SAVE!. */
@Composable
fun FormPanel(title: String, tint: Color, canSave: Boolean, saveLabel: String = "Save!", onSave: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    val app = LocalApp.current
    val dark = LocalDark.current
    Column(
        Modifier.fillMaxWidth().imePadding().background(Comic.bg(dark))
            .drawBehind { drawRect(Comic.ink, size = androidx.compose.ui.geometry.Size(size.width, 3.dp.toPx())) }
            .navigationBarsPadding().verticalScroll(rememberScrollState()),
    ) {
        Tag(title, tint, Modifier.padding(top = 3.dp))
        Column(Modifier.padding(start = 18.dp, end = 22.dp, top = 14.dp, bottom = 18.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            content()
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                ComicButton("Cancel", Comic.paper(dark), Modifier.weight(1f)) { app.sheet = null }
                ComicButton(saveLabel, tint, Modifier.weight(1f).alpha(if (canSave) 1f else 0.45f), enabled = canSave) { onSave(); app.sheet = null }
            }
        }
    }
}

/** Labelled field: ink box that switches to the section colour, with a thick underline, while focused. */
@Composable
fun ComicField(
    label: String, value: String, onChange: (String) -> Unit, tint: Color, prompt: String = "", mono: Boolean = false,
    secure: Boolean = false, keyboard: KeyboardType = KeyboardType.Text, modifier: Modifier = Modifier, trailing: @Composable (() -> Unit)? = null,
) {
    var focused by remember { mutableStateOf(false) }
    Column(modifier) {
        Text(label.uppercase(), fontFamily = Display, fontSize = 14.sp, color = LocalContentColor().copy(alpha = 0.7f))
        Spacer(Modifier.height(6.dp))
        Row(
            Modifier.fillMaxWidth().background(Comic.paper(LocalDark.current), Comic.shape)
                .border(2.dp, Comic.ink, Comic.shape)
                .drawBehind { if (focused) drawRect(tint, topLeft = androidx.compose.ui.geometry.Offset(0f, size.height - 4.dp.toPx()), size = androidx.compose.ui.geometry.Size(size.width, 4.dp.toPx())) }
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
    FormPanel(if (initial.number.isEmpty()) "New card" else "Edit card", tint, c.digits.length >= 12, onSave = {
        app.store.update { v -> v.copy(cards = if (v.cards.any { it.id == c.id }) v.cards.map { if (it.id == c.id) c else it } else v.cards + c) }
        app.openId = c.id; app.route = Route.Cards
    }) {
        Box(Modifier.fillMaxWidth().padding(end = 5.dp), contentAlignment = Alignment.Center) { ComicCard(c, 290.dp, revealed = true) }
        TapHint(nfc, tint)
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
            Comic.cardFills.forEachIndexed { i, f ->
                Box(Modifier.padding(5.dp).size(34.dp).comic(f, if (c.style == i) 0.dp else 3.dp, border = if (c.style == i) 3.5.dp else 2.dp).clickable { c = c.copy(style = i) })
            }
        }
        ComicField("Nickname", c.nickname, { c = c.copy(nickname = it) }, tint, "Travel card")
        ComicField("Name on card", c.holder, { c = c.copy(holder = it) }, tint, "As printed")
        ComicField("Card number", c.number, { c = c.copy(number = it) }, tint, "4242 4242 4242 4242", mono = true, keyboard = KeyboardType.Number)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ComicField("Expires", c.expiry, { c = c.copy(expiry = it) }, tint, "MM/YY", mono = true, modifier = Modifier.weight(1f))
            ComicField("Security code", c.cvv, { c = c.copy(cvv = it) }, tint, "123", mono = true, secure = true, keyboard = KeyboardType.NumberPassword, modifier = Modifier.weight(1f))
        }
    }
}

@Composable
fun LoginForm(initial: Login) {
    val app = LocalApp.current
    var l by remember { mutableStateOf(initial) }
    var show by remember { mutableStateOf(false) }
    val tint = Route.Passwords.tint
    FormPanel(if (initial.site.isEmpty()) "New key" else "Edit key", tint, l.site.isNotBlank() && l.password.isNotEmpty(), onSave = {
        val saved = l.copy(updated = System.currentTimeMillis().toDouble())
        app.store.update { v -> v.copy(logins = if (v.logins.any { it.id == saved.id }) v.logins.map { if (it.id == saved.id) saved else it } else v.logins + saved) }
        app.openId = saved.id; app.route = Route.Passwords
    }) {
        ComicField("Website or app", l.site, { l = l.copy(site = it) }, tint, "github.com")
        ComicField("Username or email", l.username, { l = l.copy(username = it) }, tint, "you@example.com", keyboard = KeyboardType.Email)
        ComicField("Password", l.password, { l = l.copy(password = it) }, tint, "", mono = true, secure = !show) {
            Icon(if (show) Icons.Filled.VisibilityOff else Icons.Filled.Visibility, null, tint = LocalContentColor().copy(alpha = 0.6f),
                modifier = Modifier.size(20.dp).clickable { show = !show })
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            ComicButton("Generate", tint, icon = Icons.Filled.AutoAwesome) { l = l.copy(password = Strength.generate()); show = true }
            Spacer(Modifier.weight(1f))
            if (l.password.isNotEmpty()) Segments(Strength.score(l.password))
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
    FormPanel("New code", tint, valid, "Add code!", onSave = {
        app.store.update { v -> v.copy(otps = v.otps + draft) }
        app.openId = draft.id; app.route = Route.Codes
    }) {
        Panel(Modifier.fillMaxWidth(), Comic.yellow, draft.issuer.ifEmpty { "Your code" }, Comic.yellow) {
            Text(if (valid) TOTP.code(draft.secret, app.now, draft.digits, draft.period)?.let(::spaced) ?: "––– –––" else "––– –––", Modifier.fillMaxWidth(),
                fontFamily = Display, fontSize = 46.sp, color = Comic.ink, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        }
        Row(Modifier.fillMaxWidth().comic(Comic.paper(LocalDark.current), 3.dp).padding(4.dp)) {
            listOf(true to "Setup link", false to "Setup key").forEach { (link, label) ->
                Box(Modifier.weight(1f).background(if (byLink == link) tint else Color.Transparent, Comic.shape)
                    .clickable { byLink = link }.padding(vertical = 9.dp), contentAlignment = Alignment.Center) {
                    Text(label.uppercase(), fontSize = 15.sp, fontFamily = Display, color = if (byLink == link) Comic.ink else LocalContentColor().copy(alpha = 0.6f))
                }
            }
        }
        if (byLink) {
            ComicField("Setup link", uri, { uri = it }, tint, "otpauth://totp/…", mono = true)
            Row(verticalAlignment = Alignment.CenterVertically) {
                ComicButton("Paste", Comic.paper(LocalDark.current), icon = Icons.Filled.ContentPaste) {
                    val cm = ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    cm.primaryClip?.getItemAt(0)?.text?.toString()?.trim()?.let { uri = it }
                }
                Spacer(Modifier.width(12.dp))
                if (uri.isNotEmpty()) Text(if (parsed == null) "Not a valid otpauth:// link" else "Link recognised", fontSize = 12.sp,
                    fontFamily = Display, color = if (parsed == null) Comic.pink else LocalContentColor())
            }
        } else {
            ComicField("Issuer", acc.issuer, { acc = acc.copy(issuer = it) }, tint, "GitHub")
            ComicField("Account", acc.account, { acc = acc.copy(account = it) }, tint, "you@example.com")
            ComicField("Setup key", acc.secret, { acc = acc.copy(secret = it) }, tint, "JBSW Y3DP EHPK 3PXP", mono = true, secure = !showKey) {
                Icon(if (showKey) Icons.Filled.VisibilityOff else Icons.Filled.Visibility, null, tint = LocalContentColor().copy(alpha = 0.6f),
                    modifier = Modifier.size(20.dp).clickable { showKey = !showKey })
            }
            if (acc.secret.isNotEmpty() && TOTP.base32(acc.secret) == null)
                Bubble("Setup keys use only letters A–Z and digits 2–7", fill = Comic.pink)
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
        TapState.Reading -> "Reading the card… keep it still" to LocalContentColor()
        TapState.Read -> "Card read — add the security code and name" to LocalContentColor()
        else -> "Couldn't read that card. Hold it flat on the back for a second" to LocalContentColor()
    }
    Row(Modifier.fillMaxWidth().comic(if (state == TapState.Failed) Comic.yellow else Comic.paper(LocalDark.current), 3.dp).padding(14.dp),
        verticalAlignment = Alignment.CenterVertically) {
        LetterBadge(if (state == TapState.Read) "✓" else "N", if (state == TapState.Read) Comic.teal else tint, 32.dp)
        Spacer(Modifier.width(10.dp))
        Text(text, fontSize = 13.sp, color = color)
    }
}
