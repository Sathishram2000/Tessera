package app.tessera.android

import androidx.compose.animation.core.*
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay

// The Bill Lense design system in Compose. Sizes, colours, curves and springs are its src/index.css and src/ui.jsx values.

object DS {
    val blue = Color(0xFF1F5CFF)
    val lime = Color(0xFFD4F33C)
    val ink = Color(0xFF121212)
    val control = Color(0xFF3A3A3A)
    val dim = Color(0xFF9A9A9A)
    val pink = Color(0xFFD6336C)
    val red = Color(0xFFE03131)
    val amber = Color(0xFFFFB86B)

    // light page / the same page in dark mode, built from Bill Lense's dark editor
    val page: Color @Composable get() = pick(Color.White, ink)
    val grey: Color @Composable get() = pick(Color(0xFFF0F1F3), Color(0xFF2A2A2A))
    val row: Color @Composable get() = pick(Color(0xFFF6F7F9), Color(0xFF212121))
    val sheet: Color @Composable get() = pick(Color(0xFFF2F3F5), Color(0xFF1C1C1C))
    val field: Color @Composable get() = pick(Color.White, Color(0xFF2E2E2E))
    val text: Color @Composable get() = pick(ink, Color.White)
    val muted: Color @Composable get() = pick(Color(0xFF6B6F78), Color(0xFFA5A8AE))
    /** Black cards: lifted a little in dark mode so they don't vanish into the page. */
    val black: Color @Composable get() = pick(ink, Color(0xFF2A2A2A))

    @Composable private fun pick(light: Color, dark: Color) = if (LocalDark.current) dark else light
}

val Urbanist = FontFamily(Font(R.font.urbanist_400, FontWeight.Normal), Font(R.font.urbanist_500, FontWeight.Medium),
    Font(R.font.urbanist_600, FontWeight.SemiBold), Font(R.font.urbanist_700, FontWeight.Bold), Font(R.font.urbanist_800, FontWeight.ExtraBold))

/** Digits that keep their width, so ticking codes don't jitter. */
val tabular = TextStyle(fontFeatureSettings = "tnum")

@Composable
fun T(text: String, size: Int, weight: Int = 500, modifier: Modifier = Modifier, color: Color = Color.Unspecified, lines: Int = 1,
      align: TextAlign? = null, mono: Boolean = false, spacing: TextUnit = TextUnit.Unspecified) =
    Text(text, modifier, color = color, fontSize = size.sp, fontWeight = FontWeight(weight), maxLines = lines, overflow = TextOverflow.Ellipsis, textAlign = align,
        fontFamily = if (mono) FontFamily.Monospace else null, letterSpacing = spacing, style = LocalTextStyle.current.merge(tabular))

/** Everything inside is on a fill of its own: dark fills get white text, light ones ink. */
@Composable
fun On(color: Color, content: @Composable () -> Unit) = CompositionLocalProvider(LocalContentColor provides color, content = content)

/** The always-black screens: details and the lock. */
@Composable
fun DarkScreen(content: @Composable () -> Unit) = CompositionLocalProvider(LocalDark provides true, LocalContentColor provides Color.White, content = content)

// MARK: Motion

val ease = CubicBezierEasing(0.22f, 1f, 0.36f, 1f)
fun <V> eased(ms: Int, delay: Int = 0) = tween<V>(ms, delay, ease)
/** framer-motion's { stiffness, damping }. */
fun <V> springy(stiffness: Float, damping: Float) = spring<V>(damping / (2 * kotlin.math.sqrt(stiffness)), stiffness)

/** Tappable: springs down to [scale] while pressed, with a light tick. */
fun Modifier.press(scale: Float = 0.97f, enabled: Boolean = true, onClick: () -> Unit) = composed {
    val source = remember { MutableInteractionSource() }
    val pressed by source.collectIsPressedAsState()
    val s by animateFloatAsState(if (pressed) scale else 1f, springy(550f, 30f), label = "press")
    val haptic = LocalHapticFeedback.current
    graphicsLayer { scaleX = s; scaleY = s }
        .clickable(source, null, enabled, role = Role.Button) { haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove); onClick() }
}

/** Animates in once: fades while sliding from ([x], [y]) and growing from [from]. */
fun Modifier.enter(delay: Int = 0, ms: Int = 600, y: Dp = 20.dp, x: Dp = 0.dp, from: Float = 1f) = composed {
    val p = remember { Animatable(0f) }
    LaunchedEffect(Unit) { p.animateTo(1f, eased(ms, delay)) }
    graphicsLayer { val q = 1 - p.value; alpha = p.value; translationY = y.toPx() * q; translationX = x.toPx() * q; scaleX = 1 - (1 - from) * q; scaleY = scaleX }
}

