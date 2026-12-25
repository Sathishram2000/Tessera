package app.tessera.android

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.ContentPaste
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Fingerprint
import androidx.compose.material.icons.filled.QrCode2
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VisibilityOff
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
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.isCtrlPressed
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.type
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Window
import androidx.compose.ui.window.application
import androidx.compose.ui.window.rememberWindowState
import com.google.zxing.BarcodeFormat
import com.google.zxing.EncodeHintType
import com.google.zxing.qrcode.QRCodeWriter
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.awt.Toolkit
import java.awt.datatransfer.DataFlavor
import java.awt.datatransfer.StringSelection
import java.awt.event.WindowEvent
import java.awt.event.WindowFocusListener
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

// MARK: State

sealed interface DSheet {
    data class CardEdit(val card: Card) : DSheet
    data class LoginEdit(val login: Login) : DSheet
    data object Code : DSheet
    data object Sync : DSheet
}

/** Navigation, selection and actions for the Windows app (the twin of the Mac's UIState). */
class DeskState {
    val store = DeskStore()
    var locked by mutableStateOf(true)
    var route by mutableStateOf(Route.Home)
    var note by mutableStateOf<String?>(null)
    var card by mutableStateOf<String?>(null)
    var login by mutableStateOf<String?>(null)
    var code by mutableStateOf<String?>(null)
    var query by mutableStateOf("")
    var sheet by mutableStateOf<DSheet?>(null)
    var toast by mutableStateOf<String?>(null)
    var now by mutableLongStateOf(System.currentTimeMillis())

    fun go(r: Route, id: String? = null) {
        route = r; query = ""
        when (r) { Route.Notes -> note = id ?: note; Route.Cards -> card = id ?: card; Route.Passwords -> login = id ?: login; Route.Codes -> code = id ?: code; else -> {} }
    }

    /** Copies; secrets are cleared from the clipboard after 30 s unless something else was copied since. */
    fun copy(text: String, label: String, sensitive: Boolean = true) {
        val cb = Toolkit.getDefaultToolkit().systemClipboard
        cb.setContents(StringSelection(text), null)
        toast = "$label copied" + if (sensitive) " · clears in 30s" else ""
        if (sensitive) Thread {
            Thread.sleep(30_000)
            runCatching { if (cb.getData(DataFlavor.stringFlavor) == text) cb.setContents(StringSelection(""), null) }
        }.apply { isDaemon = true }.start()
    }

    fun newNote() { val n = Note(); store.update { it.copy(notes = listOf(n) + it.notes) }; go(Route.Notes, n.id) }

    fun add() = when (route) {
        Route.Notes -> newNote()
        Route.Cards -> sheet = DSheet.CardEdit(Card(style = store.vault.cards.size))
        Route.Passwords -> sheet = DSheet.LoginEdit(Login())
        else -> sheet = DSheet.Code
    }
}

val LocalDesk = staticCompositionLocalOf<DeskState> { error("no state") }

// MARK: App

fun main() = application {
    val app = remember { DeskState() }
    Window(
        onCloseRequest = ::exitApplication, title = "Tessera", icon = painterResource("icon.png"),
        state = rememberWindowState(width = 1320.dp, height = 860.dp),
        onPreviewKeyEvent = { e ->
            if (e.type != KeyEventType.KeyDown || !e.isCtrlPressed || app.locked) false
            else when (e.key) {
                Key.One -> { app.go(Route.Home); true }; Key.Two -> { app.go(Route.Notes); true }; Key.Three -> { app.go(Route.Cards); true }
                Key.Four -> { app.go(Route.Passwords); true }; Key.Five -> { app.go(Route.Codes); true }
                Key.N -> { app.add(); true }
                else -> false
            }
        },
    ) {
        LaunchedEffect(Unit) {
            window.minimumSize = java.awt.Dimension(1040, 700)
            // away from the window for more than a minute → lock again
            var away = 0L
            window.addWindowFocusListener(object : WindowFocusListener {
                override fun windowLostFocus(e: WindowEvent?) { away = System.currentTimeMillis() }
                override fun windowGainedFocus(e: WindowEvent?) {
                    if (away > 0 && System.currentTimeMillis() - away > 60_000) app.locked = true
                    away = 0
                }
            })
        }
        val dark = isSystemInDarkTheme()
        MaterialTheme(colorScheme = if (dark) darkColorScheme() else lightColorScheme()) {
            CompositionLocalProvider(LocalDark provides dark, LocalDesk provides app) {
                // the vault isn't even composed until Windows Hello / the password lets you in
                if (app.locked) LockPage() else Shell()
            }
        }
    }
}

// MARK: Lock

