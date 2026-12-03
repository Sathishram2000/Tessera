package app.tessera.android

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.ui.focus.focusRequester
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.QrCodeScanner
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.material.icons.filled.Wallet
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

// MARK: Shell — halftone page, the current screen, a comic tab strip at the bottom, sheets on top

@Composable
fun Root() {
    val app = LocalApp.current
    LaunchedEffect(Unit) { while (true) { app.now = System.currentTimeMillis(); delay(1000) } }
    LaunchedEffect(app.toast) { if (app.toast != null) { delay(1800); app.toast = null } }
    BackHandler(app.sheet != null || app.syncing || app.openId != null || app.route != Route.Home) {
        when {
            app.sheet != null -> app.sheet = null
            app.syncing -> app.syncing = false
            app.openId != null -> app.openId = null
            else -> app.go(Route.Home)
        }
    }
    Box(Modifier.fillMaxSize()) {
        HalftoneBackground()
        AnimatedContent(Triple(app.route, app.openId, app.syncing),
            transitionSpec = { (fadeIn(tween(180)) + scaleIn(initialScale = 0.96f)) togetherWith fadeOut(tween(120)) }, label = "screen") { (route, open, syncing) ->
            Box(Modifier.fillMaxSize().statusBarsPadding()) {
                when {
                    syncing -> SyncScreen()
                    open != null -> DetailScreen(route, open)
                    route == Route.Home -> HomeScreen()
                    else -> SectionScreen(route)
                }
            }
        }
        if (!app.syncing && app.openId == null) TabStrip(Modifier.align(Alignment.BottomCenter))

        val last = remember { mutableStateOf<Sheet?>(null) }
        app.sheet?.let { last.value = it }
        AnimatedVisibility(app.sheet != null, enter = fadeIn(), exit = fadeOut()) {
            Box(Modifier.fillMaxSize().background(Comic.ink.copy(alpha = 0.55f)).clickable(remember { MutableInteractionSource() }, null) { app.sheet = null })
        }
        AnimatedVisibility(app.sheet != null, Modifier.align(Alignment.BottomCenter),
            enter = slideInVertically(spring(dampingRatio = 0.8f, stiffness = 420f)) { it }, exit = slideOutVertically(tween(200)) { it }) {
            when (val s = last.value) {
                is Sheet.CardEdit -> androidx.compose.runtime.key(s.card.id) { CardForm(s.card) }
                is Sheet.LoginEdit -> androidx.compose.runtime.key(s.login.id) { LoginForm(s.login) }
                Sheet.Code -> CodeForm()
                null -> {}
            }
        }
        AnimatedVisibility(app.toast != null, Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 100.dp),
            enter = slideInVertically { it } + fadeIn(), exit = slideOutVertically { it } + fadeOut()) {
            Text((app.toast ?: "").uppercase(), Modifier.comic(Comic.yellow, 3.dp).padding(horizontal = 16.dp, vertical = 10.dp),
                fontFamily = Display, fontSize = 16.sp, color = Comic.ink)
        }
    }
}

