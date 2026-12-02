package app.tessera.android

import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import android.os.Bundle
import android.os.PersistableBundle
import androidx.activity.ComponentActivity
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

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val app = AppState(VaultStore(applicationContext), applicationContext)
        setContent {
            val dark = isSystemInDarkTheme()
            MaterialTheme(colorScheme = if (dark) darkColorScheme() else lightColorScheme()) {
                CompositionLocalProvider(LocalApp provides app, LocalDark provides dark) { Root() }
            }
        }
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

fun stampText(ms: Double): String {
    val r = relativeDay(ms)
    return if (r.contains(":")) "TODAY" else r.uppercase()
}

// MARK: Root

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
        LivingBackground(if (app.syncing) Route.Codes else if (app.route == Route.Home) app.homeFocus else app.route)
        AnimatedContent(
            targetState = Triple(app.route, app.openId, app.syncing),
            transitionSpec = { (fadeIn() + scaleIn(initialScale = 0.97f)) togetherWith fadeOut() },
            label = "screen",
        ) { (route, open, syncing) ->
            Box(Modifier.fillMaxSize().statusBarsPadding()) {
                when {
                    syncing -> SyncScreen()
                    route == Route.Home -> HomeScreen()
                    open != null -> DetailScreen(route, open)
                    else -> SectionScreen(route)
                }
            }
        }
        if (!app.syncing && app.openId == null) Dock(Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 12.dp))

        // sheets: scrim fades, panel springs up from the bottom (and back down)
        val last = remember { mutableStateOf<Sheet?>(null) }
        app.sheet?.let { last.value = it }
        AnimatedVisibility(app.sheet != null, enter = fadeIn(), exit = fadeOut()) {
            Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.4f)).clickable(remember { MutableInteractionSource() }, null) { app.sheet = null })
        }
        AnimatedVisibility(app.sheet != null, Modifier.align(Alignment.BottomCenter),
            enter = slideInVertically(spring(dampingRatio = 0.82f, stiffness = 380f)) { it },
            exit = slideOutVertically(androidx.compose.animation.core.tween(220)) { it }) {
            when (val s = last.value) {
                is Sheet.CardEdit -> androidx.compose.runtime.key(s.card.id) { CardForm(s.card) }
                is Sheet.LoginEdit -> androidx.compose.runtime.key(s.login.id) { LoginForm(s.login) }
                Sheet.Code -> CodeForm()
                null -> {}
            }
        }

        AnimatedVisibility(app.toast != null, Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 96.dp),
            enter = slideInVertically { it } + fadeIn(), exit = slideOutVertically { it } + fadeOut()) {
            val dark = LocalDark.current
            Row(Modifier.glass(RoundedCornerShape(50), dark, strong = true).padding(horizontal = 18.dp, vertical = 11.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Filled.CheckCircle, null, tint = hex(0x34C759), modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text(app.toast ?: "", fontSize = 13.sp, fontWeight = FontWeight.Medium)
            }
        }
    }
}

// MARK: Dock — floating glass tab bar; the selected tab grows a tinted pill with its name, like the Mac