@Composable
fun LockPage() {
    val app = LocalDesk.current
    val scope = rememberCoroutineScope()
    var asking by remember { mutableStateOf(false) }
    var noHello by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf<String?>(null) }
    var password by remember { mutableStateOf("") }
    fun opened() { app.store.load(); app.locked = false }
    fun hello() {
        if (asking) return
        asking = true
        scope.launch {
            when (withContext(Dispatchers.IO) { Hello.verify() }) {
                Unlock.Verified -> opened()
                Unlock.NoHello -> { noHello = true; message = null }
                Unlock.Cancelled -> message = "Not verified — try again."
            }
            asking = false
        }
    }
    LaunchedEffect(Unit) { hello() }
    Box(Modifier.fillMaxSize()) {
        HalftoneBackground()
        Column(Modifier.align(Alignment.Center).width(440.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(20.dp)) {
            Logo()
            Box(Modifier.size(130.dp).rotate(-4f).comic(Comic.yellow, 6.dp, RoundedCornerShape(22.dp), 4.dp), contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.Fingerprint, null, tint = Comic.ink, modifier = Modifier.size(76.dp))
            }
            OutlinedDisplay("VAULT LOCKED", 46.sp, Color.White)
            if (!noHello) {
                Bubble(message ?: if (asking) "Use Windows Hello — your fingerprint, face or PIN." else "Click UNLOCK to use Windows Hello.")
                ComicButton(if (asking) "Waiting for Windows Hello…" else "Unlock", Comic.pink, Modifier.fillMaxWidth(), size = 22.sp, enabled = !asking) { hello() }
            } else {
                Bubble(message ?: "Windows Hello isn't set up on this PC, so type your Windows password.")
                ComicField("Windows password", password, { password = it }, Comic.pink, secure = true, modifier = Modifier.fillMaxWidth())
                ComicButton("Unlock", Comic.pink, Modifier.fillMaxWidth(), size = 22.sp, enabled = password.isNotEmpty()) {
                    scope.launch {
                        if (withContext(Dispatchers.IO) { Hello.checkPassword(password) }) opened() else { message = "That's not your Windows password."; password = "" }
                    }
                }
            }
        }
    }
}

// MARK: Shell

@Composable
fun Shell() {
    val app = LocalDesk.current
    LaunchedEffect(Unit) { while (true) { app.now = System.currentTimeMillis(); delay(1000) } }
    LaunchedEffect(app.toast) { if (app.toast != null) { delay(1800); app.toast = null } }
    Box(Modifier.fillMaxSize()) {
        HalftoneBackground()
        Column(Modifier.fillMaxSize().padding(start = 28.dp, end = 32.dp, top = 22.dp, bottom = 26.dp), verticalArrangement = Arrangement.spacedBy(22.dp)) {
            TopBar()
            AnimatedContent(app.route, Modifier.weight(1f), transitionSpec = { fadeIn(tween(160)) togetherWith fadeOut(tween(100)) }, label = "page") { r ->
                if (r == Route.Home) HomePage() else SectionPage(r)
            }
        }
        val last = remember { mutableStateOf<DSheet?>(null) }
        app.sheet?.let { last.value = it }
        AnimatedVisibility(app.sheet != null, enter = fadeIn(), exit = fadeOut()) {
            Box(Modifier.fillMaxSize().background(Comic.ink.copy(alpha = 0.6f)).clickable(remember { MutableInteractionSource() }, null) { app.sheet = null })
        }
        AnimatedVisibility(app.sheet != null, Modifier.align(Alignment.Center),
            enter = fadeIn() + slideInVertically { it / 6 }, exit = fadeOut() + slideOutVertically { it / 6 }) {
            Box(Modifier.width(560.dp).clickable(remember { MutableInteractionSource() }, null) {}) {
                when (val s = last.value) {
                    is DSheet.CardEdit -> androidx.compose.runtime.key(s.card.id) { CardForm(s.card) }
                    is DSheet.LoginEdit -> androidx.compose.runtime.key(s.login.id) { LoginForm(s.login) }
                    DSheet.Code -> CodeForm()
                    DSheet.Sync -> SyncPanel()
                    null -> {}
                }
            }
        }
        AnimatedVisibility(app.toast != null, Modifier.align(Alignment.BottomCenter).padding(bottom = 30.dp),
            enter = slideInVertically { it } + fadeIn(), exit = slideOutVertically { it } + fadeOut()) {
            Text((app.toast ?: "").uppercase(), Modifier.comic(Comic.yellow, 3.dp).padding(horizontal = 18.dp, vertical = 10.dp),
                fontFamily = Display, fontSize = 17.sp, color = Comic.ink)
        }
    }
}

@Composable
fun TopBar() {
    val app = LocalDesk.current
    val dark = LocalDark.current
    var menu by remember { mutableStateOf(false) }
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        Logo(Modifier.padding(end = 10.dp))
        Route.entries.forEach { r ->
            val sel = app.route == r
            ComicButton(r.label, if (sel) r.tint else Comic.paper(dark), size = 17.sp) { app.go(r) }
        }
        Spacer(Modifier.weight(1f))
        SearchBox(app.query, { app.query = it }, if (app.route == Route.Home) "Search everything" else "Search ${app.route.label.lowercase()}",
            Comic.pink, Modifier.width(260.dp))
        ComicButton("Sync", Comic.yellow, icon = Icons.Filled.QrCode2, size = 17.sp) { app.sheet = DSheet.Sync }
        Box {
            IconBlock(Icons.Filled.Add, "Add (Ctrl+N)", Comic.pink, 48.dp) { if (app.route == Route.Home) menu = true else app.add() }
            DropdownMenu(menu, { menu = false }) {
                DropdownMenuItem({ Text("NEW NOTE", fontFamily = Display) }, { menu = false; app.newNote() })
                DropdownMenuItem({ Text("ADD CARD", fontFamily = Display) }, { menu = false; app.sheet = DSheet.CardEdit(Card(style = app.store.vault.cards.size)) })
                DropdownMenuItem({ Text("ADD KEY", fontFamily = Display) }, { menu = false; app.sheet = DSheet.LoginEdit(Login()) })
                DropdownMenuItem({ Text("ADD CODE", fontFamily = Display) }, { menu = false; app.sheet = DSheet.Code })
            }
        }
    }
}

// MARK: Home — one comic page that fills the window

