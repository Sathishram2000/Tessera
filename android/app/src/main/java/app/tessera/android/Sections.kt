package app.tessera.android

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.material.icons.filled.Wallet
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.animation.togetherWith

// MARK: Lists — glass slips, same as the Mac sidebars

@Composable
fun SectionScreen(route: Route) {
    val app = LocalApp.current
    val v = app.store.vault
    val q = app.query
    fun hit(s: String) = q.isBlank() || s.contains(q.trim(), ignoreCase = true)
    Column(Modifier.fillMaxSize()) {
        ScreenTitle(route.title, when (route) {
            Route.Notes -> v.notes.size; Route.Cards -> v.cards.size; Route.Passwords -> v.logins.size; Route.Codes -> v.otps.size; else -> 0
        })
        SearchField(route)
        LazyColumn(contentPadding = contentPadding, verticalArrangement = Arrangement.spacedBy(12.dp)) {
            when (route) {
                Route.Notes -> itemsIndexed(v.notes.filter { hit("${it.title} ${it.body}") }.sortedByDescending { it.updated }, key = { _, it -> it.id }) { i, n ->
                    Slip(route.tint, { app.openId = n.id }, i) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Box(Modifier.size(34.dp).background(androidx.compose.ui.graphics.Brush.linearGradient(listOf(hex(0xFFB547), hex(0xF0506E))), RoundedCornerShape(10.dp)),
                                contentAlignment = Alignment.Center) {
                                Text(n.title.firstOrNull()?.uppercase() ?: "¶", fontFamily = TypeFace, fontWeight = FontWeight.Bold, fontSize = 17.sp, color = Color.White)
                            }
                            Spacer(Modifier.width(12.dp))
                            Column(Modifier.weight(1f)) {
                                Text(n.title.ifEmpty { "Untitled" }, fontFamily = TypeFace, fontWeight = FontWeight.Bold, fontSize = 15.sp, color = LocalContentColor(), maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text(n.body.lineSequence().firstOrNull()?.ifEmpty { null } ?: "No text", fontSize = 12.sp, color = LocalContentColor().copy(alpha = 0.6f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                            }
                            Text(relativeDay(n.updated), fontSize = 11.sp, color = LocalContentColor().copy(alpha = 0.4f))
                        }
                    }
                }
                Route.Cards -> itemsIndexed(v.cards.filter { hit("${it.nickname} ${it.holder} ${it.brand}") }, key = { _, it -> it.id }) { i, c ->
                    Slip(route.tint, { app.openId = c.id }, i) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            CardFace(c, 54.dp)
                            Spacer(Modifier.width(12.dp))
                            Column(Modifier.weight(1f)) {
                                Text(c.nickname.ifEmpty { c.brand }, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = LocalContentColor(), maxLines = 1)
                                Text("•••• ${c.last4}", fontSize = 12.sp, fontFamily = FontFamily.Monospace, color = LocalContentColor().copy(alpha = 0.6f))
                            }
                            Text(c.brand, fontSize = 11.sp, fontWeight = FontWeight.Black, fontStyle = androidx.compose.ui.text.font.FontStyle.Italic, color = LocalContentColor().copy(alpha = 0.4f))
                        }
                    }
                }
                Route.Passwords -> {
                    val reused = v.reusedIds
                    itemsIndexed(v.logins.filter { hit("${it.site} ${it.username}") }.sortedBy { it.site.lowercase() }, key = { _, it -> it.id }) { i, l ->
                        Slip(route.tint, { app.openId = l.id }, i) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Monogram(l.site, 34.dp)
                                Spacer(Modifier.width(12.dp))
                                Column(Modifier.weight(1f)) {
                                    Text(l.site, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = LocalContentColor(), maxLines = 1)
                                    Text(l.username, fontSize = 12.sp, color = LocalContentColor().copy(alpha = 0.6f), maxLines = 1)
                                }
                                if (Strength.isWeak(l.password) || l.id in reused) Icon(Icons.Filled.Warning, null, tint = hex(0xFF9F0A), modifier = Modifier.size(16.dp))
                            }
                        }
                    }
                }
                else -> itemsIndexed(v.otps.filter { hit("${it.issuer} ${it.account}") }, key = { _, it -> it.id }) { i, a ->
                    Slip(route.tint, { app.openId = a.id }, i) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Monogram(a.issuer.ifEmpty { "?" }, 34.dp)
                            Spacer(Modifier.width(12.dp))
                            Column(Modifier.weight(1f)) {
                                Text(a.issuer.ifEmpty { "Account" }, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = LocalContentColor(), maxLines = 1)
                                Text(a.account, fontSize = 12.sp, color = LocalContentColor().copy(alpha = 0.6f), maxLines = 1)
                            }
                            Text(TOTP.code(a.secret, app.now, a.digits, a.period)?.let(::spaced) ?: "", fontSize = 13.sp,
                                fontFamily = FontFamily.Monospace, fontWeight = FontWeight.SemiBold, color = LocalContentColor().copy(alpha = 0.6f))
                        }
                    }
                }
            }
        }
        val empty = when (route) { Route.Notes -> v.notes.isEmpty(); Route.Cards -> v.cards.isEmpty(); Route.Passwords -> v.logins.isEmpty(); else -> v.otps.isEmpty() }
        if (empty) EmptyHint(route)
    }
}

