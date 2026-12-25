package app.tessera.android

import android.content.ClipboardManager
import android.content.Context
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import kotlinx.coroutines.launch
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp

/** Bill Lense's bottom sheet: grip, title, close; drag its top down to dismiss. */
@Composable
fun SheetFrame(title: String, content: @Composable ColumnScope.() -> Unit) {
    val app = LocalApp.current
    val scope = rememberCoroutineScope()
    val drag = remember { Animatable(0f) }
    Column(
        Modifier.statusBarsPadding().padding(top = 24.dp).graphicsLayer { translationY = drag.value }.fillMaxWidth()
            .clip(RoundedCornerShape(topStart = 34.dp, topEnd = 34.dp)).background(DS.sheet).imePadding().navigationBarsPadding().padding(horizontal = 20.dp),
    ) {
        Column(Modifier.pointerInput(Unit) {
            detectVerticalDragGestures(onDragEnd = { if (drag.value > 80.dp.toPx()) app.sheet = null else scope.launch { drag.animateTo(0f, springy(380f, 28f)) } }) { _, dy ->
                scope.launch { drag.snapTo((drag.value + dy * 0.7f).coerceAtLeast(0f)) }
            }
        }) {
            Box(Modifier.align(Alignment.CenterHorizontally).padding(top = 10.dp, bottom = 12.dp).size(44.dp, 5.dp).background(DS.muted.copy(alpha = 0.45f), CircleShape))
            Row(Modifier.padding(bottom = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                T(title, 22, 700, Modifier.weight(1f).padding(start = 4.dp).semantics { heading() })
                CircleIcon(Ico.x, DS.muted.copy(alpha = 0.18f), DS.text, 44.dp, 18.dp, Modifier.press(0.9f) { app.sheet = null }, "Close")
            }
        }
        Column(Modifier.verticalScroll(rememberScrollState()).padding(bottom = 20.dp), verticalArrangement = Arrangement.spacedBy(14.dp), content = content)
    }
}

@Composable
private fun FormSheet(title: String, canSave: Boolean, saveLabel: String = "Save", onSave: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    val app = LocalApp.current
    SheetFrame(title) {
        content()
        Row(Modifier.padding(top = 4.dp), Arrangement.spacedBy(10.dp)) {
            GhostButton("Cancel") { app.sheet = null }
            SolidButton(saveLabel, modifier = Modifier.weight(1f), enabled = canSave) { app.sheet = null; onSave() }
        }
    }
}

/** Two-column choices; the picked one turns black with a lime note. */
@Composable
private fun Choices(options: List<Triple<Route?, String, String>>, picked: (Route?) -> Boolean, onPick: (Route?) -> Unit) {
    options.chunked(2).forEach { pair ->
        Row(Modifier.height(IntrinsicSize.Max), Arrangement.spacedBy(10.dp)) {
            pair.forEach { (route, name, note) ->
                val on = picked(route)
                val fill by animateColorAsState(if (on) (if (LocalDark.current) Color.White else DS.ink) else DS.field, label = "choice")
                val ink = if (on) (if (LocalDark.current) DS.ink else Color.White) else DS.text
                Row(Modifier.weight(1f).press(0.95f) { onPick(route) }.semantics { selected = on }.fillMaxHeight().background(fill, RoundedCornerShape(24.dp)).padding(12.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
                    CircleIcon(route?.icon ?: Ico.dots, if (on) DS.lime else DS.blue, if (on) DS.ink else Color.White, 44.dp, 21.dp)
                    Column { T(name, 16, 700, color = ink); T(note, 13, 500, color = ink.copy(alpha = 0.65f)) }
                }
            }
            if (pair.size == 1) Spacer(Modifier.weight(1f))
        }
    }
}

@Composable
fun AddSheet() {
    val app = LocalApp.current
    SheetFrame("What are you adding?") {
        Choices(listOf(Triple(Route.Notes, "Note", "Write it down"), Triple(Route.Cards, "Card", "Type or tap it"), Triple(Route.Passwords, "Key", "Site login"), Triple(Route.Codes, "Code", "Two-step login")), { false }) { app.add(it!!) }
    }
}

@Composable
fun FilterSheet(s: Sheet.Filter) {
    val app = LocalApp.current
    var pick by remember { mutableStateOf(s.current) }
    SheetFrame("Show") {
        Choices(listOf<Triple<Route?, String, String>>(Triple(null, "Everything", "${app.store.vault.count} items")) + Route.entries.map { Triple(it, it.title, it.counted(it.count(app.store.vault))) }, { it == pick }) { pick = it }
        Row(Modifier.padding(top = 4.dp), Arrangement.spacedBy(10.dp)) {
            GhostButton("Reset") { pick = null }
            SolidButton("Apply", modifier = Modifier.weight(1f)) { app.sheet = null; s.onApply(pick) }
        }
    }
}

@Composable
fun CardForm(initial: Card) {
    val app = LocalApp.current
    var c by remember { mutableStateOf(initial) }
    val nfc = rememberCardTap { r -> c = c.copy(number = r.number.chunked(4).joinToString(" "), expiry = r.expiry, holder = c.holder.ifBlank { r.holder }) }
    FormSheet(if (initial.number.isEmpty()) "New card" else "Edit card", c.digits.length >= 12, onSave = {
        val c = c.copy(updated = System.currentTimeMillis().toDouble())
        app.store.update { v -> v.copy(cards = if (v.cards.any { it.id == c.id }) v.cards.map { if (it.id == c.id) c else it } else v.cards + c) }
        app.show(Route.Cards, c.id)
    }) {
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { PaymentCard(c, 300.dp, revealed = true) }
        TapHint(nfc)
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
            cardStyles.forEachIndexed { i, (fill, ink) ->
                val picked = Math.floorMod(c.style, cardStyles.size) == i
                Box(Modifier.padding(4.dp).press(0.88f) { c = c.copy(style = i) }.size(44.dp).background(fill, CircleShape)
                    .border(1.dp, DS.muted.copy(alpha = 0.4f), CircleShape).semantics { selected = picked; contentDescription = "Card colour ${i + 1}" }, contentAlignment = Alignment.Center) {
                    if (picked) Icon(Ico.check, null, Modifier.size(22.dp), tint = ink)
                }
            }
        }
        Field("Nickname", c.nickname, { c = c.copy(nickname = it) }, "Travel card")
        Field("Name on card", c.holder, { c = c.copy(holder = it) }, "As printed")
        Field("Card number", c.number, { c = c.copy(number = it) }, "4242 4242 4242 4242", mono = true, keyboard = KeyboardType.Number)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Field("Expires", c.expiry, { c = c.copy(expiry = it) }, "MM/YY", mono = true, modifier = Modifier.weight(1f))
            Field("Security code", c.cvv, { c = c.copy(cvv = it) }, "123", mono = true, secure = true, keyboard = KeyboardType.NumberPassword, modifier = Modifier.weight(1f))
        }
    }
}