@Composable
fun HomePage() {
    val app = LocalDesk.current
    val v = app.store.vault
    if (app.query.isNotBlank()) { SearchResults(app.query.trim()); return }
    val reused = v.reusedIds
    val issues = v.logins.filter { Strength.isWeak(it.password) || it.id in reused }
    Column(Modifier.fillMaxSize().padding(end = 6.dp, bottom = 6.dp), verticalArrangement = Arrangement.spacedBy(20.dp)) {
        app.store.loadError?.let { Bubble(it, fill = Comic.pink) }
        Row(Modifier.weight(0.3f), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            Box(Modifier.weight(2f).fillMaxHeight().comic(Comic.pink)) {
                Sunburst(Modifier.fillMaxSize())
                Row(Modifier.fillMaxSize().padding(horizontal = 30.dp), verticalAlignment = Alignment.CenterVertically) {
                    OutlinedDisplay("${v.count}", 110.sp, Comic.yellow)
                    Spacer(Modifier.width(22.dp))
                    Column {
                        Text("THINGS SEALED IN YOUR VAULT", fontFamily = Display, fontSize = 36.sp, color = Color.White,
                            style = TextStyle(shadow = androidx.compose.ui.graphics.Shadow(Comic.ink, Offset(3f, 3f))))
                        Text("AES-256 · offline · nothing leaves this PC", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Color.White)
                    }
                }
            }
            Panel(Modifier.weight(1f).fillMaxHeight(), Comic.forest, "1 · Live codes", Comic.yellow) {
                if (v.otps.isEmpty()) Bubble("No codes yet — add one from Codes.")
                v.otps.take(3).forEachIndexed { i, a ->
                    val c = TOTP.code(a.secret, app.now, a.digits, a.period)
                    Row(Modifier.fillMaxWidth().background(if (i == 0) Comic.yellow else Color.Transparent, Comic.shape)
                        .border(2.dp, if (i == 0) Comic.ink else Color.White, Comic.shape).clickable { c?.let { app.copy(it, "${a.issuer} code") } }
                        .padding(horizontal = 12.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                        val ink = if (i == 0) Comic.ink else Color.White
                        Text(a.issuer.ifEmpty { "Account" }, Modifier.weight(1f), fontWeight = FontWeight.Bold, color = ink, maxLines = 1)
                        Text(c?.let(::spaced) ?: "—", fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, fontSize = 16.sp, color = ink)
                        Text("  ${TOTP.secondsLeft(a.period, app.now)}s", fontFamily = Display, color = ink.copy(alpha = 0.7f))
                    }
                }
            }
        }
        Row(Modifier.weight(0.38f), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            Panel(Modifier.weight(1f).fillMaxHeight(), tag = "To fix", tagColor = Comic.pink) {
                if (issues.isEmpty()) {
                    Text("1. Weak passwords", color = LocalContentColor().copy(alpha = 0.45f), textDecoration = TextDecoration.LineThrough)
                    Text("2. Reused passwords", color = LocalContentColor().copy(alpha = 0.45f), textDecoration = TextDecoration.LineThrough)
                    Bubble(if (v.logins.isEmpty()) "Tessera: add your first key and I'll keep an eye on it." else "Tessera: every key is healthy. Nice!")
                } else {
                    issues.take(3).forEachIndexed { i, l ->
                        Row(Modifier.fillMaxWidth().clickable { app.go(Route.Passwords, l.id) }, verticalAlignment = Alignment.CenterVertically) {
                            Text("${i + 1}. ${l.site}", Modifier.weight(1f), color = LocalContentColor(), maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text(if (l.id in reused) "REUSED" else "WEAK", Modifier.background(Comic.yellow).padding(horizontal = 6.dp, vertical = 2.dp),
                                fontFamily = Display, color = Comic.ink)
                        }
                    }
                    Bubble("Tessera: ${issues.first().site} first, it's your weakest!")
                }
            }
            Panel(Modifier.weight(1f).fillMaxHeight(), Comic.teal, "Vault power", Comic.yellow) {
                val strength = if (v.logins.isEmpty()) 0f else v.logins.sumOf { Strength.score(it.password) } / (4f * v.logins.size)
                val covered = if (v.logins.isEmpty()) 0f else v.logins.count { l -> v.otps.any { o -> o.issuer.isNotBlank() && l.site.contains(o.issuer, true) } }.toFloat() / v.logins.size
                val week = System.currentTimeMillis() - 7 * 86_400_000L
                val fresh = if (v.notes.isEmpty()) 0f else v.notes.count { it.updated > week }.toFloat() / v.notes.size
                PowerBar("Password strength ${(strength * 100).toInt()}%", strength, Comic.yellow)
                PowerBar("2FA coverage ${(covered * 100).toInt()}%", covered, Comic.pink)
                PowerBar("Notes this week ${(fresh * 100).toInt()}%", fresh, Comic.ink)
            }
            val note = v.notes.maxByOrNull { it.updated }
            Panel(Modifier.weight(1f).fillMaxHeight(), tag = "2 · Latest note", onClick = { if (note != null) app.go(Route.Notes, note.id) else app.newNote() }) {
                if (note == null) Bubble("A blank page! Click to write your first note.")
                else {
                    Text(note.title.ifEmpty { "Untitled" }, fontFamily = Paper.type, fontWeight = FontWeight.Bold, fontSize = 22.sp, color = LocalContentColor(), maxLines = 1)
                    Text(note.body, fontFamily = Paper.type, fontSize = 14.sp, color = LocalContentColor().copy(alpha = 0.75f), maxLines = 3, overflow = TextOverflow.Ellipsis)
                    Text("LAST TYPED ${relativeDay(note.updated).uppercase()}!", Modifier.rotate(-2f), fontFamily = Display, fontSize = 22.sp, color = Comic.pink)
                }
            }
        }
        Row(Modifier.weight(0.32f), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            Panel(Modifier.weight(2f).fillMaxHeight(), Comic.pink, "3 · Wallet", Comic.yellow) {
                if (v.cards.isEmpty()) Bubble("Empty wallet. Add a card with the + button.")
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    v.cards.take(2).forEach { c -> WalletSlot(c, { app.go(Route.Cards, c.id) }, Modifier.weight(1f)) }
                    if (v.cards.size == 1) Spacer(Modifier.weight(1f))
                }
            }
            Panel(Modifier.weight(1f).fillMaxHeight(), Comic.yellow, "4 · Keys", Comic.yellow) {
                Bubble("Open a key to copy its password — it clears from the clipboard after 30 seconds.")
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    ComicButton("Add key", Comic.ink, Modifier.weight(1f)) { app.sheet = DSheet.LoginEdit(Login()) }
                    ComicButton("Open keys", Color.White, Modifier.weight(1f)) { app.go(Route.Passwords) }
                }
            }
        }
    }
}