/** Five comic blocks; the current one is filled with its colour. The + block adds to the current section. */
@Composable
fun TabStrip(modifier: Modifier = Modifier) {
    val app = LocalApp.current
    val dark = LocalDark.current
    var menu by remember { mutableStateOf(false) }
    Row(modifier.fillMaxWidth().background(Comic.bg(dark)).navigationBarsPadding().padding(start = 12.dp, end = 12.dp, top = 10.dp, bottom = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(7.dp)) {
        Route.entries.forEach { r ->
            val sel = app.route == r
            Pressable({ app.go(r) }, if (sel) r.tint else Comic.paper(dark), Modifier.weight(1f).height(56.dp), drop = if (sel) 4.dp else 3.dp) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Icon(r.icon, r.title, tint = if (sel) Comic.on(r.tint) else LocalContentColor(), modifier = Modifier.size(20.dp))
                    Text(r.label, fontFamily = Display, fontSize = 11.sp, color = if (sel) Comic.on(r.tint) else LocalContentColor(), maxLines = 1)
                }
            }
        }
        Box {
            Pressable({
                when (app.route) {
                    Route.Home -> menu = true
                    Route.Notes -> app.newNote()
                    Route.Cards -> app.sheet = Sheet.CardEdit(Card(style = app.store.vault.cards.size))
                    Route.Passwords -> app.sheet = Sheet.LoginEdit(Login())
                    Route.Codes -> app.sheet = Sheet.Code
                }
            }, Comic.yellow, Modifier.size(56.dp)) { Icon(Icons.Filled.Add, "Add", tint = Comic.ink, modifier = Modifier.size(30.dp)) }
            DropdownMenu(menu, { menu = false }) {
                DropdownMenuItem({ Text("NEW NOTE", fontFamily = Display) }, { menu = false; app.newNote() })
                DropdownMenuItem({ Text("ADD CARD", fontFamily = Display) }, { menu = false; app.sheet = Sheet.CardEdit(Card(style = app.store.vault.cards.size)) })
                DropdownMenuItem({ Text("ADD KEY", fontFamily = Display) }, { menu = false; app.sheet = Sheet.LoginEdit(Login()) })
                DropdownMenuItem({ Text("ADD CODE", fontFamily = Display) }, { menu = false; app.sheet = Sheet.Code })
            }
        }
    }
}

/** Panels drop in one after another. */
fun Modifier.arrive(index: Int) = composed {
    val p = remember { Animatable(0f) }
    LaunchedEffect(Unit) { delay(index * 60L); p.animateTo(1f, spring(dampingRatio = 0.7f, stiffness = Spring.StiffnessLow)) }
    graphicsLayer { alpha = p.value.coerceIn(0f, 1f); translationY = (1f - p.value) * 36f * density; rotationZ = (1f - p.value) * -2f }
}

private val pagePadding = PaddingValues(start = 16.dp, end = 20.dp, top = 8.dp, bottom = 110.dp)

// MARK: Home — one comic page