@Composable
fun SearchField(route: Route) {
    val app = LocalApp.current
    Row(Modifier.padding(horizontal = 16.dp).padding(bottom = 12.dp).fillMaxWidth().glass(RoundedCornerShape(50), LocalDark.current, strong = true)
        .padding(horizontal = 16.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.Filled.Search, null, tint = LocalContentColor().copy(alpha = 0.5f), modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(8.dp))
        Box(Modifier.weight(1f)) {
            if (app.query.isEmpty()) Text("Search ${route.title.lowercase()}", fontSize = 15.sp, color = LocalContentColor().copy(alpha = 0.4f))
            TextInput(app.query, { app.query = it }, singleLine = true, textStyle = TextStyle(fontSize = 15.sp, color = LocalContentColor()),
                cursorBrush = SolidColor(route.tint), modifier = Modifier.fillMaxWidth())
        }
    }
}

@Composable
fun EmptyHint(route: Route) {
    Column(Modifier.fillMaxWidth().padding(horizontal = 24.dp).padding(top = 10.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        HomeTile(route, rememberDeviceTilt(), Modifier.fillMaxWidth().arrive(0), caption = false)
        Spacer(Modifier.height(18.dp))
        Text(when (route) { Route.Notes -> "Nothing written yet"; Route.Cards -> "Your wallet is empty"; Route.Passwords -> "No keys on the ring"; else -> "No codes yet" },
            fontSize = 20.sp, fontWeight = FontWeight.SemiBold, color = LocalContentColor())
        Spacer(Modifier.height(6.dp))
        Text("Tap + to add one, or sync from your Mac.", fontSize = 14.sp, color = LocalContentColor().copy(alpha = 0.6f))
    }
}

// MARK: Details

@Composable
fun DetailScreen(route: Route, id: String) {
    val app = LocalApp.current
    val v = app.store.vault
    when (route) {
        Route.Notes -> v.notes.firstOrNull { it.id == id }?.let { NoteEditor(it) }
        Route.Cards -> v.cards.firstOrNull { it.id == id }?.let { CardDetail(it) }
        Route.Passwords -> v.logins.firstOrNull { it.id == id }?.let { LoginDetail(it, it.id in v.reusedIds) }
        else -> v.otps.firstOrNull { it.id == id }?.let { CodeDetail(it) }
    } ?: run { app.openId = null }
}

/** Typed on ruled paper in a typewriter face, saved as you type. */
@Composable
fun NoteEditor(note: Note) {
    val app = LocalApp.current
    var title by remember(note.id) { mutableStateOf(note.title) }
    var body by remember(note.id) { mutableStateOf(note.body) }
    fun save() = app.store.update { v -> v.copy(notes = v.notes.map { if (it.id == note.id) it.copy(title = title, body = body, updated = System.currentTimeMillis().toDouble()) else it }) }
    fun leave() {
        if (title.isBlank() && body.isBlank()) app.store.update { v -> v.copy(notes = v.notes.filter { it.id != note.id }) }
        app.openId = null
    }
    androidx.activity.compose.BackHandler { leave() }
    val line = 30.sp
    Column(Modifier.fillMaxSize().imePadding()) {
        Row(Modifier.fillMaxWidth().padding(end = 16.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { ScreenTitle("", null) { leave() } }
            Stamp(stampText(note.updated), 10.sp)
            Spacer(Modifier.width(14.dp))
            RoundIcon(Icons.Filled.Delete, "Delete") { app.store.update { v -> v.copy(notes = v.notes.filter { it.id != note.id }) }; app.openId = null }
        }
        Column(Modifier.padding(horizontal = 14.dp).padding(bottom = 16.dp).fillMaxSize()
            .background(Ink.paper, RoundedCornerShape(14.dp)).padding(horizontal = 22.dp, vertical = 16.dp)) {
            Box {
                if (title.isEmpty()) Text("Title", fontFamily = TypeFace, fontWeight = FontWeight.Bold, fontSize = 26.sp, color = Ink.ink.copy(alpha = 0.3f))
                // a brand-new note opens with the cursor in the title, like on the Mac
                val focus = remember { androidx.compose.ui.focus.FocusRequester() }
                androidx.compose.runtime.LaunchedEffect(note.id) { if (note.title.isEmpty() && note.body.isEmpty()) runCatching { focus.requestFocus() } }
                TextInput(title, { title = it; save() }, textStyle = TextStyle(fontFamily = TypeFace, fontWeight = FontWeight.Bold, fontSize = 26.sp, color = Ink.ink),
                    cursorBrush = SolidColor(Route.Notes.tint), modifier = Modifier.fillMaxWidth().focusRequester(focus))
            }
            Box(Modifier.padding(vertical = 10.dp).fillMaxWidth().height(1.5.dp).background(Ink.red.copy(alpha = 0.6f)))
            val scroll = rememberScrollState()
            Box(Modifier.weight(1f).verticalScroll(scroll)) {
                // ruled lines under each typed line
                Canvas(Modifier.matchParentSize()) {
                    val step = line.toPx()
                    var y = step - 4f
                    while (y < size.height + step * 20) { drawRect(Ink.rule.copy(alpha = 0.8f), Offset(0f, y), Size(size.width, 1f)); y += step }
                }
                TypewriterText(body, { body = it; save() },
                    textStyle = TextStyle(fontFamily = TypeFace, fontSize = 17.sp, lineHeight = line, color = Ink.ink),
                    cursorBrush = SolidColor(Route.Notes.tint), modifier = Modifier.fillMaxWidth())
                if (body.isEmpty()) Text("Start typing…", fontFamily = TypeFace, fontSize = 17.sp, lineHeight = line, color = Ink.ink.copy(alpha = 0.3f))
            }
            Text("${body.split(Regex("\\s+")).count { it.isNotEmpty() }} words · ${body.length} characters",
                fontFamily = TypeFace, fontSize = 11.sp, color = Ink.ink.copy(alpha = 0.45f), modifier = Modifier.padding(top = 8.dp))
        }
    }
}

@Composable
fun RoundIcon(icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, tint: Color? = null, onClick: () -> Unit) {
    Box(Modifier.size(40.dp).glass(CircleShape, LocalDark.current, strong = true).clickable(onClick = onClick), contentAlignment = Alignment.Center) {
        Icon(icon, label, tint = tint ?: LocalContentColor(), modifier = Modifier.size(19.dp))
    }
}

@Composable
fun FieldGroup(content: @Composable () -> Unit) {
    Column(Modifier.fillMaxWidth().glass(RoundedCornerShape(18.dp), LocalDark.current).padding(horizontal = 16.dp, vertical = 4.dp)) { content() }
}

@Composable
fun FieldRow(label: String, value: String, secret: Boolean = false, mono: Boolean = false, divider: Boolean = true, onCopy: (() -> Unit)? = null) {
    var reveal by remember { mutableStateOf(false) }
    Row(Modifier.fillMaxWidth().padding(vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text(label, fontSize = 11.sp, fontWeight = FontWeight.Medium, color = LocalContentColor().copy(alpha = 0.55f))
            Text(if (value.isEmpty()) "—" else if (secret && !reveal) "•".repeat(12) else value, fontSize = 15.sp,
                fontFamily = if (mono) FontFamily.Monospace else FontFamily.Default, color = LocalContentColor())
        }
        if (secret) SmallIcon(if (reveal) Icons.Filled.VisibilityOff else Icons.Filled.Visibility) { reveal = !reveal }
        if (onCopy != null) { Spacer(Modifier.width(8.dp)); SmallIcon(Icons.Filled.ContentCopy, onClick = onCopy) }
    }
    if (divider) Box(Modifier.fillMaxWidth().height(0.5.dp).background(LocalContentColor().copy(alpha = 0.1f)))
}

@Composable
fun SmallIcon(icon: androidx.compose.ui.graphics.vector.ImageVector, onClick: () -> Unit) {
    Box(Modifier.size(34.dp).glass(CircleShape, LocalDark.current, strong = true).clickable(onClick = onClick), contentAlignment = Alignment.Center) {
        Icon(icon, null, tint = LocalContentColor().copy(alpha = 0.8f), modifier = Modifier.size(16.dp))
    }
}

@Composable
fun GlassButton(text: String, icon: androidx.compose.ui.graphics.vector.ImageVector? = null, tint: Color? = null, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Row(modifier.glass(RoundedCornerShape(50), LocalDark.current, tint?.copy(alpha = 0.8f) ?: Color.Transparent, strong = true).clickable(onClick = onClick)
        .padding(horizontal = 18.dp, vertical = 11.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.Center) {
        if (icon != null) { Icon(icon, null, tint = tint ?: LocalContentColor(), modifier = Modifier.size(17.dp)); Spacer(Modifier.width(7.dp)) }
        Text(text, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = tint ?: LocalContentColor())
    }
}

@Composable
fun DetailScaffold(title: String, actions: @Composable () -> Unit = {}, content: @Composable () -> Unit) {
    val app = LocalApp.current
    Column(Modifier.fillMaxSize()) {
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(end = 16.dp)) {
            Box(Modifier.weight(1f)) { ScreenTitle(title, null) { app.openId = null } }
            actions()
        }
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 18.dp).padding(bottom = 40.dp),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(18.dp)) { content() }
    }
}