@Composable
fun Dock(modifier: Modifier = Modifier) {
    val app = LocalApp.current
    val dark = LocalDark.current
    var menu by remember { mutableStateOf(false) }
    val addTint by androidx.compose.animation.animateColorAsState(app.route.tint, label = "addTint")
    val addTurn by animateFloatAsState(if (menu) 45f else 0f, spring(dampingRatio = 0.6f), label = "turn")
    Row(modifier, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(Modifier.shadow(16.dp, RoundedCornerShape(50))
            .background(if (dark) hex(0x2E2A35).copy(alpha = 0.96f) else Color.White.copy(alpha = 0.95f), RoundedCornerShape(50))
            .glass(RoundedCornerShape(50), dark, strong = true).padding(5.dp).animateContentSize(spring(dampingRatio = 0.8f, stiffness = 500f)),
            verticalAlignment = Alignment.CenterVertically) {
            Route.entries.forEach { r ->
                val sel = app.route == r
                val pill by androidx.compose.animation.animateColorAsState(if (sel) r.tint.copy(alpha = 0.22f) else Color.Transparent, label = "pill")
                Row(
                    Modifier.height(42.dp).clip(RoundedCornerShape(50)).background(pill)
                        .then(if (sel) Modifier.border(0.8.dp, r.tint.copy(alpha = 0.45f), RoundedCornerShape(50)) else Modifier)
                        .pressTilt { app.go(r) }
                        .padding(horizontal = if (sel) 14.dp else 11.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(r.icon, r.title, tint = if (sel) r.tint else LocalContentColor().copy(alpha = 0.75f), modifier = Modifier.size(21.dp))
                    AnimatedVisibility(sel, enter = fadeIn() + androidx.compose.animation.expandHorizontally(), exit = fadeOut() + androidx.compose.animation.shrinkHorizontally()) {
                        Text(r.title, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = LocalContentColor(), modifier = Modifier.padding(start = 7.dp), maxLines = 1)
                    }
                }
            }
        }
        Box {
            Box(
                Modifier.size(50.dp).shadow(10.dp, CircleShape, spotColor = addTint).background(addTint, CircleShape)
                    .border(1.dp, Color.White.copy(alpha = 0.35f), CircleShape)
                    .pressTilt {
                        when (app.route) {
                            Route.Home -> menu = true
                            Route.Notes -> app.newNote()
                            Route.Cards -> app.sheet = Sheet.CardEdit(Card(style = app.store.vault.cards.size))
                            Route.Passwords -> app.sheet = Sheet.LoginEdit(Login())
                            Route.Codes -> app.sheet = Sheet.Code
                        }
                    },
                contentAlignment = Alignment.Center,
            ) { Icon(Icons.Filled.Add, "Add", tint = Color.White, modifier = Modifier.size(24.dp).rotate(addTurn)) }
            DropdownMenu(menu, { menu = false }) {
                DropdownMenuItem({ Text("New note") }, { menu = false; app.newNote() }, leadingIcon = { Icon(Route.Notes.icon, null, tint = Route.Notes.tint) })
                DropdownMenuItem({ Text("Add card") }, { menu = false; app.sheet = Sheet.CardEdit(Card(style = app.store.vault.cards.size)) }, leadingIcon = { Icon(Route.Cards.icon, null, tint = Route.Cards.tint) })
                DropdownMenuItem({ Text("Add password") }, { menu = false; app.sheet = Sheet.LoginEdit(Login()) }, leadingIcon = { Icon(Route.Passwords.icon, null, tint = Route.Passwords.tint) })
                DropdownMenuItem({ Text("Add code") }, { menu = false; app.sheet = Sheet.Code }, leadingIcon = { Icon(Route.Codes.icon, null, tint = Route.Codes.tint) })
            }
        }
    }
}

@Composable fun LocalContentColor(): Color = if (LocalDark.current) Color.White else hex(0x1C1C22)
fun Modifier.clip50() = this.then(Modifier.graphicsLayer { shape = RoundedCornerShape(50); clip = true })

// MARK: Home — clock, sync and seal, then the four objects stacked full-width, each rising out of its glass pocket

@Composable
fun HomeScreen() {
    val app = LocalApp.current
    val dark = LocalDark.current
    val v = app.store.vault
    val tilt = rememberDeviceTilt()
    val pulse by rememberPulse()
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 120.dp)) {
        Spacer(Modifier.height(14.dp))
        Column(Modifier.arrive(0)) {
            Text(SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date(app.now)), fontSize = 64.sp, fontWeight = FontWeight.Bold,
                letterSpacing = (-1).sp, color = LocalContentColor())
            Text(SimpleDateFormat("EEEE, d MMMM", Locale.getDefault()).format(Date(app.now)), fontSize = 17.sp, fontWeight = FontWeight.Medium,
                color = LocalContentColor().copy(alpha = 0.6f))
            Spacer(Modifier.height(18.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                // vault seal: pulsing green lock, like the Mac's
                Row(Modifier.weight(1f).glass(RoundedCornerShape(50), dark, strong = true).padding(start = 10.dp, end = 14.dp, top = 9.dp, bottom = 9.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(28.dp), contentAlignment = Alignment.Center) {
                        Box(Modifier.size(28.dp).graphicsLayer { val s = 0.85f + pulse * 0.4f; scaleX = s; scaleY = s; alpha = 1f - pulse }
                            .background(hex(0x34C759).copy(alpha = 0.3f), CircleShape))
                        Icon(Icons.Filled.Lock, null, tint = hex(0x34C759), modifier = Modifier.size(15.dp))
                    }
                    Spacer(Modifier.width(8.dp))
                    Column {
                        Text("Sealed on this phone", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = LocalContentColor(), maxLines = 1)
                        Text("${v.count} item${if (v.count == 1) "" else "s"} · AES-256 · no network", fontSize = 11.sp, color = LocalContentColor().copy(alpha = 0.6f), maxLines = 1)
                    }
                }
                Box(Modifier.size(52.dp).glass(CircleShape, dark, Route.Codes.tint.copy(alpha = 0.6f), strong = true).pressTilt { app.syncing = true },
                    contentAlignment = Alignment.Center) {
                    Icon(Icons.Filled.QrCodeScanner, "Sync from Mac", tint = Route.Codes.tint, modifier = Modifier.size(22.dp))
                }
            }
        }
        app.store.loadError?.let {
            Spacer(Modifier.height(10.dp))
            Text(it, color = hex(0xFF6B6B), fontSize = 12.sp)
        }
        Spacer(Modifier.height(30.dp))
        listOf(Route.Notes, Route.Cards, Route.Codes, Route.Passwords).forEachIndexed { i, r ->
            HomeTile(r, tilt, Modifier.fillMaxWidth().arrive(i + 1))
            Spacer(Modifier.height(34.dp))
        }
    }
}