@Composable
fun HomeScreen() {
    val app = LocalApp.current
    val dark = LocalDark.current
    val v = app.store.vault
    val reused = v.reusedIds
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(pagePadding), verticalArrangement = Arrangement.spacedBy(18.dp)) {
        Row(Modifier.fillMaxWidth().padding(top = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            Logo()
            Spacer(Modifier.weight(1f))
            Tag(SimpleDateFormat("EEE d MMM · HH:mm", Locale.getDefault()).format(Date(app.now)), Comic.yellow)
        }
        app.store.loadError?.let { Bubble(it, fill = Comic.pink) }

        // 1. hero
        Box(Modifier.fillMaxWidth().height(170.dp).arrive(0).comic(Comic.pink)) {
            Sunburst(Modifier.fillMaxSize())
            Row(Modifier.fillMaxSize().padding(horizontal = 18.dp), verticalAlignment = Alignment.CenterVertically) {
                OutlinedDisplay("${v.count}", 92.sp, Comic.yellow)
                Spacer(Modifier.width(14.dp))
                Column {
                    Text("THINGS SEALED\nIN YOUR VAULT", fontFamily = Display, fontSize = 26.sp, lineHeight = 26.sp, color = Color.White,
                        style = TextStyle(shadow = androidx.compose.ui.graphics.Shadow(Comic.ink, androidx.compose.ui.geometry.Offset(4f, 4f))))
                    Spacer(Modifier.height(6.dp))
                    Text("AES-256 · offline · nothing leaves this phone", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Color.White)
                }
            }
        }

        // 2. live codes
        Panel(Modifier.fillMaxWidth().arrive(1), Comic.forest, "1 · LIVE CODES", Comic.yellow) {
            val accs = v.otps.take(3)
            if (accs.isEmpty()) Bubble("No codes yet — scan a QR from Codes and they tick here.")
            accs.forEachIndexed { i, a ->
                val code = TOTP.code(a.secret, app.now, a.digits, a.period)
                val first = i == 0
                Row(Modifier.fillMaxWidth().background(if (first) Comic.yellow else Color.Transparent, Comic.shape)
                    .border(2.dp, if (first) Comic.ink else Color.White, Comic.shape)
                    .clickable { code?.let { app.copy(it, "${a.issuer} code") } }
                    .padding(horizontal = 14.dp, vertical = 11.dp), verticalAlignment = Alignment.CenterVertically) {
                    val ink = if (first) Comic.ink else Color.White
                    Text(a.issuer.ifEmpty { "Account" }, Modifier.weight(1f), fontWeight = FontWeight.Bold, fontSize = 14.sp, color = ink, maxLines = 1)
                    Text(code?.let(::spaced) ?: "—", fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, fontSize = 17.sp, color = ink)
                    Spacer(Modifier.width(10.dp))
                    Text("${TOTP.secondsLeft(a.period, app.now)}s", fontFamily = Display, fontSize = 14.sp, color = ink.copy(alpha = 0.7f))
                }
            }
        }

        // 3. to fix
        val issues = v.logins.filter { Strength.isWeak(it.password) || it.id in reused }
        Panel(Modifier.fillMaxWidth().arrive(2), tag = "TO FIX", tagColor = Comic.pink) {
            if (issues.isEmpty()) {
                Text("1. Weak passwords", fontSize = 15.sp, color = LocalContentColor().copy(alpha = 0.45f), textDecoration = TextDecoration.LineThrough)
                Text("2. Reused passwords", fontSize = 15.sp, color = LocalContentColor().copy(alpha = 0.45f), textDecoration = TextDecoration.LineThrough)
                Bubble(if (v.logins.isEmpty()) "Tessera: add your first key and I'll keep an eye on it." else "Tessera: every key is healthy. Nice!")
            } else {
                issues.take(4).forEachIndexed { i, l ->
                    Row(Modifier.fillMaxWidth().clickable { app.go(Route.Passwords, l.id) }, verticalAlignment = Alignment.CenterVertically) {
                        Text("${i + 1}. ${l.site}", Modifier.weight(1f), fontSize = 15.sp, color = LocalContentColor(), maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(if (l.id in reused) "REUSED" else "WEAK", Modifier.background(Comic.yellow).padding(horizontal = 6.dp, vertical = 2.dp),
                            fontFamily = Display, fontSize = 13.sp, color = Comic.ink)
                    }
                }
                Bubble("Tessera: ${issues.first().site} first, it's your weakest!")
            }
        }

        // 4. power levels
        Panel(Modifier.fillMaxWidth().arrive(3), Comic.teal, "VAULT POWER", Comic.yellow) {
            val strength = if (v.logins.isEmpty()) 0f else v.logins.sumOf { Strength.score(it.password) } / (4f * v.logins.size)
            val covered = if (v.logins.isEmpty()) 0f else v.logins.count { l -> v.otps.any { o -> o.issuer.isNotBlank() && l.site.contains(o.issuer, true) } }.toFloat() / v.logins.size
            val week = System.currentTimeMillis() - 7 * 86_400_000L
            val fresh = if (v.notes.isEmpty()) 0f else v.notes.count { it.updated > week }.toFloat() / v.notes.size
            PowerBar("Password strength ${(strength * 100).toInt()}%", strength, Comic.yellow)
            PowerBar("2FA coverage ${(covered * 100).toInt()}%", covered, Comic.pink)
            PowerBar("Notes touched this week ${(fresh * 100).toInt()}%", fresh, Comic.ink)
        }

        // 5. latest note
        val note = v.notes.maxByOrNull { it.updated }
        Panel(Modifier.fillMaxWidth().arrive(4), tag = "2 · LATEST NOTE", onClick = { if (note != null) app.go(Route.Notes, note.id) else app.newNote() }) {
            if (note == null) Bubble("A blank page! Tap to write your first note.")
            else {
                Text(note.title.ifEmpty { "Untitled" }.uppercase(), fontFamily = Display, fontSize = 24.sp, color = LocalContentColor(), maxLines = 1)
                if (note.body.isNotBlank()) Text(note.body, fontSize = 14.sp, color = LocalContentColor().copy(alpha = 0.75f), maxLines = 3, overflow = TextOverflow.Ellipsis)
                Text("LAST TYPED ${relativeDay(note.updated).uppercase()}!", Modifier.rotate(-2f), fontFamily = Display, fontSize = 22.sp, color = Comic.pink)
            }
        }

        // 6. wallet
        Panel(Modifier.fillMaxWidth().arrive(5), Comic.pink, "3 · WALLET", Comic.yellow) {
            if (v.cards.isEmpty()) Bubble("Empty wallet. Add a card — or tap one on the back of the phone.")
            v.cards.take(3).forEach { c ->
                RowBox(c.nickname.ifEmpty { c.brand }, "•••• ${c.last4}", c.brand, Comic.cardFills[Math.floorMod(c.style, 5)], { app.go(Route.Cards, c.id) },
                    trailing = c.expiry, mono = true)
            }
        }

        // 7. keys
        Panel(Modifier.fillMaxWidth().arrive(6), Comic.yellow, "4 · KEYS", Comic.yellow) {
            Bubble("Hint: open a key to copy its password. It clears from the clipboard after 30 seconds.")
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                ComicButton("Add key", Comic.ink, Modifier.weight(1f)) { app.sheet = Sheet.LoginEdit(Login()) }
                ComicButton("Open keys", Color.White, Modifier.weight(1f)) { app.go(Route.Passwords) }
            }
        }

        Row(Modifier.arrive(7), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ComicButton("+ New note!", Comic.yellow, Modifier.weight(1.3f), size = 22.sp) { app.newNote() }
            ComicButton("Sync", Comic.paper(dark), Modifier.weight(1f), Icons.Filled.QrCodeScanner, size = 22.sp) { app.syncing = true }
        }
    }
}