/** Like [enter], but waits until it is scrolled into view. */
fun Modifier.reveal(delay: Int = 0, y: Dp = 24.dp) = composed {
    var seen by remember { mutableStateOf(false) }
    val p by animateFloatAsState(if (seen) 1f else 0f, eased(600, delay), label = "reveal")
    onGloballyPositioned { if (!seen && it.boundsInWindow().height > 0f) seen = true }
        .graphicsLayer { alpha = p; translationY = y.toPx() * (1 - p) }
}

/** Pops in from half size, overshooting. */
fun Modifier.pop(delay: Int = 0, from: Float = 0.5f, stiffness: Float = 300f, damping: Float = 18f) = composed {
    val p = remember { Animatable(0f) }
    LaunchedEffect(Unit) { delay(delay.toLong()); p.animateTo(1f, springy(stiffness, damping)) }
    graphicsLayer { alpha = (p.value * 2).coerceIn(0f, 1f); scaleX = from + (1 - from) * p.value; scaleY = scaleX }
}

/** Number that counts up from 0. */
@Composable
fun CountUp(value: Int, size: Int, weight: Int = 600, modifier: Modifier = Modifier, ms: Int = 1400, format: (Int) -> String) {
    val n = remember { Animatable(0f) }
    LaunchedEffect(value) { n.animateTo(value.toFloat(), eased(ms, 200)) }
    T(format(Math.round(n.value)), size, weight, modifier.semantics { contentDescription = format(value) }, spacing = (-0.5).sp)
}

/** The four-point star that keeps turning. */
@Composable
fun Star(size: Dp, modifier: Modifier = Modifier, tint: Color = Color(0xFFE6E6E6)) {
    val t by rememberInfiniteTransition("star").animateFloat(0f, 1f, infiniteRepeatable(tween(2000, easing = EaseInOut), RepeatMode.Reverse), label = "star")
    Icon(Ico.sparkle, null, modifier.size(size).graphicsLayer { rotationZ = 90 * t; scaleX = 1 + 0.2f * t; scaleY = scaleX }, tint = tint)
}

/** Rings of [color] spreading out from a circle. */
fun Modifier.pulse(color: Color = DS.lime) = composed {
    val t by rememberInfiniteTransition("pulse").animateFloat(0f, 1f, infiniteRepeatable(tween(2000, easing = LinearOutSlowInEasing)), label = "pulse")
    drawBehind { drawCircle(color.copy(alpha = 0.45f * (1 - t)), size.minDimension / 2 + 14.dp.toPx() * t) }
}

// MARK: Card texture — drifting silk light and a fading pixel corner

fun Modifier.silk(base: Color, pixels: Boolean = true) = composed {
    val t by rememberInfiniteTransition("silk").animateFloat(0f, 1f, infiniteRepeatable(tween(9000, easing = EaseInOut), RepeatMode.Reverse), label = "silk")
    drawBehind {
        drawRect(base)
        val big = Size(size.width * 1.8f, size.height * 1.8f)
        translate(big.width * 0.06f * t, big.height * 0.04f * t) {
            rotate(-12f + 8f * t) { glow(big, 0.4f, 0.3f, 0.6f, 0.3f, 0.28f); glow(big, 0.6f, 0.55f, 0.5f, 0.2f, 0.12f) }
        }
        if (pixels) checker()
    }
}

private fun DrawScope.glow(box: Size, cx: Float, cy: Float, rx: Float, ry: Float, alpha: Float) {
    val c = Offset(center.x + box.width * (cx - 0.5f), center.y + box.height * (cy - 0.5f))
    val r = box.width * rx * 0.7f
    scale(1f, box.height * ry * 0.7f / r, c) { drawCircle(Brush.radialGradient(listOf(Color.White.copy(alpha = alpha), Color.Transparent), c, r), r, c) }
}

private fun DrawScope.checker() {
    val cell = 11.dp.toPx()
    val shades = floatArrayOf(0.20f, 0.05f, 0.14f, 0f)   // top-right, bottom-right, bottom-left, top-left of each 2×2 tile
    for (col in 0 until 11) for (row in 0 until 9) {
        val along = ((10 - col) / 10f + (8 - row) / 8f) / 2
        val fade = ((along - 0.3f) / 0.5f).coerceIn(0f, 1f)
        val shade = shades[if (col % 2 == 0) (if (row % 2 == 0) 1 else 0) else (if (row % 2 == 0) 2 else 3)]
        if (fade * shade > 0) drawRect(Color.White.copy(alpha = shade * fade), Offset(size.width - (col + 1) * cell, size.height - (row + 1) * cell), Size(cell, cell))
    }
}

