package app.tessera.android

import androidx.activity.compose.BackHandler
import androidx.compose.animation.*
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalTextStyle
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

// One item, on Bill Lense's black editor screen: header, big figure with the turning star, pill rows, action bar.

@Composable
fun DetailScreen(p: Page.Detail) {
    val app = LocalApp.current
    val v = app.store.vault
    val found: Any? = when (p.route) {
        Route.Notes -> v.notes.firstOrNull { it.id == p.id }
        Route.Cards -> v.cards.firstOrNull { it.id == p.id }
        Route.Passwords -> v.logins.firstOrNull { it.id == p.id }
        Route.Codes -> v.otps.firstOrNull { it.id == p.id }
    }
    val last = remember { mutableStateOf(found) }   // still drawn while the page slides away after a delete
    if (found != null) last.value = found
    Box(Modifier.fillMaxSize().background(DS.ink)) {
        when (val x = last.value) {
            is Note -> NoteDetail(x)
            is Card -> CardDetail(x)
            is Login -> KeyDetail(x, x.id in v.reusedIds)
            is OTPAccount -> CodeDetail(x)
        }
    }
}

@Composable
private fun DetailPage(title: String, kind: String, onDelete: () -> Unit, onEdit: (() -> Unit)? = null, bar: @Composable () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    val app = LocalApp.current
    Column(Modifier.fillMaxSize().safeDrawingPadding().padding(start = 22.dp, end = 22.dp, top = 14.dp, bottom = 14.dp)) {
        TopBar(title, { IconButton(Ico.back, "Back", dark = true, outline = true) { app.back() } }) {
            if (onEdit != null) IconButton(Ico.edit, "Edit", dark = true, onClick = onEdit)
            IconButton(Ico.trash, "Delete", dark = true) { app.confirm = Confirm("Delete this $kind?", "\"$title\" will be gone for good.") { app.back(); onDelete() } }
        }
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(bottom = 16.dp), verticalArrangement = Arrangement.spacedBy(10.dp), content = content)
        bar()
    }
}

/** Caption over the big figure, with the star beside it. */
@Composable
private fun Headline(caption: String, starred: Boolean = true, content: @Composable () -> Unit) {
    Box(Modifier.enter(100).fillMaxWidth().padding(bottom = 12.dp)) {
        Column { T(caption, 19, 500, Modifier.padding(end = 60.dp), Color(0xFFC9C9C9)); content() }
        if (starred) Star(34.dp, Modifier.align(Alignment.TopEnd).padding(end = 6.dp, top = 2.dp))
    }
}

/** Rows rise in one after another. */
private fun line(i: Int) = Modifier.enter(250 + i * 50, 450, 30.dp, from = 0.96f)

@Composable
private fun CodeDetail(a: OTPAccount) {
    val app = LocalApp.current
    val left = TOTP.secondsLeft(a.period, app.now)
    val code = TOTP.code(a.secret, app.now, a.digits, a.period)
    val next = TOTP.code(a.secret, app.now + a.period * 1000L, a.digits, a.period)
    val copy = { code?.let { app.copy(it, "${a.issuer} code") }; Unit }
    DetailPage(a.issuer.ifEmpty { "Account" }, "code", { app.store.update { v -> v.copy(otps = v.otps.filter { it.id != a.id }) } }, bar = {
        ActionBar("Copy code", Ico.copy, "Copy code", left = { TimerRing(left, a.period, Modifier.padding(6.dp), width = 4.dp); T("$left", 24, 700, color = Color.White) }, onAction = copy)
    }) {
        Headline("New code in ${left}s") {
            AnimatedContent(code?.let(::spaced) ?: "––– –––", Modifier.press(0.97f, onClick = copy), label = "code",
                transitionSpec = { (slideInVertically(eased(500)) { it } + fadeIn()) togetherWith (slideOutVertically(eased(400)) { -it } + fadeOut()) }) { T(it, if (it.length > 7) 50 else 60, 700, spacing = (-1).sp) }
        }
        // the seconds left, as a barcode losing its bars
        Row(line(0).fillMaxWidth().height(54.dp).background(Color(0xFF2A2A2A), RoundedCornerShape(27.dp)).padding(horizontal = 24.dp, vertical = 12.dp), Arrangement.SpaceBetween) {
            repeat(38) { k ->
                val c by animateColorAsState(if (k < 38f * left / a.period) (if (left <= 5) DS.amber else DS.lime) else Color(0xFF4A4A4A), label = "bar")
                Box(Modifier.fillMaxHeight().width(((k * 7 + 4) % 3 + 2).dp).background(c, RoundedCornerShape(1.dp)))
            }
        }
        DetailRow(Ico.clock, "Next code", next?.let(::spaced) ?: "—", line(1))
        DetailRow(Ico.note, "Account", a.account, line(2)) { if (a.account.isNotEmpty()) RowButton(Ico.copy, "Copy account") { app.copy(a.account, "Account", false) } }
        DetailRow(Ico.flip, "Refreshes", "Every ${a.period} seconds · ${a.digits} digits", line(3))
    }
}