// MARK: Sections — big title, search, rows

@Composable
fun SectionScreen(route: Route) {
    val app = LocalApp.current
    val v = app.store.vault
    val q = app.query.trim()
    fun hit(s: String) = q.isEmpty() || s.contains(q, ignoreCase = true)
    val count = when (route) { Route.Notes -> v.notes.size; Route.Cards -> v.cards.size; Route.Passwords -> v.logins.size; else -> v.otps.size }
    Column(Modifier.fillMaxSize()) {
        Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 20.dp, top = 12.dp, bottom = 12.dp), verticalAlignment = Alignment.CenterVertically) {
            OutlinedDisplay(route.label, 44.sp, route.tint)
            Spacer(Modifier.width(12.dp))
            Tag("$count", Comic.yellow)
        }
        if (count > 0) SearchBox(app.query, { app.query = it }, "Search ${route.label.lowercase()}", route.tint, Modifier.padding(start = 16.dp, end = 20.dp, bottom = 14.dp))
        LazyColumn(contentPadding = pagePadding, verticalArrangement = Arrangement.spacedBy(12.dp)) {
            when (route) {
                Route.Notes -> itemsIndexed(v.notes.filter { hit("${it.title} ${it.body}") }.sortedByDescending { it.updated }, key = { _, n -> n.id }) { i, n ->
                    RowBox(n.title.ifEmpty { "Untitled" }, n.body.lineSequence().firstOrNull().orEmpty(), n.title.ifEmpty { "¶" }, Comic.yellow,
                        { app.openId = n.id }, trailing = relativeDay(n.updated), modifier = Modifier.arrive(minOf(i, 8)))
                }
                Route.Cards -> itemsIndexed(v.cards.filter { hit("${it.nickname} ${it.holder} ${it.brand}") }, key = { _, c -> c.id }) { i, c ->
                    RowBox(c.nickname.ifEmpty { c.brand }, "•••• ${c.last4}", c.brand, Comic.cardFills[Math.floorMod(c.style, 5)], { app.openId = c.id },
                        trailing = c.expiry, mono = true, modifier = Modifier.arrive(minOf(i, 8)))
                }
                Route.Passwords -> {
                    val reused = v.reusedIds
                    itemsIndexed(v.logins.filter { hit("${it.site} ${it.username}") }.sortedBy { it.site.lowercase() }, key = { _, l -> l.id }) { i, l ->
                        RowBox(l.site, l.username, l.site, Comic.teal, { app.openId = l.id },
                            trailing = if (Strength.isWeak(l.password)) "WEAK" else if (l.id in reused) "REUSED" else "", modifier = Modifier.arrive(minOf(i, 8)))
                    }
                }
                else -> itemsIndexed(v.otps.filter { hit("${it.issuer} ${it.account}") }, key = { _, a -> a.id }) { i, a ->
                    RowBox(a.issuer.ifEmpty { "Account" }, a.account, a.issuer, Comic.violet, { app.openId = a.id },
                        trailing = TOTP.code(a.secret, app.now, a.digits, a.period)?.let(::spaced).orEmpty(), mono = true, modifier = Modifier.arrive(minOf(i, 8)))
                }
            }
            if (count == 0) item {
                Panel(Modifier.fillMaxWidth().arrive(0), tag = "NOTHING HERE YET", tagColor = route.tint) {
                    Bubble(when (route) {
                        Route.Notes -> "A blank page! Hit + and start typing."
                        Route.Cards -> "Your wallet is empty. Hit + to add a card."
                        Route.Passwords -> "No keys on the ring. Hit + to add one."
                        else -> "No codes yet. Hit + and paste a setup link."
                    })
                    ComicButton("Sync from Mac", Comic.yellow, icon = Icons.Filled.QrCodeScanner) { app.syncing = true }
                }
            }
        }
    }
}

