package app.tessera.android

import androidx.activity.compose.BackHandler
import androidx.compose.animation.*
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Weak or reused keys. */
val Vault.issues: List<Login> get() { val reused = reusedIds; return logins.filter { Strength.isWeak(it.password) || it.id in reused } }

// MARK: Shell — a stack of full pages that slide over each other, with sheets and dialogs on top

@Composable
fun Root() {
    val app = LocalApp.current
    LaunchedEffect(Unit) { while (true) { app.now = System.currentTimeMillis(); delay(1000) } }
    LaunchedEffect(app.toast) { if (app.toast != null) { delay(2200); app.toast = null } }
    BackHandler(app.confirm != null || app.sheet != null || app.stack.size > 1) {
        when { app.confirm != null -> app.confirm = null; app.sheet != null -> app.sheet = null; else -> app.back() }
    }
    val covered by animateFloatAsState(if (app.sheet != null || app.confirm != null) 1f else 0f, tween(250), label = "cover")
    val saved = rememberSaveableStateHolder()
    Box(Modifier.fillMaxSize().background(DS.page)) {
        AnimatedContent(app.stack.last(), Modifier.fillMaxSize().then(if (covered > 0f) Modifier.blur(4.dp * covered) else Modifier), label = "page", contentKey = { it.id }, transitionSpec = {
            // the deeper page always lies on top and travels the full width; the one beneath shifts 30% and dims
            if (app.forward) ContentTransform(slideInHorizontally(eased(500)) { it }, slideOutHorizontally(eased(500)) { -it * 3 / 10 } + fadeOut(eased(500), 0.4f), app.stack.size.toFloat(), null)
            else ContentTransform(slideInHorizontally(eased(500)) { -it * 3 / 10 } + fadeIn(eased(500), 0.4f), slideOutHorizontally(eased(500)) { it }, app.stack.size.toFloat(), null)
        }) { entry ->
            saved.SaveableStateProvider(entry.id) {
                Box(Modifier.fillMaxSize().background(DS.page)) {
                    when (val p = entry.page) {
                        Page.Home -> HomeScreen()
                        is Page.Items -> ItemsScreen(p)
                        is Page.Detail -> DarkScreen { DetailScreen(p) }
                        Page.Health -> HealthScreen()
                        Page.Sync -> SyncScreen()
                    }
                    // scrolled content fades out behind the clock
                    if (entry.page !is Page.Detail) Box(Modifier.fillMaxWidth().windowInsetsTopHeight(WindowInsets.statusBars)
                        .background(androidx.compose.ui.graphics.Brush.verticalGradient(0.7f to DS.page, 1f to DS.page.copy(alpha = 0f))))
                }
            }
        }

        Scrim(app.sheet != null) { app.sheet = null }
        val sheet = remember { mutableStateOf<Sheet?>(null) }
        app.sheet?.let { sheet.value = it }
        AnimatedVisibility(app.sheet != null, Modifier.align(Alignment.BottomCenter), enter = slideInVertically(eased(500)) { it }, exit = slideOutVertically(eased(400)) { it }) {
            when (val s = sheet.value) {
                is Sheet.CardEdit -> key(s.card.id) { CardForm(s.card) }
                is Sheet.LoginEdit -> key(s.login.id) { LoginForm(s.login) }
                is Sheet.Filter -> FilterSheet(s)
                Sheet.Code -> CodeForm()
                Sheet.Add -> AddSheet()
                null -> {}
            }
        }

        Scrim(app.confirm != null) { app.confirm = null }
        val confirm = remember { mutableStateOf<Confirm?>(null) }
        app.confirm?.let { confirm.value = it }
        AnimatedVisibility(app.confirm != null, Modifier.align(Alignment.Center), enter = scaleIn(springy(380f, 28f), 0.85f) + slideInVertically(springy(380f, 28f)) { it / 10 } + fadeIn(), exit = scaleOut(targetScale = 0.9f) + fadeOut()) {
            confirm.value?.let { ConfirmDialog(it) }
        }

        val message = remember { mutableStateOf("") }   // stays readable while it slides away
        app.toast?.let { message.value = it }
        AnimatedVisibility(app.toast != null, Modifier.align(Alignment.TopCenter).statusBarsPadding().padding(top = 8.dp, start = 22.dp, end = 22.dp),
            enter = slideInVertically(springy(380f, 28f)) { -it } + fadeIn(), exit = slideOutVertically(eased(300)) { -it } + fadeOut()) {
            Row(Modifier.fillMaxWidth().shadow(16.dp, RoundedCornerShape(24.dp)).background(Color(0xFF1F2A00), RoundedCornerShape(24.dp)).border(1.dp, Color(0xFF4A5D00), RoundedCornerShape(24.dp)).padding(8.dp),
                Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
                CircleIcon(Ico.check, DS.lime, DS.ink, 40.dp, 22.dp)
                T(message.value, 15, 700, Modifier.weight(1f), DS.lime)
            }
        }
    }
}