@Composable
fun CardDetail(c: Card) {
    val app = LocalApp.current
    var flipped by remember(c.id) { mutableStateOf(false) }
    val angle by animateFloatAsState(if (flipped) 180f else 0f, tween(600), label = "flip")
    DetailScaffold(c.nickname.ifEmpty { c.brand }, {
        RoundIcon(Icons.Filled.Edit, "Edit") { app.sheet = Sheet.CardEdit(c) }
        Spacer(Modifier.width(10.dp))
        RoundIcon(Icons.Filled.Delete, "Delete") { app.store.update { v -> v.copy(cards = v.cards.filter { it.id != c.id }) }; app.openId = null }
    }) {
        val tilt = rememberDeviceTilt()
        Box(Modifier.padding(top = 8.dp).lean(tilt, 10f).pressTilt { flipped = !flipped }.graphicsLayer { rotationY = angle; cameraDistance = 14f * density }) {
            if (angle <= 90f) CardFace(c, 330.dp) else Box(Modifier.graphicsLayer { rotationY = 180f }) { CardBack(c, 330.dp) }
        }
        Text("Tap the card to flip it", fontSize = 12.sp, color = LocalContentColor().copy(alpha = 0.5f))
        val ctx = androidx.compose.ui.platform.LocalContext.current
        GlassButton("Add to Google Wallet for tap to pay", Icons.Filled.Wallet, Route.Cards.tint) {
            // Real tap-to-pay needs the bank to issue the card into Google Wallet; we hand over there.
            app.copy(c.digits, "Card number")
            openGoogleWallet(ctx)
        }
        FieldGroup {
            FieldRow("Card number", c.grouped, secret = true, mono = true) { app.copy(c.digits, "Card number") }
            FieldRow("Name on card", c.holder) { app.copy(c.holder, "Name", false) }
            FieldRow("Expires", c.expiry, mono = true) { app.copy(c.expiry, "Expiry", false) }
            FieldRow("Security code", c.cvv, secret = true, mono = true, divider = false) { app.copy(c.cvv, "CVV") }
        }
    }
}