private val bottomPivot = androidx.compose.ui.graphics.TransformOrigin(0.5f, 1f)

@Composable
fun HomeTile(r: Route, tilt: androidx.compose.runtime.State<androidx.compose.ui.geometry.Offset>, modifier: Modifier, caption: Boolean = true) {
    val app = LocalApp.current
    val v = app.store.vault
    val blink by rememberBlink()
    androidx.compose.foundation.layout.BoxWithConstraints(modifier) {
        val w = maxWidth
        val h = w * 0.64f
        val ow = h * 1.2f           // objects keep the Mac's proportions, centred in the wider pocket
        Column(Modifier.fillMaxWidth().pressTilt { app.homeFocus = r; app.go(r) }, horizontalAlignment = Alignment.CenterHorizontally) {
            when (r) {
                Route.Notes -> {
                    val top = v.notes.maxByOrNull { it.updated }
                    Sleeve(w, h, "NOTES", tilt, info = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(top?.title?.ifEmpty { "Untitled" } ?: "Start typing", fontFamily = TypeFace, fontWeight = FontWeight.Bold, fontSize = 16.sp,
                                color = LocalContentColor(), maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Box(Modifier.padding(start = 2.dp).size(2.dp, 17.dp).alpha(blink).background(Route.Notes.tint))
                        }
                    }) {
                        Pencil(h * 0.92f, Modifier.align(Alignment.BottomCenter).offset(x = ow * 0.33f, y = -h * 0.04f).graphicsLayer { rotationZ = 16f; transformOrigin = bottomPivot })
                        Notepad(top?.title?.ifEmpty { "Untitled" } ?: "A fresh sheet", top?.body ?: "Everything you type stays on this phone.",
                            top?.let { stampText(it.updated) }, ow * 0.5f, h * 0.84f,
                            Modifier.align(Alignment.BottomCenter).offset(x = -ow * 0.04f, y = -h * 0.1f)
                                .graphicsLayer { rotationZ = -4f; transformOrigin = bottomPivot }.alpha(if (top == null) 0.75f else 1f))
                    }
                }
                Route.Cards -> {
                    val real = v.cards.take(3)
                    val cards = real.ifEmpty { (1..3).map { Card(nickname = " ", number = "0000", style = it) } }
                    Sleeve(w, h, "WALLET", tilt, info = {
                        Text(real.firstOrNull()?.let { "${it.nickname.ifEmpty { it.brand }} ·· ${it.last4}" } ?: "Add a card",
                            fontFamily = if (real.isEmpty()) FontFamily.Default else FontFamily.Monospace, fontWeight = FontWeight.SemiBold, fontSize = 15.sp, color = LocalContentColor())
                    }) {
                        val mid = (cards.size - 1) / 2f
                        cards.forEachIndexed { i, c ->
                            CardFace(c, ow * 0.8f, modifier = Modifier.align(Alignment.BottomCenter)
                                .offset(x = ow * 0.07f * (i - mid), y = -h * 0.2f)
                                .graphicsLayer { rotationZ = (i - mid) * 10f; transformOrigin = bottomPivot }
                                .alpha(if (real.isEmpty()) 0.4f else 1f))
                        }
                    }
                }
                Route.Codes -> {
                    val real = v.otps.take(2).reversed()
                    val accs = real.ifEmpty { listOf(OTPAccount(issuer = "Google"), OTPAccount(issuer = "GitHub")) }
                    val left = TOTP.secondsLeft(30, app.now)
                    Sleeve(w, h, "CODES", tilt, info = {
                        Text(if (real.isEmpty()) "Add a code" else "New codes in ${left}s", fontFamily = if (real.isEmpty()) FontFamily.Default else FontFamily.Monospace, fontWeight = FontWeight.SemiBold,
                            fontSize = 15.sp, color = if (real.isNotEmpty() && left <= 5) hex(0xFF453A) else LocalContentColor())
                    }) {
                        accs.forEachIndexed { i, a ->
                            val front = i == accs.size - 1
                            TokenFob(a.issuer.ifEmpty { "Account" }, TOTP.code(a.secret, app.now, a.digits, a.period), TOTP.secondsLeft(a.period, app.now), a.period,
                                codePalettes[(accs.size - 1 - i) % codePalettes.size], ow * 0.34f, h * 0.84f,
                                Modifier.align(Alignment.BottomCenter)
                                    .offset(x = if (accs.size == 1) 0.dp else if (front) -ow * 0.06f else ow * 0.16f, y = -h * (if (front) 0.1f else 0.12f))
                                    .graphicsLayer { rotationZ = if (front) -5f else 12f; transformOrigin = bottomPivot }
                                    .alpha(if (real.isEmpty()) 0.45f else 1f))
                        }
                    }
                }
                else -> {
                    val reused = v.reusedIds
                    val real = v.logins.sortedByDescending { it.updated }.take(3)
                    val logins = real.ifEmpty { (0..2).map { Login(site = " ", password = "$it") } }
                    val issues = v.logins.count { Strength.isWeak(it.password) || it.id in reused }
                    Sleeve(w, h, "KEYS", tilt, info = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            if (real.isNotEmpty()) {
                                Icon(if (issues == 0) Icons.Filled.CheckCircle else Icons.Filled.Warning, null,
                                    tint = if (issues == 0) hex(0x34C759) else hex(0xFF9F0A), modifier = Modifier.size(16.dp))
                                Spacer(Modifier.width(6.dp))
                            }
                            Text(if (real.isEmpty()) "Add a password" else if (issues == 0) "All healthy" else "$issues need attention",
                                fontSize = 15.sp, fontWeight = FontWeight.SemiBold,
                                color = if (real.isEmpty()) LocalContentColor() else if (issues == 0) hex(0x34C759) else hex(0xFF9F0A))
                        }
                    }) {
                        val mid = (logins.size - 1) / 2f
                        logins.forEachIndexed { i, l ->
                            KeyView(l.site.firstOrNull()?.uppercase() ?: " ", keyPalettes[i % keyPalettes.size], keyCuts(l.password),
                                real.isNotEmpty() && (Strength.isWeak(l.password) || l.id in reused), ow * 0.21f, h * 0.86f,
                                Modifier.align(Alignment.BottomCenter).offset(x = ow * 0.17f * (i - mid), y = -h * 0.14f)
                                    .graphicsLayer { rotationZ = (i - mid) * 12f; transformOrigin = bottomPivot }
                                    .alpha(if (real.isEmpty()) 0.45f else 1f))
                        }
                    }
                }
            }
            if (caption) {
            Spacer(Modifier.height(14.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(when (r) { Route.Notes -> "Notes"; Route.Cards -> "Wallet"; Route.Codes -> "Codes"; else -> "Keys" },
                    fontSize = 22.sp, fontWeight = FontWeight.Bold, color = LocalContentColor())
                Spacer(Modifier.width(6.dp))
                Icon(Icons.Filled.NorthEast, null, tint = r.tint, modifier = Modifier.size(16.dp))
            }
            Spacer(Modifier.height(3.dp))
            Text(homeDetail(r, v), fontSize = 13.sp, color = LocalContentColor().copy(alpha = 0.6f))
            }
        }
    }
}