@Composable
fun SearchResults(q: String) {
    val app = LocalDesk.current
    val v = app.store.vault
    val reused = v.reusedIds
    val notes = v.notes.filter { "${it.title} ${it.body}".contains(q, true) }
    val cards = v.cards.filter { "${it.nickname} ${it.holder} ${it.brand}".contains(q, true) }
    val keys = v.logins.filter { "${it.site} ${it.username}".contains(q, true) }
    val codes = v.otps.filter { "${it.issuer} ${it.account}".contains(q, true) }
    if (notes.isEmpty() && cards.isEmpty() && keys.isEmpty() && codes.isEmpty()) { Bubble("Nothing matches \"$q\".", Modifier.width(420.dp)); return }
    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
        @Composable fun col(r: Route, n: Int, content: @Composable ColumnScope.() -> Unit) {
            Column(Modifier.weight(1f).fillMaxHeight().verticalScroll(rememberScrollState()).padding(end = 6.dp, bottom = 8.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Tag("${r.label} · $n", r.tint); content()
            }
        }
        if (notes.isNotEmpty()) col(Route.Notes, notes.size) { notes.forEachIndexed { i, n -> NoteSlip(n, i, { app.go(Route.Notes, n.id) }) } }
        if (cards.isNotEmpty()) col(Route.Cards, cards.size) { cards.forEach { c -> WalletSlot(c, { app.go(Route.Cards, c.id) }) } }
        if (keys.isNotEmpty()) col(Route.Passwords, keys.size) { keys.forEach { l -> KeyTagRow(l, l.id in reused, { app.go(Route.Passwords, l.id) }) } }
        if (codes.isNotEmpty()) col(Route.Codes, codes.size) { codes.forEach { a -> CodeTicket(a, app.now, { app.go(Route.Codes, a.id) }) } }
    }
}

// MARK: Sections — the list made of the things themselves on the left, the open one on the right

@Composable
fun Overlap(step: Dp, content: @Composable () -> Unit) = Layout(content) { ms, c ->
    val ps = ms.map { it.measure(c.copy(minHeight = 0)) }
    val st = step.roundToPx()
    layout(c.maxWidth, if (ps.isEmpty()) 0 else st * (ps.size - 1) + ps.last().height) { ps.forEachIndexed { i, p -> p.place(0, i * st) } }
}

/** Marks the open row with a pink bar on its left. */
@Composable
private fun Picked(selected: Boolean, content: @Composable () -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.width(if (selected) 6.dp else 0.dp).height(60.dp).background(Comic.pink, RoundedCornerShape(3.dp)))
        Spacer(Modifier.width(if (selected) 8.dp else 0.dp))
        Box(Modifier.weight(1f)) { content() }
    }
}