@Composable
private fun Scrim(on: Boolean, onTap: () -> Unit) = AnimatedVisibility(on, enter = fadeIn(), exit = fadeOut()) {
    Box(Modifier.fillMaxSize().background(Color(0x8C0A0A0E)).clickable(remember { MutableInteractionSource() }, null, onClickLabel = "Close", onClick = onTap))
}

@Composable
private fun ConfirmDialog(c: Confirm) {
    val app = LocalApp.current
    Column(Modifier.padding(24.dp).widthIn(max = 340.dp).fillMaxWidth().background(DS.sheet, RoundedCornerShape(30.dp)).clickable(remember { MutableInteractionSource() }, null) {}
        .padding(start = 22.dp, end = 22.dp, top = 26.dp, bottom = 20.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        CircleIcon(Ico.trash, Color(0xFFFFE3EA), DS.pink, 60.dp, 26.dp)
        T(c.title, 20, 700, Modifier.padding(top = 14.dp), lines = 2, align = TextAlign.Center)
        T(c.message, 15, 500, Modifier.padding(top = 6.dp), DS.muted, 4, TextAlign.Center)
        Row(Modifier.padding(top = 22.dp), Arrangement.spacedBy(10.dp)) {
            GhostButton("Cancel", Modifier.weight(1f)) { app.confirm = null }
            SolidButton("Delete", DS.red, Modifier.weight(1f)) { app.confirm = null; c.onConfirm() }
        }
    }
}

// MARK: Home

@Composable
fun HomeScreen() {
    val app = LocalApp.current
    val v = app.store.vault
    val issues = v.issues
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).safeDrawingPadding().padding(start = 22.dp, end = 22.dp, top = 14.dp, bottom = 32.dp)) {
        TopBar(left = { IconButton(Ico.dots, "Vault health", dot = issues.isNotEmpty()) { app.go(Page.Health) } }) {
            IconButton(Ico.search, "Search everything") { app.go(Page.Items(null, search = true)) }
            IconButton(Ico.scan, "Sync with Mac") { app.go(Page.Sync) }
        }
        app.store.loadError?.let { Notice(it, DS.red, Color.White, Modifier.padding(bottom = 14.dp)) }

        BalanceCard("Items in your vault", v.count, if (issues.isEmpty()) "AES-256 · offline · this phone only" else "${issues.size} key${if (issues.size == 1) "" else "s"} to fix · offline") { app.go(Page.Items(null)) }

        SectionTitle("Vault", Modifier.enter(200))
        Row(Modifier.height(IntrinsicSize.Max), Arrangement.spacedBy(12.dp)) {
            ActionCard(true, Ico.plus, "Create", "New Item", "Note, card, key or code", "Create", Modifier.weight(1f).enter(300, 700, 30.dp)) { app.sheet = Sheet.Add }
            ActionCard(false, Ico.shield, "View All", "${v.count} Items", if (issues.isEmpty()) "Every key is safe" else "${issues.size} need fixing", "View All", Modifier.weight(1f).enter(420, 700, 30.dp)) { app.go(Page.Items(null)) }
        }

        SectionTitle("Sections", Modifier.reveal())
        Row(Modifier.reveal(50).fillMaxWidth().clip(RoundedCornerShape(38.dp)).background(DS.black).padding(horizontal = 6.dp, vertical = 10.dp)) {
            Route.entries.forEachIndexed { i, r ->
                Column(Modifier.weight(1f).pop(100 + i * 80).press(0.9f) { app.go(Page.Items(r)) }, horizontalAlignment = Alignment.CenterHorizontally) {
                    val fill = listOf(DS.blue, Color.White, DS.lime, DS.control)[i]
                    CircleIcon(r.icon, fill, if (i % 3 == 0) Color.White else DS.ink, 62.dp, 26.dp)
                    T(r.title, 14, 600, Modifier.padding(top = 8.dp), Color.White)
                    T("${r.count(v)}", 13, 500, color = DS.dim)
                }
            }
        }

        if (v.otps.isNotEmpty()) {
            SectionTitle("Live Codes", Modifier.reveal(), if (v.otps.size > 3) "See All Codes" else "Tap to copy", if (v.otps.size > 3) ({ app.go(Page.Items(Route.Codes)) }) else null)
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                v.otps.take(3).forEachIndexed { i, a ->
                    val left = TOTP.secondsLeft(a.period, app.now); val code = TOTP.code(a.secret, app.now, a.digits, a.period)
                    SmallRow(i, a.issuer.ifEmpty { "Account" }, a.account, { code?.let { app.copy(it, "${a.issuer} code") } }, Modifier.reveal(i * 60), letter = a.issuer) {
                        T(code?.let(::spaced) ?: "––– –––", 19, 700)
                        Box(Modifier.size(34.dp), Alignment.Center) { TimerRing(left, a.period, color = DS.blue); T("$left", 12, 700) }
                    }
                }
            }
        }

        val recent = (v.notes.map { it.updated to it } + v.logins.map { it.updated to it }).sortedByDescending { it.first }.take(4).map { it.second }
        if (recent.isNotEmpty()) {
            SectionTitle("Recent", Modifier.reveal(), "See All") { app.go(Page.Items(null)) }
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                recent.forEachIndexed { i, it ->
                    when (it) {
                        is Note -> SmallRow(i, it.title.ifEmpty { "Untitled" }, it.preview, { app.go(Page.Detail(Route.Notes, it.id)) }, Modifier.reveal(i * 60), Ico.note) { T(relativeDay(it.updated), 13, 500, color = DS.muted) }
                        is Login -> SmallRow(i, it.site, it.username.ifEmpty { "No username" }, { app.go(Page.Detail(Route.Passwords, it.id)) }, Modifier.reveal(i * 60), Ico.key) { T(relativeDay(it.updated), 13, 500, color = DS.muted) }
                    }
                }
            }
        }
    }
}