@Composable
private fun KeyDetail(l: Login, reused: Boolean) {
    val app = LocalApp.current
    val score = Strength.score(l.password); val weak = Strength.isWeak(l.password)
    var shown by remember(l.id) { mutableStateOf(false) }
    DetailPage(l.site, "key", { app.store.update { v -> v.copy(logins = v.logins.filter { it.id != l.id }) } }, { app.sheet = Sheet.LoginEdit(l) }, bar = {
        ActionBar("Copy password", Ico.copy, "Copy password", onLeft = { shown = !shown }, leftLabel = if (shown) "Hide password" else "Show password",
            left = { Icon(if (shown) Ico.eyeOff else Ico.eye, null, Modifier.size(28.dp), tint = Color.White) }) { app.copy(l.password, "Password") }
    }) {
        Headline("Password strength") { T(if (weak) strengthWord(score) else if (reused) "Reused" else strengthWord(score), 48, 700, spacing = (-1).sp) }
        DetailRow(Ico.note, "Username", l.username, line(0)) { if (l.username.isNotEmpty()) RowButton(Ico.copy, "Copy username") { app.copy(l.username, "Username", false) } }
        DetailRow(Ico.key, "Password", if (shown) l.password else "•".repeat(12), line(1), mono = shown, ink = if (shown) DS.lime else Color.White, lines = 3)
        DetailRow(Ico.shield, "Time to crack", if (weak) "Easy to guess" else Strength.crackTime(l.password), line(2))
        DetailRow(Ico.clock, "Last changed", relativeDay(l.updated), line(3))
        if (weak || reused) Column(line(4).fillMaxWidth().background(Color(0xFF2A1F00), RoundedCornerShape(24.dp)).padding(horizontal = 18.dp, vertical = 14.dp)) {
            T(if (weak) "This password is easy to guess" else "You use this password twice", 16, 700, color = DS.amber)
            T("Tap the pencil and generate a strong one, then change it on ${l.site} too.", 14, 500, Modifier.padding(top = 2.dp), Color(0xFFC9BFA8), 4)
        }
    }
}