/** Same one-line summaries as the Mac's Home. */
fun homeDetail(r: Route, v: Vault): String = when (r) {
    Route.Notes -> v.notes.maxOfOrNull { it.updated }?.let { "${v.notes.size} note${if (v.notes.size == 1) "" else "s"} · last typed ${relativeDay(it)}" } ?: "Feed in a fresh sheet"
    Route.Cards -> if (v.cards.isEmpty()) "Add a card to fill your wallet" else "${v.cards.size} card${if (v.cards.size == 1) "" else "s"} · tap one to flip it"
    Route.Codes -> if (v.otps.isEmpty()) "Add a two-factor account" else "${v.otps.size} account${if (v.otps.size == 1) "" else "s"} · tap to copy a code"
    else -> {
        val reused = v.reusedIds
        val issues = v.logins.count { Strength.isWeak(it.password) || it.id in reused }
        if (v.logins.isEmpty()) "Hang your first key" else "${v.logins.size} password${if (v.logins.size == 1) "" else "s"} · ${if (issues == 0) "all healthy" else "$issues need attention"}"
    }
}

/**
 * Every Home object rises out of the same glass pocket. Android can't blur what's behind a view, so the
 * pocket draws the object a second time, blurred and clipped to its own shape: real frosted glass, like the Mac.
 */