val Note.preview get() = body.lines().filter { it.isNotBlank() }.take(2).joinToString(" · ").ifEmpty { "A blank page" }
val Note.words get() = body.split(Regex("\\s+")).count { it.isNotEmpty() }

/** Black silk card with a blue arrow in its notched corner. */
@Composable
private fun BalanceCard(caption: String, count: Int, detail: String, onOpen: () -> Unit) {
    Box(Modifier.enter(100, 700, from = 0.94f).fillMaxWidth().heightIn(min = 140.dp)) {
        On(Color.White) {
            Column(Modifier.fillMaxWidth().heightIn(min = 140.dp).clip(RoundedCornerShape(26.dp)).silk(if (LocalDark.current) Color(0xFF262626) else Color(0xFF0D0D0D)).padding(start = 24.dp, end = 24.dp, top = 22.dp, bottom = 20.dp)) {
                T(caption, 16, 500, Modifier.padding(end = 60.dp), Color(0xFFC9C9C9))
                CountUp(count, 38, modifier = Modifier.padding(top = 8.dp)) { "$it item${if (it == 1) "" else "s"}" }
                T(detail, 14, 500, Modifier.padding(top = 2.dp), DS.dim)
            }
        }
        Box(Modifier.align(Alignment.TopEnd).size(72.dp).background(DS.page, RoundedCornerShape(bottomStart = 26.dp)), Alignment.TopEnd) {
            Box(Modifier.press(0.88f, onClick = onOpen).size(60.dp).shadow(10.dp, CircleShape, ambientColor = DS.blue, spotColor = DS.blue).background(DS.blue, CircleShape), Alignment.Center) {
                Icon(Ico.arrowUpRight, "Open all items", Modifier.size(23.dp), tint = Color.White)
            }
        }
    }
}