@Composable
private fun CardDetail(c: Card) {
    val app = LocalApp.current
    val ctx = LocalContext.current
    var flipped by remember(c.id) { mutableStateOf(false) }
    var number by remember(c.id) { mutableStateOf(false) }
    var cvv by remember(c.id) { mutableStateOf(false) }
    val angle by animateFloatAsState(if (flipped) 180f else 0f, springy(120f, 15f), label = "flip")
    DetailPage(c.nickname.ifEmpty { c.brand }, "card", { app.store.update { v -> v.copy(cards = v.cards.filter { it.id != c.id }) } }, { app.sheet = Sheet.CardEdit(c) }, bar = {
        ActionBar("Copy card number", Ico.copy, "Copy card number", onLeft = { flipped = !flipped }, leftLabel = "Flip the card", left = { Icon(Ico.flip, null, Modifier.size(28.dp), tint = Color.White) }) { app.copy(c.digits, "Card number") }
    }) {
        BoxWithConstraints(Modifier.fillMaxWidth().padding(bottom = 12.dp).enter(100, 700, from = 0.94f), Alignment.Center) {
            val w = minOf(maxWidth, 400.dp)
            Box(Modifier.clickable(remember { MutableInteractionSource() }, null, onClickLabel = "Flip the card") { flipped = !flipped }.graphicsLayer { rotationY = angle; cameraDistance = 14f * density }) {
                if (angle <= 90f) PaymentCard(c, w, revealed = number) else Box(Modifier.graphicsLayer { rotationY = 180f }) { PaymentCard(c, w, back = true, revealed = cvv) }
            }
        }
        DetailRow(Ico.card, "Card number", if (number) c.grouped else "•••• •••• •••• ${c.last4}", line(0)) { RowButton(if (number) Ico.eyeOff else Ico.eye, if (number) "Hide card number" else "Show card number") { number = !number } }
        DetailRow(Ico.note, "Name on card", c.holder, line(1)) { RowButton(Ico.copy, "Copy name") { app.copy(c.holder, "Name", false) } }
        DetailRow(Ico.clock, "Expires", c.expiry, line(2)) { RowButton(Ico.copy, "Copy expiry") { app.copy(c.expiry, "Expiry", false) } }
        DetailRow(Ico.shield, "Security code", if (cvv) c.cvv else "•••", line(3)) {
            RowButton(if (cvv) Ico.eyeOff else Ico.eye, if (cvv) "Hide security code" else "Show security code") { cvv = !cvv }
            RowButton(Ico.copy, "Copy security code") { app.copy(c.cvv, "CVV") }
        }
        DashedButton("Open Google Wallet", Ico.tap, line(4)) {
            // real tap-to-pay needs the bank to issue the card into Google Wallet; we hand over there with the number copied
            app.copy(c.digits, "Card number")
            openGoogleWallet(ctx)
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun NoteDetail(note: Note) {
    val app = LocalApp.current
    var title by remember(note.id) { mutableStateOf(note.title) }
    var body by remember(note.id) { mutableStateOf(note.body) }
    fun save() = app.store.update { v -> v.copy(notes = v.notes.map { if (it.id == note.id && (it.title != title || it.body != body)) it.copy(title = title, body = body, updated = System.currentTimeMillis().toDouble()) else it }) }
    fun remove() = app.store.update { v -> v.copy(notes = v.notes.filter { it.id != note.id }) }
    fun leave() { app.back(); if (title.isBlank() && body.isBlank()) remove() }
    BackHandler(app.confirm == null && app.sheet == null) { leave() }
    val typing = WindowInsets.isImeVisible
    Column(Modifier.fillMaxSize().safeDrawingPadding().padding(start = 22.dp, end = 22.dp, top = 14.dp, bottom = 14.dp)) {
        TopBar("Note", { IconButton(Ico.back, "Back", dark = true, outline = true) { leave() } }) {
            IconButton(Ico.trash, "Delete", dark = true) { app.confirm = Confirm("Delete this note?", "\"${title.ifEmpty { "Untitled" }}\" will be gone for good.") { app.back(); remove() } }
        }
        Headline("Last edited · ${relativeDay(note.updated)}", starred = !typing) {
            val focus = remember { FocusRequester() }
            LaunchedEffect(note.id) { if (note.title.isEmpty() && note.body.isEmpty()) { kotlinx.coroutines.delay(500); runCatching { focus.requestFocus() } } }
            Box(Modifier.padding(top = 4.dp)) {
                if (title.isEmpty()) T("Title", 34, 700, color = Color(0xFF777777))
                TextInput(title, { title = it; save() }, Modifier.fillMaxWidth().semantics { contentDescription = "Title" }.focusRequester(focus),
                    LocalTextStyle.current.merge(TextStyle(fontSize = 34.sp, fontWeight = FontWeight.Bold, color = Color.White, letterSpacing = (-0.5).sp)), singleLine = true, cursorBrush = SolidColor(DS.lime))
            }
        }
        BoxWithConstraints(line(0).weight(1f).fillMaxWidth().background(Color(0xFF1E1E1E), RoundedCornerShape(30.dp))) { Box(Modifier.verticalScroll(rememberScrollState()).padding(20.dp)) {
            val style = LocalTextStyle.current.merge(TextStyle(fontSize = 18.sp, lineHeight = 29.sp, fontWeight = FontWeight.Medium, color = Color.White))
            if (body.isEmpty()) androidx.compose.material3.Text("Start typing… (try 12*3+4=)", style = style, color = Color(0xFF777777))
            // as tall as the box, so a tap anywhere starts typing
            TextInput(body, { body = it; save() }, Modifier.fillMaxWidth().heightIn(min = this@BoxWithConstraints.maxHeight - 40.dp).semantics { contentDescription = "Note" }, style, cursorBrush = SolidColor(DS.lime), transform = { v ->
                // typed "=" after some arithmetic → write the answer after it, caret after the answer
                if (v.selection.collapsed && v.text.length == body.length + 1)
                    Calc.afterEquals(v.text, v.selection.start - 1)?.let { (t, c) -> TextFieldValue(t, TextRange(c)) } ?: v
                else v
            })
        } }
        AnimatedVisibility(!typing, enter = expandVertically(eased(350)) + fadeIn(), exit = shrinkVertically(eased(250)) + fadeOut()) {
            val words = body.split(Regex("\\s+")).count { it.isNotEmpty() }
            ActionBar("Saved · ${body.length} characters", Ico.check, "Done", Modifier.padding(top = 14.dp), left = {
                Column(horizontalAlignment = Alignment.CenterHorizontally) { T("$words", 22, 700, color = Color.White); T(if (words == 1) "word" else "words", 12, 600, color = DS.dim) }
            }) { leave() }
        }
    }
}

private const val WALLET = "com.google.android.apps.walletnfcrel"

/** Opens Google Wallet, or its Play Store page if it isn't installed. */
fun openGoogleWallet(ctx: android.content.Context) {
    val launch = ctx.packageManager.getLaunchIntentForPackage(WALLET)
    val intent = launch ?: android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse("market://details?id=$WALLET"))
    intent.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
    runCatching { ctx.startActivity(intent) }
}