@Composable
fun LoginDetail(l: Login, reused: Boolean) {
    val app = LocalApp.current
    val weak = Strength.isWeak(l.password)
    var reveal by remember(l.id) { mutableStateOf(false) }
    DetailScaffold(l.site, {
        RoundIcon(Icons.Filled.Edit, "Edit") { app.sheet = Sheet.LoginEdit(l) }
        Spacer(Modifier.width(10.dp))
        RoundIcon(Icons.Filled.Delete, "Delete") { app.store.update { v -> v.copy(logins = v.logins.filter { it.id != l.id }) }; app.openId = null }
    }) {
        KeyView(l.site.firstOrNull()?.uppercase() ?: " ", keyPalettes[1], keyCuts(l.password), weak || reused, 110.dp, 250.dp,
            Modifier.lean(rememberDeviceTilt(), 12f).arrive(0))
        if (weak) Callout("This password is weak — easy to guess. Generate a stronger one.")
        if (reused) Callout("This password is used on another account too.")
        // password plate: digits blue, symbols pink when revealed
        Row(Modifier.fillMaxWidth().glass(RoundedCornerShape(20.dp), LocalDark.current, Route.Passwords.tint.copy(alpha = 0.3f), strong = true)
            .padding(horizontal = 18.dp, vertical = 16.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(
                if (!reveal) androidx.compose.ui.text.AnnotatedString("•".repeat(14)) else buildAnnotatedString {
                    l.password.forEach { ch ->
                        withStyle(SpanStyle(color = when { ch.isDigit() -> hex(0x4DA3FF); !ch.isLetterOrDigit() -> hex(0xFF6FA8); else -> LocalContentColor() })) { append(ch) }
                    }
                },
                fontFamily = FontFamily.Monospace, fontSize = 20.sp, fontWeight = FontWeight.SemiBold, color = LocalContentColor(), modifier = Modifier.weight(1f),
            )
            SmallIcon(if (reveal) Icons.Filled.VisibilityOff else Icons.Filled.Visibility) { reveal = !reveal }
            Spacer(Modifier.width(8.dp))
            SmallIcon(Icons.Filled.ContentCopy) { app.copy(l.password, "Password") }
        }
        FieldGroup {
            FieldRow("Username", l.username) { app.copy(l.username, "Username", false) }
            Row(Modifier.fillMaxWidth().padding(vertical = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("Strength", fontSize = 11.sp, color = LocalContentColor().copy(alpha = 0.55f), modifier = Modifier.weight(1f))
                StrengthBar(Strength.score(l.password))
            }
            Box(Modifier.fillMaxWidth().height(0.5.dp).background(LocalContentColor().copy(alpha = 0.1f)))
            Row(Modifier.fillMaxWidth().padding(vertical = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("Time to crack by brute force", fontSize = 11.sp, color = LocalContentColor().copy(alpha = 0.55f), modifier = Modifier.weight(1f))
                Text(if (weak) "Easy to guess" else Strength.crackTime(l.password), fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
                    color = if (weak) hex(0xFF9F0A) else LocalContentColor())
            }
        }
    }
}

@Composable
fun StrengthBar(score: Int) {
    val colors = listOf(hex(0xFF453A), hex(0xFF9F0A), hex(0xFFD60A), hex(0x34C759))
    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        repeat(4) { i -> Box(Modifier.size(28.dp, 5.dp).background(if (i < score) colors[(score - 1).coerceIn(0, 3)] else LocalContentColor().copy(alpha = 0.15f), RoundedCornerShape(50))) }
    }
}

@Composable
fun Callout(text: String) {
    Row(Modifier.fillMaxWidth().background(hex(0xFF9F0A).copy(alpha = 0.14f), RoundedCornerShape(14.dp)).padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.Filled.Warning, null, tint = hex(0xFF9F0A), modifier = Modifier.size(16.dp))
        Spacer(Modifier.width(8.dp))
        Text(text, fontSize = 13.sp, color = hex(0xFF9F0A))
    }
}

@Composable
fun CodeDetail(a: OTPAccount) {
    val app = LocalApp.current
    val left = TOTP.secondsLeft(a.period, app.now)
    val code = TOTP.code(a.secret, app.now, a.digits, a.period)
    val next = TOTP.code(a.secret, app.now + a.period * 1000L, a.digits, a.period)
    val urgent = left <= 5
    DetailScaffold(a.issuer.ifEmpty { "Account" }, {
        RoundIcon(Icons.Filled.Delete, "Delete") { app.store.update { v -> v.copy(otps = v.otps.filter { it.id != a.id }) }; app.openId = null }
    }) {
        TokenFob(a.issuer.ifEmpty { "Account" }, code, left, a.period, codePalettes[0], 190.dp, 300.dp, Modifier.lean(rememberDeviceTilt(), 12f).arrive(0))
        var copied by remember { mutableStateOf(false) }
        androidx.compose.runtime.LaunchedEffect(copied) { if (copied) { kotlinx.coroutines.delay(1300); copied = false } }
        val fraction by animateFloatAsState(left.toFloat() / a.period, tween(if (left == a.period) 300 else 1000, easing = androidx.compose.animation.core.LinearEasing), label = "ring")
        Row(Modifier.fillMaxWidth().arrive(1).pressTilt { code?.let { app.copy(it, "${a.issuer} code"); copied = true } }
            .glass(RoundedCornerShape(22.dp), LocalDark.current, Route.Codes.tint.copy(alpha = 0.35f), strong = true)
            .padding(horizontal = 22.dp, vertical = 16.dp), verticalAlignment = Alignment.CenterVertically) {
            androidx.compose.animation.AnimatedContent(if (copied) "Copied" else code?.let(::spaced) ?: "––– –––", Modifier.weight(1f),
                transitionSpec = { (androidx.compose.animation.slideInVertically { it } + androidx.compose.animation.fadeIn()) togetherWith
                    (androidx.compose.animation.slideOutVertically { -it } + androidx.compose.animation.fadeOut()) }, label = "code") { t ->
                Text(t, fontSize = 40.sp, fontWeight = FontWeight.SemiBold, fontFamily = FontFamily.Monospace,
                    color = if (copied) hex(0x34C759) else if (urgent) hex(0xFF453A) else LocalContentColor())
            }
            Box(Modifier.size(42.dp), contentAlignment = Alignment.Center) {
                val tint = if (urgent) hex(0xFF453A) else Route.Codes.tint
                val track = LocalContentColor().copy(alpha = 0.12f)
                Canvas(Modifier.matchParentSize()) {
                    drawCircle(track, style = androidx.compose.ui.graphics.drawscope.Stroke(4.dp.toPx()))
                    drawArc(tint, -90f, 360f * fraction, false, style = androidx.compose.ui.graphics.drawscope.Stroke(4.dp.toPx(), cap = androidx.compose.ui.graphics.StrokeCap.Round))
                }
                Text("$left", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = LocalContentColor())
            }
        }
        Text("Tap the code to copy it", fontSize = 12.sp, color = LocalContentColor().copy(alpha = 0.5f))
        FieldGroup {
            FieldRow("Next code", next?.let(::spaced) ?: "—", mono = true)
            FieldRow("Account", a.account) { app.copy(a.account, "Account", false) }
            FieldRow("Refreshes", "Every ${a.period} seconds · ${a.digits} digits", divider = false)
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