// MARK: Details

@Composable
fun DetailScreen(route: Route, id: String) {
    val app = LocalApp.current
    val v = app.store.vault
    when (route) {
        Route.Notes -> v.notes.firstOrNull { it.id == id }?.let { NoteDetail(it) }
        Route.Cards -> v.cards.firstOrNull { it.id == id }?.let { CardDetail(it) }
        Route.Passwords -> v.logins.firstOrNull { it.id == id }?.let { KeyDetail(it, it.id in v.reusedIds) }
        else -> v.otps.firstOrNull { it.id == id }?.let { CodeDetail(it) }
    } ?: run { app.openId = null }
}

@Composable
private fun DetailBar(title: String, tint: Color, onBack: () -> Unit, actions: @Composable () -> Unit = {}) {
    Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 20.dp, top = 12.dp, bottom = 14.dp), verticalAlignment = Alignment.CenterVertically) {
        IconBlock(Icons.AutoMirrored.Filled.ArrowBack, "Back", onClick = onBack)
        Spacer(Modifier.width(14.dp))
        Box(Modifier.weight(1f)) { OutlinedDisplay(title.uppercase().take(18), 30.sp, tint) }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) { actions() }
    }
}

@Composable
private fun DetailPage(title: String, tint: Color, actions: @Composable () -> Unit = {}, content: @Composable () -> Unit) {
    val app = LocalApp.current
    Column(Modifier.fillMaxSize()) {
        DetailBar(title, tint, { app.openId = null }, actions)
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 20.dp, bottom = 40.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp), horizontalAlignment = Alignment.CenterHorizontally) { content() }
    }
}