/** One of the two big cards under "Vault". */
@Composable
private fun ActionCard(blue: Boolean, icon: androidx.compose.ui.graphics.vector.ImageVector, small: String, big: String, sub: String, button: String, modifier: Modifier, onClick: () -> Unit) {
    On(if (blue) Color.White else DS.text) {
        Box(modifier.press(0.97f, onClick = onClick).fillMaxHeight().background(if (blue) DS.blue else DS.grey, RoundedCornerShape(26.dp)).padding(horizontal = 16.dp, vertical = 18.dp)) {
            Column {
                CircleIcon(icon, if (blue) Color.White else DS.ink, if (blue) DS.ink else Color.White, 46.dp, 23.dp)
                T(small, 15, 500, Modifier.padding(top = 14.dp).alpha(0.85f))
                T(big, 24, 600, Modifier.padding(top = 2.dp, bottom = 6.dp))
                T(sub, 13, 400, Modifier.weight(1f).alpha(0.85f), lines = 2)
                Box(Modifier.padding(top = 14.dp).fillMaxWidth().heightIn(min = 46.dp).background(if (blue) DS.lime else DS.ink, CircleShape), Alignment.Center) {
                    T(button, 16, 600, color = if (blue) DS.ink else Color.White)
                }
            }
            if (blue) Star(22.dp, Modifier.align(Alignment.TopEnd).padding(top = 6.dp, end = 4.dp), Color.White.copy(alpha = 0.85f))
        }
    }
}