@Composable
fun Sleeve(w: Dp, h: Dp, label: String, tilt: androidx.compose.runtime.State<androidx.compose.ui.geometry.Offset>? = null,
           info: @Composable () -> Unit, hero: @Composable BoxScope.() -> Unit) {
    val dark = LocalDark.current
    val shape = RoundedCornerShape(30.dp)
    val canBlur = android.os.Build.VERSION.SDK_INT >= 31
    val leanMod = if (tilt != null) Modifier.lean(tilt) else Modifier
    Box(Modifier.size(w, h)) {
        Box(Modifier.matchParentSize().then(leanMod)) { hero() }
        Box(
            Modifier.align(Alignment.BottomCenter).fillMaxWidth().height(h * 0.46f)
                .shadow(20.dp, shape, ambientColor = Color.Black.copy(alpha = 0.35f), spotColor = Color.Black.copy(alpha = 0.35f))
                .clip(shape),
        ) {
            if (canBlur) {
                // the same objects, frosted: what the pocket "covers" shows through softly
                Box(Modifier.requiredSize(w, h).align(Alignment.BottomCenter).blur(28.dp, androidx.compose.ui.draw.BlurredEdgeTreatment.Rectangle).then(leanMod)) { hero() }
            }
            // glass body: light from the top, a clear middle, a little depth at the bottom
            Box(Modifier.matchParentSize().background(androidx.compose.ui.graphics.Brush.verticalGradient(
                // dark: smoked glass so white text stays readable over a white notepad
                if (dark) listOf(hex(0x3A3542).copy(alpha = if (canBlur) 0.55f else 0.9f), hex(0x2A2630).copy(alpha = if (canBlur) 0.62f else 0.92f), hex(0x1E1B23).copy(alpha = if (canBlur) 0.7f else 0.94f))
                else listOf(Color.White.copy(alpha = if (canBlur) 0.55f else 0.8f), Color.White.copy(alpha = if (canBlur) 0.35f else 0.7f), Color.White.copy(alpha = if (canBlur) 0.45f else 0.75f)))))
            // lit rim: bright along the top edge, fading round the sides
            Box(Modifier.matchParentSize().border(1.2.dp, androidx.compose.ui.graphics.Brush.verticalGradient(
                listOf(Color.White.copy(alpha = if (dark) 0.55f else 0.95f), Color.White.copy(alpha = 0.08f), Color.White.copy(alpha = if (dark) 0.18f else 0.5f))), shape))
            // specular streak along the top
            Box(Modifier.align(Alignment.TopCenter).padding(top = 1.dp).fillMaxWidth(0.7f).height(1.dp)
                .background(androidx.compose.ui.graphics.Brush.horizontalGradient(listOf(Color.Transparent, Color.White.copy(alpha = 0.8f), Color.Transparent))))
            Column(Modifier.matchParentSize(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                Text(label, fontSize = 11.sp, fontWeight = FontWeight.Bold, letterSpacing = 4.sp, color = LocalContentColor().copy(alpha = 0.6f))
                Spacer(Modifier.height(6.dp))
                Box(Modifier.padding(horizontal = 18.dp)) { info() }
            }
        }
    }
}

// MARK: Shared pieces

/** A glass slip in a list; tinted and slightly larger when selected. */
@Composable
fun Slip(tint: Color, onClick: () -> Unit, index: Int = 0, content: @Composable () -> Unit) {
    val dark = LocalDark.current
    // arrives with a short stagger and squashes/tilts under the finger
    Box(Modifier.fillMaxWidth().arrive(minOf(index, 8)).pressTilt(onClick)
        .glass(RoundedCornerShape(18.dp), dark, tint.copy(alpha = 0.15f)).padding(15.dp)) { content() }
}


@Composable
fun ScreenTitle(title: String, count: Int?, onBack: (() -> Unit)? = null) {
    Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(top = 14.dp, bottom = 10.dp), verticalAlignment = Alignment.Bottom) {
        if (onBack != null) {
            Box(Modifier.size(40.dp).glass(CircleShape, LocalDark.current, strong = true).clickable(onClick = onBack), contentAlignment = Alignment.Center) {
                Icon(Icons.AutoMirrored.Filled.ArrowBack, "Back", tint = LocalContentColor(), modifier = Modifier.size(20.dp))
            }
            Spacer(Modifier.width(12.dp))
        }
        Text(title, fontSize = if (onBack == null) 38.sp else 24.sp, fontWeight = FontWeight.Bold, color = LocalContentColor(),
            maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false))
        if (count != null && count > 0) {
            Spacer(Modifier.width(10.dp))
            Text("$count", fontSize = 38.sp, fontWeight = FontWeight.Light, color = LocalContentColor().copy(alpha = 0.3f))
        }
    }
}

val contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 4.dp, bottom = 120.dp)
fun Modifier.maxContent() = this.widthIn(max = 560.dp)