/** Label over value, with COPY and reveal blocks. */
@Composable
fun FieldLine(label: String, value: String, secret: Boolean = false, mono: Boolean = false, onCopy: (() -> Unit)? = null) {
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
    val app = LocalApp.current
    var title by remember(note.id) { mutableStateOf(note.title) }
    var body by remember(note.id) { mutableStateOf(note.body) }
    fun save() = app.store.update { v -> v.copy(notes = v.notes.map { if (it.id == note.id) it.copy(title = title, body = body, updated = System.currentTimeMillis().toDouble()) else it }) }
    fun leave() {
        if (title.isBlank() && body.isBlank()) app.store.update { v -> v.copy(notes = v.notes.filter { it.id != note.id }) }
        app.openId = null
    }
    BackHandler { leave() }
    Column(Modifier.fillMaxSize().imePadding()) {
        DetailBar("Note", Comic.yellow, { leave() }) {
            IconBlock(Icons.Filled.Delete, "Delete", Comic.pink) { app.store.update { v -> v.copy(notes = v.notes.filter { it.id != note.id }) }; app.openId = null }
        }
        // a sheet of typing paper: cream with ink type in both modes, red margin rule, typewriter face
        Column(Modifier.padding(start = 16.dp, end = 20.dp, bottom = 20.dp).fillMaxSize().comic(Paper.sheet)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Tag("1 · NOTE", Comic.yellow)
                Spacer(Modifier.weight(1f))
                Text(relativeDay(note.updated).uppercase(), Modifier.padding(end = 14.dp).rotate(-4f)
                    .border(2.dp, Paper.margin, androidx.compose.foundation.shape.RoundedCornerShape(3.dp)).padding(horizontal = 7.dp, vertical = 2.dp),
                    fontFamily = Paper.type, fontWeight = FontWeight.Bold, fontSize = 12.sp, color = Paper.margin)
            }
            Row(Modifier.fillMaxSize()) {
                Box(Modifier.padding(start = 26.dp).width(2.dp).fillMaxHeight().background(Paper.margin.copy(alpha = 0.7f)))
                Column(Modifier.padding(start = 14.dp, end = 16.dp, top = 12.dp, bottom = 14.dp).fillMaxSize()) {
                    Box {
                        if (title.isEmpty()) Text("Title", fontFamily = Paper.type, fontWeight = FontWeight.Bold, fontSize = 26.sp, color = Paper.ink.copy(alpha = 0.3f))
                        val focus = remember { androidx.compose.ui.focus.FocusRequester() }
                        LaunchedEffect(note.id) { if (note.title.isEmpty() && note.body.isEmpty()) runCatching { focus.requestFocus() } }
                        TextInput(title, { title = it; save() }, singleLine = true,
                            textStyle = TextStyle(fontFamily = Paper.type, fontWeight = FontWeight.Bold, fontSize = 26.sp, color = Paper.ink),
                            cursorBrush = SolidColor(Paper.margin), modifier = Modifier.fillMaxWidth().focusRequester(focus))
                    }
                    Box(Modifier.padding(vertical = 10.dp).fillMaxWidth().height(2.dp).background(Paper.ink))
                    Box(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
                        if (body.isEmpty()) Text("Start typing…", fontFamily = Paper.type, fontSize = 17.sp, color = Paper.ink.copy(alpha = 0.35f))
                        TextInput(body, { body = it; save() }, transform = { v ->
                            // typed "=" after some arithmetic → write the answer after it, caret after the answer
                            val at = v.selection.start - 1
                            if (v.selection.collapsed && v.text.length == body.length + 1)
                                Calc.afterEquals(v.text, at)?.let { (t, c) -> androidx.compose.ui.text.input.TextFieldValue(t, androidx.compose.ui.text.TextRange(c)) } ?: v
                            else v
                        }, textStyle = TextStyle(fontFamily = Paper.type, fontSize = 17.sp, lineHeight = 28.sp, color = Paper.ink),
                            cursorBrush = SolidColor(Paper.margin), modifier = Modifier.fillMaxWidth())
                    }
                    Text("${body.split(Regex("\\s+")).count { it.isNotEmpty() }} words · ${body.length} characters",
                        fontFamily = Paper.type, fontSize = 12.sp, color = Paper.ink.copy(alpha = 0.55f), modifier = Modifier.padding(top = 8.dp))
                }
            }
        }
    }
}