// MARK: Items — every section's list, with search, filter and chart

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ItemsScreen(page: Page.Items) {
    val app = LocalApp.current
    val v = app.store.vault
    val scope = rememberCoroutineScope()
    var filterName by rememberSaveable { mutableStateOf(page.filter?.name) }
    val filter = filterName?.let(Route::valueOf)
    var searching by rememberSaveable { mutableStateOf(page.search) }
    var query by rememberSaveable { mutableStateOf("") }
    val q = query.trim()
    BackHandler(searching && app.sheet == null && app.confirm == null) { searching = false; query = "" }

    // searching looks through everything in the current filter
    fun hit(vararg s: String) = q.isEmpty() || s.any { it.contains(q, true) }
    fun on(r: Route) = filter == null || filter == r
    val notes = if (on(Route.Notes)) v.notes.filter { hit(it.title, it.body) }.sortedByDescending { it.updated } else emptyList()
    val keys = if (on(Route.Passwords)) v.logins.filter { hit(it.site, it.username) }.sortedBy { it.site.lowercase() } else emptyList()
    val cards = if (on(Route.Cards)) v.cards.filter { hit(it.nickname, it.holder, it.brand) } else emptyList()
    val codes = if (on(Route.Codes)) v.otps.filter { hit(it.issuer, it.account) } else emptyList()
    val rows: List<Any> = if (filter == Route.Cards) emptyList() else codes + notes + keys + cards
    val shown = if (filter == Route.Cards) cards.size else rows.size
    val total = filter?.count(v) ?: v.count
    val reused = v.reusedIds
    val chart = remember(filter, v) { when (filter) { null -> activityChart(v.notes.map { it.updated } + v.logins.map { it.updated }); Route.Notes -> activityChart(v.notes.map { it.updated }); Route.Passwords -> strengthChart(v.logins); else -> null } }
    var leaving by remember { mutableStateOf<String?>(null) }

    Box(Modifier.fillMaxSize()) {
        LazyColumn(Modifier.fillMaxSize(), contentPadding = WindowInsets.safeDrawing.asPaddingValues()) {
            item("head") {
                Column(Modifier.padding(start = 22.dp, end = 22.dp, top = 14.dp)) {
                    TopBar(filter?.title ?: "All Items", { IconButton(Ico.back, "Back") { app.back() } }) {
                        IconButton(if (searching) Ico.x else Ico.search, if (searching) "Close search" else "Search") { searching = !searching; query = "" }
                    }
                    AnimatedVisibility(searching, enter = expandVertically(eased(350)) + fadeIn(eased(350)), exit = shrinkVertically(eased(350)) + fadeOut(eased(350))) {
                        SearchField(query, { query = it }, "Site, card, note or account", Modifier.padding(bottom = 18.dp))
                    }
                    Row(Modifier.enter(100, y = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                        val open = { app.sheet = Sheet.Filter(filter) { filterName = it?.name } }
                        Column(Modifier.weight(1f)) {
                            Row(Modifier.press(0.95f, onClick = open).heightIn(min = 36.dp).background(DS.grey, CircleShape).padding(horizontal = 14.dp), Arrangement.spacedBy(7.dp), Alignment.CenterVertically) {
                                Icon(Ico.sliders, null, Modifier.size(16.dp)); T(filter?.title ?: "Everything", 14, 700)
                            }
                            T(if (filter == Route.Passwords) "Key strength · ${filter.counted(total)}" else "In your vault", 18, 500, Modifier.padding(top = 8.dp), DS.muted)
                            if (filter == Route.Passwords && total > 0) CountUp(v.logins.sumOf { Strength.score(it.password) } * 25 / total, 44) { "$it%" }
                            else CountUp(total, 44) { n -> filter?.counted(n) ?: "$n item${if (n == 1) "" else "s"}" }
                        }
                        Box(Modifier.press(0.9f, onClick = open).size(54.dp, 82.dp).then(if (filter != null) Modifier.background(DS.black, CircleShape) else Modifier.border(1.5.dp, DS.text, CircleShape)), Alignment.Center) {
                            Icon(Ico.sliders, "Choose a section", Modifier.size(26.dp), tint = if (filter != null) DS.lime else DS.text)
                        }
                    }
                }
            }
            if (chart != null && q.isEmpty()) item("chart") { LineChart(chart, Modifier.padding(top = 24.dp)) }
            item("title") { SectionTitle(if (q.isNotEmpty()) "Results" else if (filter == Route.Cards) "Your Cards" else "All ${filter?.title ?: "Items"}", Modifier.padding(horizontal = 22.dp).reveal(), "$shown shown") }
            if (shown == 0) item("empty") { T(if (q.isNotEmpty()) "Nothing matches \"$q\"" else "Nothing here yet. Tap + to add ${filter?.let { "a ${it.one}" } ?: "something"}.", 16, 500, Modifier.fillMaxWidth().padding(22.dp), DS.muted, 3, TextAlign.Center) }
            if (filter == Route.Cards) item("wallet") {
                // wallet: each card tucked behind the next, its top strip showing
                Box(Modifier.padding(horizontal = 22.dp)) { Overlap(74.dp) { cards.forEachIndexed { i, c -> WalletSlot(c, { app.go(Page.Detail(Route.Cards, c.id)) }, Modifier.enter(minOf(i, 5) * 80, y = 60.dp)) } } }
            }
            itemsIndexed(rows, key = { _, it -> idOf(it) }) { i, it ->
                val out by animateFloatAsState(if (leaving == idOf(it)) 1f else 0f, eased(300), label = "leave")
                val m = Modifier.animateItem(fadeInSpec = null, fadeOutSpec = null).padding(start = 22.dp, end = 22.dp, bottom = 14.dp).reveal(minOf(i, 5) * 60, 30.dp)
                    .graphicsLayer { translationX = -80.dp.toPx() * out; alpha = 1 - out }
                when (it) {
                    is Note -> BigRow(i, it.title.ifEmpty { "Untitled" }, "${relativeDay(it.updated)}  •  ${it.words} word${if (it.words == 1) "" else "s"}", "", { app.go(Page.Detail(Route.Notes, it.id)) }, m, it.preview,
                        { Icon(Ico.note, null, Modifier.size(32.dp)) }, Ico.trash, "Delete note") {
                        app.confirm = Confirm("Delete this note?", "\"${it.title.ifEmpty { "Untitled" }}\" will be gone for good.") {
                            scope.launch { leaving = it.id; delay(300); app.store.update { v -> v.copy(notes = v.notes.filter { n -> n.id != it.id }) } }
                        }
                    }
                    is Login -> BigRow(i, it.site, it.username.ifEmpty { "No username" }, if (it.id in reused && !Strength.isWeak(it.password)) "Reused" else strengthWord(Strength.score(it.password)), { app.go(Page.Detail(Route.Passwords, it.id)) }, m, "",
                        { T(it.site.initial(), 30, 700, Modifier) }, Ico.copy, "Copy password") { app.copy(it.password, "Password") }
                    is Card -> BigRow(i, it.nickname.ifEmpty { it.brand }, "${it.brand}  •  ${it.expiry}", "•• ${it.last4}", { app.go(Page.Detail(Route.Cards, it.id)) }, m, "",
                        { Icon(Ico.card, null, Modifier.size(32.dp)) }, Ico.copy, "Copy card number") { app.copy(it.digits, "Card number") }
                    is OTPAccount -> {
                        val left = TOTP.secondsLeft(it.period, app.now); val code = TOTP.code(it.secret, app.now, it.digits, it.period)
                        BigRow(i, it.issuer.ifEmpty { "Account" }, it.account.ifEmpty { "${left}s left" }, code?.let(::spaced) ?: "––– –––", { app.go(Page.Detail(Route.Codes, it.id)) }, m, "",
                            { T(it.issuer.initial(), 30, 700); Box(Modifier.size(76.dp).padding(3.dp)) { TimerRing(left, it.period, color = DS.blue, width = 4.dp) } }, Ico.copy, "Copy code") { code?.let { c -> app.copy(c, "${it.issuer} code") } }
                    }
                }
            }
            item("foot") { Spacer(Modifier.height(96.dp)) }
        }
        if (!WindowInsets.isImeVisible) Box(Modifier.align(Alignment.BottomEnd).safeDrawingPadding().padding(22.dp).pop(500).pulse().press(0.88f) { if (filter != null) app.add(filter) else app.sheet = Sheet.Add }
            .size(68.dp).background(DS.lime, CircleShape), Alignment.Center) { Icon(Ico.plus, "Add ${filter?.one ?: "item"}", Modifier.size(27.dp), tint = DS.ink) }
    }
}

private fun idOf(x: Any) = when (x) { is Note -> x.id; is Login -> x.id; is Card -> x.id; is OTPAccount -> x.id; else -> "" }

// MARK: Vault health — sync, and what needs attention

@Composable
fun HealthScreen() {
    val app = LocalApp.current
    val v = app.store.vault
    val issues = v.issues
    val covered = v.logins.count { l -> v.otps.any { o -> o.issuer.isNotBlank() && l.site.contains(o.issuer, true) } }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).safeDrawingPadding().padding(start = 22.dp, end = 22.dp, top = 14.dp, bottom = 32.dp)) {
        TopBar("Vault Health", { IconButton(Ico.back, "Back") { app.back() } }) { Spacer(Modifier.width(52.dp)) }
        On(Color.White) {
            Column(Modifier.enter(100, 700, from = 0.94f).fillMaxWidth().clip(RoundedCornerShape(28.dp)).silk(if (LocalDark.current) Color(0xFF262626) else Color(0xFF0D0D0D)).padding(horizontal = 22.dp, vertical = 26.dp),
                horizontalAlignment = Alignment.CenterHorizontally) {
                Box(Modifier.size(112.dp).background(if (issues.isEmpty()) DS.lime else DS.amber, CircleShape).padding(4.dp)) { CircleIcon(Ico.shield, DS.blue, Color.White, 104.dp, 46.dp) }
                T(if (issues.isEmpty()) "Everything looks safe" else "${issues.size} key${if (issues.size == 1) "" else "s"} to fix", 24, 700, Modifier.padding(top = 16.dp), lines = 2, align = TextAlign.Center)
                T("AES-256 · offline · this phone only", 13, 500, Modifier.padding(top = 4.dp, bottom = 18.dp), DS.dim)
                SolidButton("Sync with Mac", DS.lime, Modifier.fillMaxWidth(), Ico.scan, DS.ink) { app.go(Page.Sync) }
            }
        }
        SectionTitle("Needs Attention", Modifier.reveal(), "${issues.size}")
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            if (issues.isEmpty()) T("You're all caught up.", 16, 500, Modifier.fillMaxWidth().padding(vertical = 14.dp), DS.muted, align = TextAlign.Center)
            issues.forEachIndexed { i, l ->
                SmallRow(2, if (Strength.isWeak(l.password)) "${l.site} is weak" else "${l.site} is reused", if (Strength.isWeak(l.password)) "Easy to guess · tap to fix" else "Same password on another account", { app.go(Page.Detail(Route.Passwords, l.id)) },
                    Modifier.reveal(minOf(i, 5) * 50), Ico.bell)
            }
            if (v.logins.isNotEmpty()) SmallRow(0, "Codes cover $covered of ${v.logins.size} keys", "Two-step codes stop a stolen password", { app.go(Page.Items(Route.Codes)) }, Modifier.reveal(100), Ico.clock)
        }
    }
}