// MARK: Buttons

@Composable
fun CircleIcon(icon: ImageVector, fill: Color, tint: Color, size: Dp = 48.dp, iconSize: Dp = 22.dp, modifier: Modifier = Modifier, label: String? = null) =
    Box(modifier.size(size).background(fill, CircleShape), contentAlignment = Alignment.Center) { Icon(icon, label, Modifier.size(iconSize), tint = tint) }

/** 52 dp round button: grey, [dark], or an [outline]; [dot] adds the red notification dot. */
@Composable
fun IconButton(icon: ImageVector, label: String, dark: Boolean = false, outline: Boolean = false, dot: Boolean = false, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val fill = if (outline) Color.Transparent else if (dark) DS.control else DS.grey
    Box(modifier.press(0.9f, onClick = onClick).size(52.dp).background(fill, CircleShape).then(if (outline) Modifier.border(1.5.dp, if (dark) Color(0xFFBDBDBD) else DS.text, CircleShape) else Modifier),
        contentAlignment = Alignment.Center) {
        Icon(icon, label, Modifier.size(23.dp), tint = if (dark) Color.White else DS.text)
        if (dot) Box(Modifier.align(Alignment.TopEnd).padding(top = 12.dp, end = 13.dp).size(12.dp).background(fill, CircleShape).padding(2.dp).background(Color(0xFFFF2D2D), CircleShape))
    }
}