@Composable
fun SectionPage(r: Route) {
    val app = LocalDesk.current
    val v = app.store.vault
    val q = app.query.trim()
    fun hit(s: String) = q.isEmpty() || s.contains(q, true)
    val count = when (r) { Route.Notes -> v.notes.size; Route.Cards -> v.cards.size; Route.Passwords -> v.logins.size; else -> v.otps.size }
    if (count == 0) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            Panel(Modifier.width(560.dp), r.tint, "${r.label} · 0", r.tint) {
                Text(when (r) { Route.Notes -> "NOTHING WRITTEN YET"; Route.Cards -> "YOUR WALLET IS EMPTY"; Route.Passwords -> "NO KEYS ON THE RING"; else -> "NO CODES YET" },
                    fontFamily = Display, fontSize = 44.sp, color = Comic.on(r.tint))
                Bubble("Nothing here yet — hit + to add one!")
                ComicButton("+ Add", Comic.paper(LocalDark.current), size = 20.sp) { app.add() }
            }
        }
        return
    }
    // pick something on first visit
    LaunchedEffect(r) {
        when (r) {
            Route.Notes -> if (v.notes.none { it.id == app.note }) app.note = v.notes.maxByOrNull { it.updated }?.id
            Route.Cards -> if (v.cards.none { it.id == app.card }) app.card = v.cards.first().id
            Route.Passwords -> if (v.logins.none { it.id == app.login }) app.login = v.logins.minByOrNull { it.site.lowercase() }?.id
            else -> if (v.otps.none { it.id == app.code }) app.code = v.otps.first().id
        }
    }
    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(26.dp)) {
        Column(Modifier.width(370.dp).fillMaxHeight().comic(Comic.paper(LocalDark.current))) {
            Tag("All ${r.title.lowercase()} · $count", Comic.yellow)
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 14.dp, end = 18.dp, top = 12.dp, bottom = 16.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp)) {
                when (r) {
                    Route.Notes -> v.notes.filter { hit("${it.title} ${it.body}") }.sortedByDescending { it.updated }.forEachIndexed { i, n ->
                        Picked(app.note == n.id) { NoteSlip(n, i, { app.note = n.id }) }
                    }
                    Route.Cards -> Overlap(66.dp) {
                        v.cards.filter { hit("${it.nickname} ${it.holder} ${it.brand}") }.forEach { c ->
                            Box(Modifier.padding(start = if (app.card == c.id) 18.dp else 0.dp)) { WalletSlot(c, { app.card = c.id }) }
                        }
                    }
                    Route.Passwords -> {
                        val reused = v.reusedIds
                        v.logins.filter { hit("${it.site} ${it.username}") }.sortedBy { it.site.lowercase() }.forEach { l ->
                            Picked(app.login == l.id) { KeyTagRow(l, l.id in reused, { app.login = l.id }) }
                        }
                    }
                    else -> v.otps.filter { hit("${it.issuer} ${it.account}") }.forEach { a ->
                        CodeTicket(a, app.now, { app.code = a.id }, highlight = app.code == a.id)
                    }
                }
            }
        }
        Box(Modifier.weight(1f).fillMaxHeight().padding(end = 6.dp, bottom = 6.dp)) {
            when (r) {
                Route.Notes -> v.notes.firstOrNull { it.id == app.note }?.let { androidx.compose.runtime.key(it.id) { NoteDetail(it) } }
                Route.Cards -> v.cards.firstOrNull { it.id == app.card }?.let { androidx.compose.runtime.key(it.id) { CardDetail(it) } }
                Route.Passwords -> v.logins.firstOrNull { it.id == app.login }?.let { androidx.compose.runtime.key(it.id) { KeyDetail(it, it.id in v.reusedIds) } }
                else -> v.otps.firstOrNull { it.id == app.code }?.let { androidx.compose.runtime.key(it.id) { CodeDetail(it) } }
            }
        }
    }
}

// MARK: Details

@Composable
private fun FieldLine(label: String, value: String, secret: Boolean = false, mono: Boolean = false, onCopy: (() -> Unit)? = null) {
    var reveal by remember { mutableStateOf(false) }
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text(label.uppercase(), fontFamily = Display, fontSize = 13.sp, color = LocalContentColor().copy(alpha = 0.6f))
            Text(if (value.isEmpty()) "—" else if (secret && !reveal) "•".repeat(12) else value, fontSize = 16.sp, fontWeight = FontWeight.Medium,
                fontFamily = if (mono) FontFamily.Monospace else FontFamily.Default, color = LocalContentColor())
        }
        if (secret) { IconBlock(if (reveal) Icons.Filled.VisibilityOff else Icons.Filled.Visibility, "Show", size = 38.dp) { reveal = !reveal }; Spacer(Modifier.width(8.dp)) }
        if (onCopy != null) IconBlock(Icons.Filled.ContentCopy, "Copy", Comic.yellow, 38.dp, onCopy)
    }
}

@Composable
fun NoteDetail(note: Note) {
    val app = LocalDesk.current
    var title by remember(note.id) { mutableStateOf(note.title) }
    var body by remember(note.id) { mutableStateOf(note.body) }
    fun save() = app.store.update { v -> v.copy(notes = v.notes.map { if (it.id == note.id) it.copy(title = title, body = body, updated = System.currentTimeMillis().toDouble()) else it }) }
    val words = body.split(Regex("\\s+")).count { it.isNotEmpty() }
    Column(Modifier.fillMaxSize().comic(Paper.sheet, 4.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Tag("1 · Note", Comic.yellow)
            Spacer(Modifier.weight(1f))
            Text(relativeDay(note.updated).uppercase(), Modifier.padding(end = 18.dp).rotate(-4f).border(2.dp, Paper.margin, RoundedCornerShape(3.dp))
                .padding(horizontal = 8.dp, vertical = 2.dp), fontFamily = Paper.type, fontWeight = FontWeight.Bold, fontSize = 13.sp, color = Paper.margin)
        }
        Row(Modifier.weight(1f)) {
            Canvas(Modifier.width(46.dp).fillMaxHeight()) {   // punched holes
                var y = 28.dp.toPx()
                while (y < size.height - 10) { drawCircle(Comic.ink, 8.dp.toPx(), Offset(23.dp.toPx(), y)); y += 62.dp.toPx() }
            }
            Box(Modifier.width(2.dp).fillMaxHeight().background(Paper.margin.copy(alpha = 0.75f)))
            Column(Modifier.weight(1f).padding(horizontal = 26.dp, vertical = 14.dp)) {
                Box {
                    if (title.isEmpty()) Text("Title", fontFamily = Paper.type, fontWeight = FontWeight.Bold, fontSize = 30.sp, color = Paper.ink.copy(alpha = 0.3f))
                    TextInput(title, { title = it; save() }, singleLine = true,
                        textStyle = TextStyle(fontFamily = Paper.type, fontWeight = FontWeight.Bold, fontSize = 30.sp, color = Paper.ink),
                        cursorBrush = SolidColor(Paper.margin), modifier = Modifier.fillMaxWidth())
                }
                Box(Modifier.padding(vertical = 12.dp).fillMaxWidth().height(2.dp).background(Paper.ink))
                Box(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
                    if (body.isEmpty()) Text("Start typing… (try 12*3+4=)", fontFamily = Paper.type, fontSize = 17.sp, color = Paper.ink.copy(alpha = 0.35f))
                    TextInput(body, { body = it; save() }, transform = { tv ->
                        // typed "=" after some arithmetic → write the answer after it
                        if (tv.selection.collapsed && tv.text.length == body.length + 1)
                            Calc.afterEquals(tv.text, tv.selection.start - 1)?.let { (t, c) -> TextFieldValue(t, TextRange(c)) } ?: tv
                        else tv
                    }, textStyle = TextStyle(fontFamily = Paper.type, fontSize = 17.sp, lineHeight = 27.sp, color = Paper.ink),
                        cursorBrush = SolidColor(Paper.margin), modifier = Modifier.fillMaxSize())
                }
                Row(Modifier.padding(top = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("$words word${if (words == 1) "" else "s"} · ${body.length} characters", Modifier.weight(1f),
                        fontFamily = Paper.type, fontSize = 13.sp, color = Paper.ink.copy(alpha = 0.55f))
                    ComicButton("Delete", Comic.pink, size = 15.sp) { app.store.update { v -> v.copy(notes = v.notes.filter { it.id != note.id }) }; app.note = null }
                }
            }
        }
    }
}

@Composable
private fun DetailHeader(title: String, tint: Color, actions: @Composable () -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        OutlinedDisplay(title.uppercase().take(24), 40.sp, tint, Modifier.weight(1f))
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) { actions() }
    }
}