// MARK: Lock — shown until the fingerprint / phone lock lets you in

@Composable
fun LockScreen() {
    val app = LocalApp.current
    LaunchedEffect(Unit) { app.unlock() }
    Column(Modifier.fillMaxSize().background(DS.ink).systemBarsPadding().padding(22.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        T("Tessera", 20, 700, Modifier.enter(ms = 500, y = (-16).dp).padding(top = 14.dp))
        Spacer(Modifier.weight(1f))
        Column(Modifier.enter(100, 700, from = 0.94f).fillMaxWidth().clip(RoundedCornerShape(34.dp)).silk(Color(0xFF242424)).padding(horizontal = 24.dp, vertical = 40.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Box(Modifier.size(128.dp).background(DS.lime, CircleShape).padding(4.dp)) { CircleIcon(Ico.finger, DS.blue, Color.White, 120.dp, 64.dp) }
            T("Vault Locked", 34, 700, Modifier.padding(top = 24.dp))
            T(app.lockError?.let { "$it. Tap to try again." } ?: "Use your fingerprint, or your phone's PIN, pattern or password.", 16, 500, Modifier.padding(top = 8.dp), Color(0xFFC9C9C9), 4, TextAlign.Center)
        }
        Spacer(Modifier.weight(1f))
        ActionBar("Tap to unlock", Ico.finger, "Unlock", Modifier.enter(300), left = { Star(30.dp) }) { app.unlock() }
    }
}