/** Header: buttons at both ends, the title in the middle; drops in from above. */
@Composable
fun TopBar(title: String = "", left: @Composable () -> Unit, right: @Composable RowScope.() -> Unit = {}) {
    Row(Modifier.fillMaxWidth().enter(ms = 500, y = (-16).dp).padding(bottom = 20.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        left()
        T(title, 20, 700, Modifier.weight(1f).semantics { heading() }, align = TextAlign.Center)
        right()
    }
}

@Composable
fun SectionTitle(title: String, modifier: Modifier = Modifier, link: String? = null, onLink: (() -> Unit)? = null) {
    Row(modifier.fillMaxWidth().padding(top = 26.dp, bottom = 16.dp), verticalAlignment = Alignment.CenterVertically) {
        T(title, 21, 600, Modifier.weight(1f).semantics { heading() })
        if (link != null) T(link, 14, 600, if (onLink != null) Modifier.press(0.95f, onClick = onLink).padding(vertical = 4.dp) else Modifier, DS.muted)
    }
}

/** Filled 58 dp button. */
@Composable
fun SolidButton(text: String, fill: Color = DS.blue, modifier: Modifier = Modifier, icon: ImageVector? = null, ink: Color = Color.White, enabled: Boolean = true, onClick: () -> Unit) {
    val a by animateFloatAsState(if (enabled) 1f else 0.4f, label = "enabled")
    Row(modifier.press(0.96f, enabled, onClick).graphicsLayer { alpha = a }.shadow(if (enabled) 10.dp else 0.dp, CircleShape, ambientColor = fill, spotColor = fill)
        .heightIn(min = 58.dp).background(fill, CircleShape).padding(horizontal = 20.dp), Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) {
        if (icon != null) Icon(icon, null, Modifier.size(22.dp), tint = ink)
        T(text, 17, 700, color = ink)
    }
}

@Composable
fun GhostButton(text: String, modifier: Modifier = Modifier, onClick: () -> Unit) =
    Box(modifier.press(0.96f, onClick = onClick).heightIn(min = 58.dp).border(1.5.dp, DS.text, CircleShape).padding(horizontal = 26.dp), contentAlignment = Alignment.Center) { T(text, 16, 600) }

/** Row outlined in dashes: "add another" style actions. */
@Composable
fun DashedButton(text: String, icon: ImageVector, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val line = DS.muted
    Row(modifier.press(0.97f, onClick = onClick).fillMaxWidth().heightIn(min = 56.dp).drawBehind {
        val w = 1.5.dp.toPx()
        drawRoundRect(line, Offset(w / 2, w / 2), Size(size.width - w, size.height - w), androidx.compose.ui.geometry.CornerRadius(size.height / 2),
            androidx.compose.ui.graphics.drawscope.Stroke(w, pathEffect = PathEffect.dashPathEffect(floatArrayOf(4.dp.toPx(), 3.dp.toPx()))))
    }.padding(horizontal = 6.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        CircleIcon(icon, DS.lime, DS.ink, 44.dp, 20.dp)
        T(text, 16, 600)
    }
}

/** The big bar at the bottom of every dark screen: an outlined circle, a label, and the pulsing lime action. */
@Composable
fun ActionBar(label: String, icon: ImageVector, action: String, modifier: Modifier = Modifier, onLeft: (() -> Unit)? = null, leftLabel: String = "", left: @Composable () -> Unit, onAction: () -> Unit) {
    val nudge by rememberInfiniteTransition("nudge").animateFloat(0f, 3f, infiniteRepeatable(tween(600, easing = EaseInOut), RepeatMode.Reverse), label = "nudge")
    Row(modifier.fillMaxWidth().height(92.dp).clip(CircleShape).background(DS.control).padding(6.dp), verticalAlignment = Alignment.CenterVertically) {
        Box((if (onLeft != null) Modifier.press(0.9f, onClick = onLeft).semantics { contentDescription = leftLabel } else Modifier).size(80.dp)
            .border(1.5.dp, Color(0xFF8A8A8A), CircleShape), contentAlignment = Alignment.Center) { left() }
        T(label, 16, 600, Modifier.weight(1f).padding(horizontal = 8.dp), Color.White, 2, TextAlign.Center)
        Box(Modifier.pulse().press(0.88f, onClick = onAction).size(80.dp).background(DS.lime, CircleShape), contentAlignment = Alignment.Center) {
            Icon(icon, action, Modifier.size(26.dp).graphicsLayer { translationX = nudge.dp.toPx() }, tint = DS.ink)
        }
    }
}

// MARK: Fields

@Composable
fun SearchField(query: String, onChange: (String) -> Unit, hint: String, modifier: Modifier = Modifier) {
    var focused by remember { mutableStateOf(false) }
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { runCatching { focus.requestFocus() } }
    Row(modifier.fillMaxWidth().heightIn(min = 56.dp).background(DS.grey, CircleShape).border(2.dp, if (focused) DS.blue else Color.Transparent, CircleShape).padding(start = 18.dp, end = 6.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Icon(Ico.search, null, Modifier.size(20.dp), tint = DS.muted)
        Box(Modifier.weight(1f).padding(horizontal = 10.dp)) {
            if (query.isEmpty()) T(hint, 16, 400, color = DS.muted)
            TextInput(query, onChange, Modifier.fillMaxWidth().focusRequester(focus).onFocusChanged { focused = it.isFocused }.semantics { contentDescription = hint },
                LocalTextStyle.current.merge(TextStyle(fontSize = 16.sp, color = DS.text)), singleLine = true, cursorBrush = SolidColor(DS.blue))
        }
        if (query.isNotEmpty()) Box(Modifier.press(0.9f) { onChange("") }.size(44.dp), contentAlignment = Alignment.Center) { Icon(Ico.x, "Clear search", Modifier.size(18.dp), tint = DS.muted) }
    }
}

/** Labelled pill field for sheets; focus draws a blue ring. */
@Composable
fun Field(
    label: String, value: String, onChange: (String) -> Unit, prompt: String = "", mono: Boolean = false, secure: Boolean = false,
    keyboard: KeyboardType = KeyboardType.Text, modifier: Modifier = Modifier, trailing: @Composable (() -> Unit)? = null,
) {
    var focused by remember { mutableStateOf(false) }
    val ring by animateFloatAsState(if (focused) 1f else 0f, eased(250), label = "ring")
    Column(modifier, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        T(label, 13, 600, Modifier.padding(start = 18.dp), DS.muted)
        Row(Modifier.fillMaxWidth().heightIn(min = 54.dp).background(DS.field, CircleShape).border(2.dp, DS.blue.copy(alpha = ring), CircleShape).padding(start = 18.dp, end = 6.dp),
            verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) {
                if (value.isEmpty()) T(prompt, 16, 400, color = DS.muted, mono = mono)
                TextInput(value, onChange, Modifier.fillMaxWidth().semantics { contentDescription = label }.onFocusChanged { focused = it.isFocused },
                    LocalTextStyle.current.merge(TextStyle(fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = DS.text, fontFamily = if (mono) FontFamily.Monospace else Urbanist)),
                    singleLine = true, cursorBrush = SolidColor(DS.blue), visualTransformation = if (secure) PasswordVisualTransformation() else VisualTransformation.None,
                    keyboardOptions = KeyboardOptions(keyboardType = keyboard))
            }
            trailing?.invoke()
        }
    }
}

@Composable
fun RevealButton(shown: Boolean, what: String, fill: Color = DS.grey, onClick: () -> Unit) =
    CircleIcon(if (shown) Ico.eyeOff else Ico.eye, fill, LocalContentColor.current, 42.dp, 20.dp, Modifier.press(0.88f, onClick = onClick), "${if (shown) "Hide" else "Show"} $what")

/** Status capsule: "✓ Sent", "Weak"… */
@Composable
fun Chip(text: String, fill: Color = DS.lime, ink: Color = DS.ink, modifier: Modifier = Modifier) =
    T(text, 13, 700, modifier.background(fill, CircleShape).padding(horizontal = 14.dp, vertical = 8.dp), ink)

/** Rounded message for errors and warnings. */
@Composable
fun Notice(text: String, fill: Color = DS.row, ink: Color = DS.text, modifier: Modifier = Modifier) =
    T(text, 14, 600, modifier.fillMaxWidth().background(fill, RoundedCornerShape(22.dp)).padding(horizontal = 18.dp, vertical = 14.dp), ink, 6)

/** Four capsules filling with strength. */
@Composable
fun StrengthMeter(score: Int, modifier: Modifier = Modifier) {
    Row(modifier, Arrangement.spacedBy(5.dp), Alignment.CenterVertically) {
        repeat(4) { i -> Box(Modifier.size(24.dp, 8.dp).background(if (i >= score) DS.muted.copy(alpha = 0.3f) else if (score < 3) DS.amber else DS.blue, CircleShape)) }
        T(strengthWord(score), 14, 700, Modifier.padding(start = 5.dp))
    }
}
fun strengthWord(score: Int) = listOf("Very weak", "Weak", "Fair", "Strong", "Very strong")[score]

// MARK: Receipt

/** Paper with scalloped top and bottom edges. */
private object Scalloped : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline = with(density) {
        val step = 20.dp.toPx(); val r = 9.dp.toPx()
        val holes = Path().apply { var x = step / 2; while (x < size.width + r) { addOval(Rect(Offset(x, 0f), r)); addOval(Rect(Offset(x, size.height), r)); x += step } }
        Outline.Generic(Path().apply { op(Path().apply { addRect(Rect(Offset.Zero, size)) }, holes, PathOperation.Difference) })
    }
}

@Composable
fun Paper(title: String, subtitle: String, icon: ImageVector, rows: List<Pair<String, String>>, total: Pair<String, String>, footer: String, stamp: String? = null, modifier: Modifier = Modifier) {
    val muted = Color(0xFF6B6F78)
    @Composable fun rule() = Canvas(Modifier.fillMaxWidth().padding(vertical = 16.dp).height(2.dp)) {
        drawLine(Color(0xFFD7D9DE), Offset(0f, 1f), Offset(size.width, 1f), size.height, pathEffect = PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 3.dp.toPx())))
    }
    On(DS.ink) {
        Box(modifier.fillMaxWidth().clip(Scalloped).background(Color.White).padding(start = 22.dp, end = 22.dp, top = 30.dp, bottom = 34.dp)) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Box(Modifier.size(72.dp).background(DS.lime, CircleShape).padding(4.dp)) { CircleIcon(icon, DS.blue, Color.White, 64.dp, 28.dp) }
                T(title, 22, 700, Modifier.padding(top = 10.dp))
                T(subtitle, 13, 500, Modifier.padding(top = 3.dp), muted)
                rule()
                rows.forEach { (a, b) -> Row(Modifier.fillMaxWidth().padding(vertical = 5.dp)) { T(a, 15, 500, Modifier.weight(1f)); T(b, 15, 600) } }
                Row(Modifier.fillMaxWidth().padding(top = 12.dp).background(DS.ink, RoundedCornerShape(18.dp)).padding(horizontal = 16.dp, vertical = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                    T(total.first, 15, 500, Modifier.weight(1f), Color.White); T(total.second, 24, 700, color = DS.lime)
                }
                rule()
                Row(Modifier.height(44.dp), Arrangement.spacedBy(2.dp)) { repeat(38) { k -> Box(Modifier.fillMaxHeight().width(((k * 7 + 4) % 3 + 1).dp).background(DS.ink)) } }
                T(footer, 13, 500, Modifier.padding(top = 10.dp), muted, 2, TextAlign.Center)
            }
            if (stamp != null) T(stamp, 18, 800, Modifier.align(Alignment.TopEnd).pop(700, 1.8f, 380f, 20f).graphicsLayer { rotationZ = 14f }
                .border(3.dp, DS.blue, RoundedCornerShape(10.dp)).padding(horizontal = 10.dp, vertical = 4.dp), DS.blue, spacing = 2.sp)
        }
    }
}