@Composable
fun LoginForm(initial: Login) {
    val app = LocalApp.current
    var l by remember { mutableStateOf(initial) }
    var show by remember { mutableStateOf(false) }
    FormSheet(if (initial.site.isEmpty()) "New key" else "Edit key", l.site.isNotBlank() && l.password.isNotEmpty(), onSave = {
        val saved = l.copy(updated = System.currentTimeMillis().toDouble())
        app.store.update { v -> v.copy(logins = if (v.logins.any { it.id == saved.id }) v.logins.map { if (it.id == saved.id) saved else it } else v.logins + saved) }
        app.show(Route.Passwords, saved.id)
    }) {
        Field("Website or app", l.site, { l = l.copy(site = it) }, "github.com")
        Field("Username or email", l.username, { l = l.copy(username = it) }, "you@example.com", keyboard = KeyboardType.Email)
        Field("Password", l.password, { l = l.copy(password = it) }, "", mono = true, secure = !show) {
            RevealButton(show, "password") { show = !show }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            PillButton("Generate", DS.lime, DS.ink) { l = l.copy(password = Strength.generate()); show = true }
            Spacer(Modifier.weight(1f))
            if (l.password.isNotEmpty()) StrengthMeter(Strength.score(l.password))
        }
    }
}

@Composable
fun CodeForm() {
    val app = LocalApp.current
    val ctx = LocalContext.current
    var mode by remember { mutableStateOf("Scan") }
    var problem by remember { mutableStateOf<String?>(null) }
    var uri by remember { mutableStateOf("") }
    var acc by remember { mutableStateOf(OTPAccount()) }
    var showKey by remember { mutableStateOf(false) }
    val parsed = if (mode != "Key") TOTP.parse(uri) else null
    val draft = parsed ?: acc
    val valid = if (mode != "Key") parsed != null else TOTP.base32(acc.secret) != null
    FormSheet("New code", valid, "Add code", onSave = {
        app.store.update { v -> v.copy(otps = v.otps + draft) }
        app.show(Route.Codes, draft.id)
    }) {
        On(Color.White) {
            Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(26.dp)).silk(Color(0xFF0D0D0D)).padding(horizontal = 24.dp, vertical = 20.dp)) {
                T(draft.issuer.ifEmpty { "Your code" }, 16, 500, color = Color(0xFFC9C9C9))
                T(if (valid) TOTP.code(draft.secret, app.now, draft.digits, draft.period)?.let(::spaced) ?: "––– –––" else "––– –––", 40, 700)
            }
        }
        Row(Modifier.fillMaxWidth().background(DS.field, CircleShape).padding(5.dp)) {
            listOf("Scan", "Link", "Key").forEach { label ->
                val on = mode == label
                val fill by animateColorAsState(if (on) DS.blue else DS.blue.copy(alpha = 0f), label = "tab")
                Box(Modifier.weight(1f).press { mode = label }.heightIn(min = 46.dp).background(fill, CircleShape).semantics { selected = on }, contentAlignment = Alignment.Center) {
                    T(label, 16, 700, color = if (on) Color.White else DS.text)
                }
            }
        }
        if (mode == "Scan") {
            if (parsed == null) {
                QrScanner { text ->
                    if (TOTP.parse(text) != null) { uri = text; problem = null }
                    else problem = if (text.startsWith("otpauth-migration:", ignoreCase = true)) "That's a Google Authenticator export. Scan the code the website shows instead."
                        else "That QR code isn't a 2FA code Tessera can use."
                }
                problem?.let { Notice(it, DS.red, Color.White) } ?: Notice("On the website, turn on two-factor login and choose authenticator app. Point the camera at the QR code it shows.")
            } else {
                Notice(listOf(parsed.issuer, parsed.account).filter { it.isNotEmpty() }.joinToString(" · ").ifEmpty { "Code found" }, DS.lime, DS.ink)
                PillButton("Scan again", DS.field, DS.text) { uri = "" }
            }
        } else if (mode == "Link") {
            Field("Setup link", uri, { uri = it }, "otpauth://totp/…", mono = true)
            Row(verticalAlignment = Alignment.CenterVertically) {
                PillButton("Paste", DS.lime, DS.ink) {
                    val cm = ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    cm.primaryClip?.getItemAt(0)?.text?.toString()?.trim()?.let { uri = it }
                }
                Spacer(Modifier.width(12.dp))
                if (uri.isNotEmpty()) { if (parsed == null) Chip("Not a valid otpauth:// link", DS.red, Color.White) else Chip("Link recognised") }
            }
        } else {
            Field("Issuer", acc.issuer, { acc = acc.copy(issuer = it) }, "GitHub")
            Field("Account", acc.account, { acc = acc.copy(account = it) }, "you@example.com")
            Field("Setup key", acc.secret, { acc = acc.copy(secret = it) }, "JBSW Y3DP EHPK 3PXP", mono = true, secure = !showKey) {
            RevealButton(showKey, "setup key") { showKey = !showKey }
            }
            if (acc.secret.isNotEmpty() && TOTP.base32(acc.secret) == null)
                Notice("Setup keys use only letters A–Z and digits 2–7", DS.red, Color.White)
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
fun TapHint(state: TapState) {
    val text = when (state) {
        TapState.Unavailable -> return
        TapState.Off -> "Turn on NFC in Settings to add a card by tapping it"
        TapState.Waiting -> "Tap your contactless card on the back of the phone to fill this in"
        TapState.Reading -> "Reading the card… keep it still"
        TapState.Read -> "Card read. Add the security code and name"
        TapState.Failed -> "Couldn't read that card. Hold it flat on the back for a second"
    }
    val failed = state == TapState.Failed
    Row(Modifier.fillMaxWidth().background(if (failed) DS.amber else DS.field, RoundedCornerShape(30.dp)).padding(6.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        CircleIcon(if (state == TapState.Read) Ico.check else Ico.tap, if (state == TapState.Read) DS.lime else DS.blue, if (state == TapState.Read) DS.ink else Color.White, 46.dp, 23.dp,
            if (state == TapState.Reading) Modifier.pulse(DS.blue) else Modifier)
        T(text, 14, 600, Modifier.weight(1f).padding(end = 10.dp), if (failed) DS.ink else DS.text, 3)
    }
}

@Composable
private fun PillButton(text: String, fill: Color, ink: Color, onClick: () -> Unit) =
    Box(Modifier.press(0.92f, onClick = onClick).heightIn(min = 46.dp).background(fill, CircleShape).padding(horizontal = 20.dp), contentAlignment = Alignment.Center) { T(text, 15, 700, color = ink) }