@Composable
fun CardDetail(c: Card) {
    val app = LocalDesk.current
    var flipped by remember { mutableStateOf(false) }
    val angle by animateFloatAsState(if (flipped) 180f else 0f, tween(500), label = "flip")
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(20.dp)) {
        DetailHeader(c.nickname.ifEmpty { c.brand }, Comic.pink) {
            IconBlock(Icons.Filled.Edit, "Edit") { app.sheet = DSheet.CardEdit(c) }
            IconBlock(Icons.Filled.Delete, "Delete", Comic.pink) { app.store.update { v -> v.copy(cards = v.cards.filter { it.id != c.id }) }; app.card = null }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(26.dp)) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Box(Modifier.clickable(remember { MutableInteractionSource() }, null) { flipped = !flipped }
                    .then(Modifier.graphicsLayerCompat(angle))) {
                    if (angle <= 90f) ComicCard(c, 380.dp) else Box(Modifier.graphicsLayerCompat(180f)) { ComicCard(c, 380.dp, back = true, revealed = true) }
                }
                Text("CLICK THE CARD TO FLIP IT", fontFamily = Display, fontSize = 13.sp, color = LocalContentColor().copy(alpha = 0.55f))
            }
            Panel(Modifier.weight(1f).widthIn(max = 520.dp), tag = "2 · Details", tagColor = Comic.pink) {
                FieldLine("Card number", c.grouped, secret = true, mono = true) { app.copy(c.digits, "Card number") }
                FieldLine("Name on card", c.holder) { app.copy(c.holder, "Name", false) }
                FieldLine("Expires", c.expiry, mono = true) { app.copy(c.expiry, "Expiry", false) }
                FieldLine("Security code", c.cvv, secret = true, mono = true) { app.copy(c.cvv, "CVV") }
            }
        }
    }
}

private fun Modifier.graphicsLayerCompat(angle: Float) = this.graphicsLayer { rotationY = angle; cameraDistance = 14f * density }

@Composable
fun KeyDetail(l: Login, reused: Boolean) {
    val app = LocalDesk.current
    val weak = Strength.isWeak(l.password)
    var reveal by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(end = 6.dp, bottom = 6.dp), verticalArrangement = Arrangement.spacedBy(20.dp)) {
        DetailHeader(l.site, Comic.teal) {
            IconBlock(Icons.Filled.Edit, "Edit") { app.sheet = DSheet.LoginEdit(l) }
            IconBlock(Icons.Filled.Delete, "Delete", Comic.pink) { app.store.update { v -> v.copy(logins = v.logins.filter { it.id != l.id }) }; app.login = null }
        }
        Panel(Modifier.fillMaxWidth(), Comic.teal, "1 · ${l.site}", Comic.yellow) {
            FieldLine("Username", l.username) { app.copy(l.username, "Username", false) }
            Text("PASSWORD", fontFamily = Display, fontSize = 13.sp, color = Comic.ink.copy(alpha = 0.7f))
            Row(Modifier.fillMaxWidth().comic(Comic.ink, 3.dp).padding(start = 14.dp, end = 8.dp, top = 8.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(if (!reveal) androidx.compose.ui.text.AnnotatedString("•".repeat(14)) else buildAnnotatedString {
                    l.password.forEach { ch -> withStyle(SpanStyle(color = when { ch.isDigit() -> Comic.teal; !ch.isLetterOrDigit() -> Comic.pink; else -> Comic.yellow })) { append(ch) } }
                }, Modifier.weight(1f), fontFamily = FontFamily.Monospace, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Comic.yellow)
                IconBlock(if (reveal) Icons.Filled.VisibilityOff else Icons.Filled.Visibility, "Show", Color.White, 38.dp) { reveal = !reveal }
                Spacer(Modifier.width(8.dp))
                IconBlock(Icons.Filled.ContentCopy, "Copy", Comic.yellow, 38.dp) { app.copy(l.password, "Password") }
            }
        }
        if (weak || reused) Bubble(if (weak) "Tessera: this one's weak — easy to guess. Edit it and generate a strong one!"
            else "Tessera: you use this password on another account too.", fill = Comic.pink)
        Panel(Modifier.fillMaxWidth(), tag = "2 · Strength", tagColor = Comic.teal) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(listOf("VERY WEAK", "WEAK", "FAIR", "STRONG", "VERY STRONG")[Strength.score(l.password)], Modifier.weight(1f),
                    fontFamily = Display, fontSize = 24.sp, color = LocalContentColor())
                Segments(Strength.score(l.password))
            }
            Text("Time to crack by brute force: ${if (weak) "easy to guess" else Strength.crackTime(l.password)}", color = LocalContentColor().copy(alpha = 0.7f))
        }
    }
}