/** Typing paper for notes. */
object Paper {
    val sheet = hex(0xFFF8E7)
    val ink = hex(0x1E1C22)
    val margin = hex(0xE5484D)
    val type = FontFamily(android.graphics.Typeface.create("serif-monospace", android.graphics.Typeface.NORMAL))
}

@Composable
fun CardDetail(c: Card) {
    val app = LocalApp.current
    var flipped by remember(c.id) { mutableStateOf(false) }
    val angle by animateFloatAsState(if (flipped) 180f else 0f, tween(500), label = "flip")
    DetailPage(c.nickname.ifEmpty { c.brand }, Comic.pink, {
        IconBlock(Icons.Filled.Edit, "Edit") { app.sheet = Sheet.CardEdit(c) }
        IconBlock(Icons.Filled.Delete, "Delete", Comic.pink) { app.store.update { v -> v.copy(cards = v.cards.filter { it.id != c.id }) }; app.openId = null }
    }) {
        Box(Modifier.padding(top = 4.dp, end = 5.dp).arrive(0).clickable(remember { MutableInteractionSource() }, null) { flipped = !flipped }
            .graphicsLayer { rotationY = angle; cameraDistance = 14f * density }) {
            if (angle <= 90f) ComicCard(c, 320.dp) else Box(Modifier.graphicsLayer { rotationY = 180f }) { ComicCard(c, 320.dp, back = true) }
        }
        Text("TAP THE CARD TO FLIP IT", fontFamily = Display, fontSize = 13.sp, color = LocalContentColor().copy(alpha = 0.55f))
        Panel(Modifier.fillMaxWidth().arrive(1), tag = "2 · DETAILS", tagColor = Comic.pink) {
            FieldLine("Card number", c.grouped, secret = true, mono = true) { app.copy(c.digits, "Card number") }
            FieldLine("Name on card", c.holder) { app.copy(c.holder, "Name", false) }
            FieldLine("Expires", c.expiry, mono = true) { app.copy(c.expiry, "Expiry", false) }
            FieldLine("Security code", c.cvv, secret = true, mono = true) { app.copy(c.cvv, "CVV") }
        }
        val ctx = LocalContext.current
        ComicButton("Open Google Wallet", Comic.yellow, Modifier.fillMaxWidth().arrive(2), Icons.Filled.Wallet) {
            // real tap-to-pay needs the bank to issue the card into Google Wallet; we hand over there with the number copied
            app.copy(c.digits, "Card number")
            openGoogleWallet(ctx)
        }
    }
}