@Composable
fun CodeDetail(a: OTPAccount) {
    val app = LocalDesk.current
    val left = TOTP.secondsLeft(a.period, app.now)
    val code = TOTP.code(a.secret, app.now, a.digits, a.period)
    val next = TOTP.code(a.secret, app.now + a.period * 1000L, a.digits, a.period)
    var copied by remember { mutableStateOf(false) }
    LaunchedEffect(copied) { if (copied) { delay(1300); copied = false } }
    val fraction by animateFloatAsState(left.toFloat() / a.period, tween(if (left == a.period) 300 else 1000, easing = LinearEasing), label = "drain")
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(end = 6.dp, bottom = 6.dp), verticalArrangement = Arrangement.spacedBy(20.dp)) {
        DetailHeader(a.issuer.ifEmpty { "Account" }, Comic.violet) {
            IconBlock(Icons.Filled.Delete, "Delete", Comic.pink) { app.store.update { v -> v.copy(otps = v.otps.filter { it.id != a.id }) }; app.code = null }
        }
        Panel(Modifier.fillMaxWidth(), Comic.yellow, "1 · ${a.issuer.ifEmpty { "Account" }}", Comic.yellow, onClick = { code?.let { app.copy(it, "${a.issuer} code"); copied = true } }) {
            Text(if (copied) "COPIED!" else code?.let(::spaced) ?: "––– –––", Modifier.fillMaxWidth(), fontFamily = Display, fontSize = 84.sp,
                color = if (copied) Comic.pink else Comic.ink, textAlign = TextAlign.Center)
            PowerBar("", fraction, if (left <= 5) Comic.pink else Comic.violet)
            Text("CLICK TO COPY · NEW CODE IN ${left}S", Modifier.fillMaxWidth(), fontFamily = Display, fontSize = 16.sp, color = Comic.ink, textAlign = TextAlign.Center)
        }
        Panel(Modifier.fillMaxWidth(), tag = "2 · Details", tagColor = Comic.violet) {
            FieldLine("Next code", next?.let(::spaced) ?: "—", mono = true)
            FieldLine("Account", a.account) { app.copy(a.account, "Account", false) }
            FieldLine("Refreshes", "Every ${a.period} seconds · ${a.digits} digits")
        }
    }
}

// MARK: Forms

@Composable
private fun FormPanel(title: String, tint: Color, canSave: Boolean, saveLabel: String = "Save!", onSave: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    val app = LocalDesk.current
    Column(Modifier.fillMaxWidth().comic(Comic.bg(LocalDark.current), 6.dp)) {
        Tag(title, tint)
        Column(Modifier.padding(22.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            content()
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                ComicButton("Cancel", Comic.paper(LocalDark.current), Modifier.weight(1f)) { app.sheet = null }
                ComicButton(saveLabel, tint, Modifier.weight(1f), enabled = canSave) { onSave(); app.sheet = null }
            }
        }
    }
}

@Composable
fun CardForm(initial: Card) {
    val app = LocalDesk.current
    var c by remember { mutableStateOf(initial) }
    val tint = Route.Cards.tint
    FormPanel(if (initial.number.isEmpty()) "New card" else "Edit card", tint, c.digits.length >= 12, onSave = {
        val c = c.copy(updated = System.currentTimeMillis().toDouble())
        app.store.update { v -> v.copy(cards = if (v.cards.any { it.id == c.id }) v.cards.map { if (it.id == c.id) c else it } else v.cards + c) }
        app.go(Route.Cards, c.id)
    }) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) { ComicCard(c, 340.dp, revealed = true) }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
            Comic.cardFills.forEachIndexed { i, f ->
                Box(Modifier.padding(5.dp).size(32.dp).comic(f, if (c.style == i) 0.dp else 3.dp, border = if (c.style == i) 3.5.dp else 2.dp).clickable { c = c.copy(style = i) })
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ComicField("Nickname", c.nickname, { c = c.copy(nickname = it) }, tint, "Travel card", modifier = Modifier.weight(1f))
            ComicField("Name on card", c.holder, { c = c.copy(holder = it) }, tint, "As printed", modifier = Modifier.weight(1f))
        }
        ComicField("Card number", c.number, { c = c.copy(number = it) }, tint, "4242 4242 4242 4242", mono = true)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ComicField("Expires", c.expiry, { c = c.copy(expiry = it) }, tint, "MM/YY", mono = true, modifier = Modifier.weight(1f))
            ComicField("Security code", c.cvv, { c = c.copy(cvv = it) }, tint, "123", mono = true, secure = true, modifier = Modifier.weight(1f))
        }
    }
}

@Composable
fun LoginForm(initial: Login) {
    val app = LocalDesk.current
    var l by remember { mutableStateOf(initial) }
    var show by remember { mutableStateOf(false) }
    val tint = Route.Passwords.tint
    FormPanel(if (initial.site.isEmpty()) "New key" else "Edit key", tint, l.site.isNotBlank() && l.password.isNotEmpty(), onSave = {
        val saved = l.copy(updated = System.currentTimeMillis().toDouble())
        app.store.update { v -> v.copy(logins = if (v.logins.any { it.id == saved.id }) v.logins.map { if (it.id == saved.id) saved else it } else v.logins + saved) }
        app.go(Route.Passwords, saved.id)
    }) {
        ComicField("Website or app", l.site, { l = l.copy(site = it) }, tint, "github.com")
        ComicField("Username or email", l.username, { l = l.copy(username = it) }, tint, "you@example.com")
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
    val app = LocalDesk.current
    var byLink by remember { mutableStateOf(true) }
    var uri by remember { mutableStateOf("") }
    var acc by remember { mutableStateOf(OTPAccount()) }
    val parsed = if (byLink) TOTP.parse(uri) else null
    val draft = parsed ?: acc
    val valid = if (byLink) parsed != null else TOTP.base32(acc.secret) != null
    val tint = Route.Codes.tint
    FormPanel("New code", tint, valid, "Add code!", onSave = {
        app.store.update { v -> v.copy(otps = v.otps + draft) }
        app.go(Route.Codes, draft.id)
    }) {
        Panel(Modifier.fillMaxWidth(), Comic.yellow, draft.issuer.ifEmpty { "Your code" }, Comic.yellow) {
            Text(if (valid) TOTP.code(draft.secret, app.now, draft.digits, draft.period)?.let(::spaced) ?: "––– –––" else "––– –––", Modifier.fillMaxWidth(),
                fontFamily = Display, fontSize = 46.sp, color = Comic.ink, textAlign = TextAlign.Center)
        }
        Row(Modifier.fillMaxWidth().comic(Comic.paper(LocalDark.current), 3.dp).padding(4.dp)) {
            listOf(true to "Setup link", false to "Setup key").forEach { (link, label) ->
                Box(Modifier.weight(1f).background(if (byLink == link) tint else Color.Transparent, Comic.shape).clickable { byLink = link }.padding(vertical = 9.dp),
                    contentAlignment = Alignment.Center) {
                    Text(label.uppercase(), fontSize = 15.sp, fontFamily = Display, color = if (byLink == link) Comic.on(tint) else LocalContentColor().copy(alpha = 0.6f))
                }
            }
        }
        if (byLink) {
            ComicField("Setup link", uri, { uri = it }, tint, "otpauth://totp/…", mono = true)
            Row(verticalAlignment = Alignment.CenterVertically) {
                ComicButton("Paste", Comic.paper(LocalDark.current), icon = Icons.Filled.ContentPaste) {
                    runCatching { uri = (Toolkit.getDefaultToolkit().systemClipboard.getData(DataFlavor.stringFlavor) as String).trim() }
                }
                Spacer(Modifier.width(12.dp))
                if (uri.isNotEmpty()) Text(if (parsed == null) "Not a valid otpauth:// link" else "Link recognised", fontFamily = Display,
                    color = if (parsed == null) Comic.pink else LocalContentColor())
            }
        } else {
            ComicField("Issuer", acc.issuer, { acc = acc.copy(issuer = it) }, tint, "GitHub")
            ComicField("Account", acc.account, { acc = acc.copy(account = it) }, tint, "you@example.com")
            ComicField("Setup key", acc.secret, { acc = acc.copy(secret = it) }, tint, "JBSW Y3DP EHPK 3PXP", mono = true)
            if (acc.secret.isNotEmpty() && TOTP.base32(acc.secret) == null) Bubble("Setup keys use only letters A–Z and digits 2–7", fill = Comic.pink)
        }
    }
}

// MARK: Sync to phone — the same looping QR codes the Mac shows

@Composable
fun SyncPanel() {
    val app = LocalDesk.current
    val code = remember { Sync.newCode() }
    val frames = remember { Sync.frames(app.store.vault, code) }
    var i by remember { mutableStateOf(0) }
    LaunchedEffect(Unit) { while (true) { delay(250); i = (i + 1) % frames.size } }
    val matrix = remember(i) {
        QRCodeWriter().encode(frames[i], BarcodeFormat.QR_CODE, 0, 0, mapOf(EncodeHintType.ERROR_CORRECTION to ErrorCorrectionLevel.L, EncodeHintType.MARGIN to 1))
    }
    Column(Modifier.fillMaxWidth().comic(Comic.bg(LocalDark.current), 6.dp)) {
        Tag("Sync to phone", Comic.yellow)
        Column(Modifier.padding(22.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Bubble("On your phone: open Tessera → tap the QR button → Get from Mac → point the camera here until every part is in, then type this code.")
            Canvas(Modifier.size(320.dp).comic(Color.White, 5.dp).padding(10.dp)) {
                val cell = size.width / matrix.width
                for (y in 0 until matrix.height) for (x in 0 until matrix.width)
                    if (matrix[x, y]) drawRect(Color.Black, Offset(x * cell, y * cell), Size(cell + 0.5f, cell + 0.5f))
            }
            Text("Part ${i + 1} of ${frames.size}", fontFamily = Display, fontSize = 15.sp, color = LocalContentColor().copy(alpha = 0.7f))
            Text(code.chunked(4).joinToString(" "), Modifier.comic(Comic.yellow, 4.dp).padding(horizontal = 22.dp, vertical = 8.dp),
                fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Black, fontSize = 34.sp, letterSpacing = 4.sp, color = Comic.ink)
            Text("The QR codes are useless without this code. The phone takes only what's new or changed later here.", fontSize = 12.sp, color = LocalContentColor().copy(alpha = 0.6f))
            ComicButton("Done", Comic.teal, Modifier.fillMaxWidth()) { app.sheet = null }
        }
    }
}