@Composable
fun KeyDetail(l: Login, reused: Boolean) {
    val app = LocalApp.current
    val weak = Strength.isWeak(l.password)
    var reveal by remember(l.id) { mutableStateOf(false) }
    DetailPage(l.site, Comic.teal, {
        IconBlock(Icons.Filled.Edit, "Edit") { app.sheet = Sheet.LoginEdit(l) }
        IconBlock(Icons.Filled.Delete, "Delete", Comic.pink) { app.store.update { v -> v.copy(logins = v.logins.filter { it.id != l.id }) }; app.openId = null }
    }) {
        Panel(Modifier.fillMaxWidth().arrive(0), Comic.teal, "1 · ${l.site}", Comic.yellow) {
            FieldLine("Username", l.username) { app.copy(l.username, "Username", false) }
            Text("PASSWORD", fontFamily = Display, fontSize = 13.sp, color = Comic.ink.copy(alpha = 0.7f))
            Row(Modifier.fillMaxWidth().comic(Comic.ink, 3.dp).padding(start = 14.dp, end = 8.dp, top = 8.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(if (!reveal) androidx.compose.ui.text.AnnotatedString("•".repeat(14)) else buildAnnotatedString {
                    l.password.forEach { ch -> withStyle(SpanStyle(color = when { ch.isDigit() -> Comic.teal; !ch.isLetterOrDigit() -> Comic.pink; else -> Comic.yellow })) { append(ch) } }
                }, Modifier.weight(1f), fontFamily = FontFamily.Monospace, fontSize = 19.sp, fontWeight = FontWeight.Bold, color = Comic.yellow)
                IconBlock(if (reveal) Icons.Filled.VisibilityOff else Icons.Filled.Visibility, "Show", Color.White, 38.dp) { reveal = !reveal }
                Spacer(Modifier.width(8.dp))
                IconBlock(Icons.Filled.ContentCopy, "Copy", Comic.yellow, 38.dp) { app.copy(l.password, "Password") }
            }
        }
        if (weak || reused) Bubble(if (weak) "Tessera: this one's weak — easy to guess. Edit it and generate a strong one!"
            else "Tessera: you use this password on another account too.", Modifier.arrive(1), Comic.pink)
        Panel(Modifier.fillMaxWidth().arrive(2), tag = "2 · STRENGTH", tagColor = Comic.teal) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(listOf("VERY WEAK", "WEAK", "FAIR", "STRONG", "VERY STRONG")[Strength.score(l.password)], Modifier.weight(1f),
                    fontFamily = Display, fontSize = 22.sp, color = LocalContentColor())
                Segments(Strength.score(l.password))
            }
            Text("Time to crack by brute force: ${if (weak) "easy to guess" else Strength.crackTime(l.password)}", fontSize = 13.sp, color = LocalContentColor().copy(alpha = 0.7f))
        }
    }
}

@Composable
fun CodeDetail(a: OTPAccount) {
    val app = LocalApp.current
    val left = TOTP.secondsLeft(a.period, app.now)
    val code = TOTP.code(a.secret, app.now, a.digits, a.period)
    val next = TOTP.code(a.secret, app.now + a.period * 1000L, a.digits, a.period)
    var copied by remember { mutableStateOf(false) }
    LaunchedEffect(copied) { if (copied) { delay(1300); copied = false } }
    val fraction by animateFloatAsState(left.toFloat() / a.period, tween(if (left == a.period) 300 else 1000, easing = LinearEasing), label = "drain")
    DetailPage(a.issuer.ifEmpty { "Account" }, Comic.violet, {
        IconBlock(Icons.Filled.Delete, "Delete", Comic.pink) { app.store.update { v -> v.copy(otps = v.otps.filter { it.id != a.id }) }; app.openId = null }
    }) {
        Panel(Modifier.fillMaxWidth().arrive(0), Comic.yellow, "1 · ${a.issuer.ifEmpty { "Account" }}", Comic.yellow,
            onClick = { code?.let { app.copy(it, "${a.issuer} code"); copied = true } }) {
            AnimatedContent(if (copied) "COPIED!" else code?.let(::spaced) ?: "––– –––", label = "code",
                transitionSpec = { (slideInVertically { it } + fadeIn()) togetherWith (slideOutVertically { -it } + fadeOut()) }) { t ->
                Text(t, Modifier.fillMaxWidth(), fontFamily = Display, fontSize = 64.sp, color = if (copied) Comic.pink else Comic.ink,
                    textAlign = androidx.compose.ui.text.style.TextAlign.Center)
            }
            PowerBar("", fraction, if (left <= 5) Comic.pink else Comic.violet)
            Text(if (left <= 5) "HURRY — NEW CODE IN ${left}S" else "TAP TO COPY · NEW CODE IN ${left}S", Modifier.fillMaxWidth(),
                fontFamily = Display, fontSize = 15.sp, color = Comic.ink, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        }
        Panel(Modifier.fillMaxWidth().arrive(1), tag = "2 · DETAILS", tagColor = Comic.violet) {
            FieldLine("Next code", next?.let(::spaced) ?: "—", mono = true)
            FieldLine("Account", a.account) { app.copy(a.account, "Account", false) }
            FieldLine("Refreshes", "Every ${a.period} seconds · ${a.digits} digits")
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
