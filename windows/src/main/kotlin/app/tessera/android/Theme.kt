package app.tessera.android

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CreditCard
import androidx.compose.material.icons.filled.GridView
import androidx.compose.material.icons.filled.Key
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.LockClock
import androidx.compose.material.icons.filled.StickyNote2
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

// The comic-page design system: flat colour, thick ink outlines, hard shadows, poster lettering.
// Nothing here needs blur, so it looks the same on every phone.

fun hex(h: Long) = Color(0xFF000000 or h)

object Comic {
    val ink = hex(0x121114)
    val yellow = hex(0xFFD23F)
    val pink = hex(0xF0457A)
    val teal = hex(0x37CFAC)
    val violet = hex(0x7C6BFF)
    val forest = hex(0x1F4A40)
    val orange = hex(0xFF8A3D)
    val shape = RoundedCornerShape(5.dp)
    fun bg(dark: Boolean) = if (dark) hex(0x2A2731) else hex(0xFBF3E2)
    fun paper(dark: Boolean) = if (dark) hex(0x3A3642) else Color.White
    /** Readable text on a solid fill. */
    fun on(fill: Color) = if (fill.luminance() < 0.3f) Color.White else ink
    val cardFills = listOf(pink, teal, violet, orange, forest)
}

/** The five places and their comic colours. */
enum class Route(val title: String, val label: String, val tint: Color, val icon: ImageVector) {
    Home("Home", "HOME", Comic.pink, Icons.Filled.GridView),
    Notes("Notes", "NOTES", Comic.yellow, Icons.Filled.StickyNote2),
    Cards("Cards", "WALLET", Comic.pink, Icons.Filled.CreditCard),
    Passwords("Passwords", "KEYS", Comic.teal, Icons.Filled.Key),
    Codes("Codes", "CODES", Comic.violet, Icons.Filled.LockClock),
}

/** Bold condensed italic poster lettering. */
val Display get() = Fonts.display

@Composable fun LocalContentColor(): Color = if (LocalDark.current) hex(0xF6EEDC) else Comic.ink

/** Newsprint page with a halftone dot grid. */
@Composable
fun HalftoneBackground() {
    val dark = isSystemInDarkTheme()
    val dot = if (dark) Color.White.copy(alpha = 0.06f) else hex(0xE6D9BC)
    Canvas(Modifier.fillMaxSize()) {
        drawRect(Comic.bg(dark))
        val step = 14.dp.toPx()
        var y = step / 2
        while (y < size.height) {
            var x = step / 2
            while (x < size.width) { drawCircle(dot, 1.3.dp.toPx(), Offset(x, y)); x += step }
            y += step
        }
    }
}

/** Flat fill, ink outline, hard ink shadow knocked down-right by [drop]. */
fun Modifier.comic(fill: Color, drop: Dp = 4.dp, shape: Shape = Comic.shape, border: Dp = 2.dp): Modifier = this
    .drawBehind {
        if (drop > 0.dp) translate(drop.toPx(), drop.toPx()) { drawOutline(shape.createOutline(size, layoutDirection, this), Comic.ink) }
    }
    .clip(shape).background(fill).border(border, Comic.ink, shape)

/** Anything tappable: pressing pushes it into its shadow, like a physical button. */
@Composable
fun Pressable(onClick: () -> Unit, fill: Color, modifier: Modifier = Modifier, enabled: Boolean = true, drop: Dp = 4.dp,
              shape: Shape = Comic.shape, content: @Composable BoxScope.() -> Unit) {
    val src = remember { MutableInteractionSource() }
    val pressed by src.collectIsPressedAsState()
    val p by animateFloatAsState(if (pressed && enabled) 1f else 0f, spring(stiffness = 1800f), label = "press")
    val haptic = LocalHapticFeedback.current
    val push = drop * 0.75f
    Box(
        modifier.graphicsLayer { translationX = p * push.toPx(); translationY = p * push.toPx() }
            .comic(fill, drop - push * p, shape)
            .clickable(src, null, enabled) { haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove); onClick() },
        contentAlignment = Alignment.Center, content = content,
    )
}

@Composable
fun ComicButton(text: String, fill: Color, modifier: Modifier = Modifier, icon: ImageVector? = null, enabled: Boolean = true,
                size: TextUnit = 19.sp, onClick: () -> Unit) {
    val ink = if (fill.alpha < 0.5f) LocalContentColor() else Comic.on(fill)
    Pressable(onClick, fill, modifier, enabled) {
        Row(Modifier.padding(horizontal = 18.dp, vertical = 13.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.Center) {
            if (icon != null) { Icon(icon, null, tint = ink, modifier = Modifier.size(20.dp)); Spacer(Modifier.width(8.dp)) }
            Text(text.uppercase(), fontFamily = Display, fontSize = size, color = ink, maxLines = 1)
        }
    }
}

/** Square icon button. */
@Composable
fun IconBlock(icon: ImageVector, label: String, fill: Color = Comic.paper(LocalDark.current), size: Dp = 44.dp, onClick: () -> Unit) {
    Pressable(onClick, fill, Modifier.size(size), drop = 3.dp) {
        Icon(icon, label, tint = if (fill == Comic.paper(LocalDark.current)) LocalContentColor() else Comic.on(fill), modifier = Modifier.size(size * 0.46f))
    }
}

/** Ink caption box, e.g. "1 · LIVE CODES". */
@Composable
fun Tag(text: String, color: Color, modifier: Modifier = Modifier) {
    Text(text.uppercase(), modifier.background(Comic.ink).padding(horizontal = 10.dp, vertical = 4.dp),
        color = color, fontFamily = Display, fontSize = 14.sp, letterSpacing = 0.5.sp, maxLines = 1)
}

/** A comic panel with an optional caption tag tucked in its top-left corner. */
@Composable
fun Panel(modifier: Modifier = Modifier, fill: Color = Comic.paper(LocalDark.current), tag: String? = null,
          tagColor: Color = Comic.yellow, onClick: (() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) {
    val body: @Composable BoxScope.() -> Unit = {
        Column(Modifier.fillMaxWidth().align(Alignment.TopStart)) {   // tag stays in the corner even when the panel is taller than its content
            if (tag != null) Tag(tag, tagColor)
            // text on a coloured panel follows the fill: ink on bright colours, cream on dark ones
            val darkFill = if (fill == Comic.paper(LocalDark.current)) LocalDark.current else fill.luminance() < 0.3f
            androidx.compose.runtime.CompositionLocalProvider(LocalDark provides darkFill) {
                Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp), content = content)
            }
        }
    }
    if (onClick != null) Pressable(onClick, fill, modifier, content = body)
    else Box(modifier.comic(fill), content = body)
}

/** Poster lettering with an ink outline and a hard offset shadow. */
@Composable
fun OutlinedDisplay(text: String, size: TextUnit, fill: Color, modifier: Modifier = Modifier, shadow: Color = Comic.ink) {
    Box(modifier) {
        Text(text, fontFamily = Display, fontSize = size, color = Comic.ink, maxLines = 1,
            style = TextStyle(drawStyle = Stroke(width = size.value * 0.16f, join = androidx.compose.ui.graphics.StrokeJoin.Round),
                shadow = Shadow(shadow, Offset(size.value * 0.12f, size.value * 0.12f))))
        Text(text, fontFamily = Display, fontSize = size, color = fill, maxLines = 1)
    }
}

@Composable
fun Logo(modifier: Modifier = Modifier) = OutlinedDisplay("TESSERA!", 34.sp, Comic.yellow, modifier.rotate(-3f))

/** Speech bubble with a tail at the bottom-left. */
@Composable
fun Bubble(text: String, modifier: Modifier = Modifier, fill: Color = Color.White) {
    Column(modifier) {
        Text(text, Modifier.fillMaxWidth().background(fill, RoundedCornerShape(18.dp)).border(2.dp, Comic.ink, RoundedCornerShape(18.dp))
            .padding(horizontal = 16.dp, vertical = 12.dp), fontSize = 13.sp, color = Comic.on(fill), lineHeight = 18.sp)
        Canvas(Modifier.padding(start = 26.dp).offset(y = (-2).dp).size(16.dp, 12.dp)) {
            val tail = Path().apply { moveTo(0f, 0f); lineTo(size.width * 0.15f, size.height); lineTo(size.width, 0f); close() }
            drawPath(tail, fill)
            val w = 2.dp.toPx()
            drawLine(Comic.ink, Offset(0f, 0f), Offset(size.width * 0.15f, size.height), w)
            drawLine(Comic.ink, Offset(size.width * 0.15f, size.height), Offset(size.width, 0f), w)
        }
    }
}

/** "Password strength 72%" over an ink-outlined bar. */
@Composable
fun PowerBar(label: String, fraction: Float, fill: Color, textColor: Color = Comic.ink, height: Dp = 20.dp) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        if (label.isNotEmpty()) Text(label, fontSize = 13.sp, fontWeight = FontWeight.Medium, color = textColor)
        Box(Modifier.fillMaxWidth().height(height).background(Color.White).border(2.dp, Comic.ink)) {
            Box(Modifier.fillMaxWidth(fraction.coerceIn(0f, 1f)).height(height).background(fill).border(2.dp, Comic.ink))
        }
    }
}

/** Four outlined boxes filled by password score. */
@Composable
fun Segments(score: Int) {
    val colors = listOf(Comic.pink, Comic.orange, Comic.yellow, Comic.teal)
    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        repeat(4) { i -> Box(Modifier.size(24.dp, 12.dp).background(if (i < score) colors[(score - 1).coerceIn(0, 3)] else Color.White).border(2.dp, Comic.ink)) }
    }
}

/** Pink hero with light rays fanning from the left. */
@Composable
fun Sunburst(modifier: Modifier = Modifier, base: Color = Comic.pink) {
    Canvas(modifier) {
        drawRect(base)
        val c = Offset(size.width * 0.12f, size.height * 0.55f)
        val r = size.maxDimension * 1.6f
        for (i in 0 until 24 step 2) rotate(i * 15f, c) {
            drawPath(Path().apply { moveTo(c.x, c.y); lineTo(c.x + r, c.y - r * 0.13f); lineTo(c.x + r, c.y + r * 0.13f); close() }, Color.White.copy(alpha = 0.14f))
        }
    }
}

/** Square with a letter, in a section colour. */
@Composable
fun LetterBadge(letter: String, fill: Color, size: Dp = 38.dp) {
    Box(Modifier.size(size).background(fill, Comic.shape).border(2.dp, Comic.ink, Comic.shape), contentAlignment = Alignment.Center) {
        Text(letter.uppercase().take(1).ifEmpty { "?" }, fontFamily = Display, fontSize = (size.value * 0.5f).sp, color = Comic.on(fill))
    }
}

/** List row: outlined box, yellow when [selected]. */
@Composable
fun RowBox(title: String, subtitle: String, badge: String, badgeFill: Color, onClick: () -> Unit, selected: Boolean = false,
           trailing: String = "", mono: Boolean = false, modifier: Modifier = Modifier) {
    val fill = if (selected) Comic.yellow else Comic.paper(LocalDark.current)
    val ink = if (selected) Comic.ink else LocalContentColor()
    Pressable(onClick, fill, modifier.fillMaxWidth(), drop = 3.dp) {
        Row(Modifier.fillMaxWidth().padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
            LetterBadge(badge, badgeFill)
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Text(title, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                if (subtitle.isNotEmpty()) Text(subtitle, fontSize = 12.sp, color = ink.copy(alpha = 0.65f), maxLines = 1, overflow = TextOverflow.Ellipsis,
                    fontFamily = if (mono) FontFamily.Monospace else FontFamily.Default)
            }
            if (trailing.isNotEmpty()) Text(trailing, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = ink.copy(alpha = 0.7f),
                fontFamily = if (mono) FontFamily.Monospace else FontFamily.Default)
        }
    }
}

/** A flat comic payment card: front, or the back with the stripe and security code. */
@Composable
fun ComicCard(c: Card, width: Dp, back: Boolean = false, revealed: Boolean = false, modifier: Modifier = Modifier) {
    val fill = Comic.cardFills[Math.floorMod(c.style, Comic.cardFills.size)]
    val ink = Comic.on(fill)
    Box(modifier.width(width).aspectRatio(1.586f).comic(fill, 5.dp, RoundedCornerShape(12.dp), 2.5.dp)) {
        // halftone corner, the comic print texture
        Canvas(Modifier.fillMaxSize()) {
            val step = 9.dp.toPx()
            var y = step
            while (y < size.height * 0.6f) {
                var x = size.width * 0.55f
                while (x < size.width) { drawCircle(Color.White.copy(alpha = 0.22f), (1f - y / size.height) * 2.2.dp.toPx() * ((x - size.width * 0.5f) / size.width * 2), Offset(x, y)); x += step }
                y += step
            }
        }
        if (!back) {
            Text(c.brand.uppercase(), Modifier.align(Alignment.TopEnd).padding(14.dp), fontFamily = Display, fontSize = (width.value * 0.075f).sp, color = ink)
            Text(c.nickname.uppercase(), Modifier.align(Alignment.TopStart).padding(14.dp), fontFamily = Display, fontSize = (width.value * 0.05f).sp,
                color = ink.copy(alpha = 0.8f), maxLines = 1)
            Box(Modifier.align(Alignment.CenterStart).padding(start = 16.dp).offset(y = (-width * 0.05f))
                .size(width * 0.13f, width * 0.1f).background(Comic.yellow, RoundedCornerShape(4.dp)).border(2.dp, Comic.ink, RoundedCornerShape(4.dp)))
            Column(Modifier.align(Alignment.BottomStart).padding(16.dp)) {
                Text(if (revealed) c.grouped.ifEmpty { "•••• •••• •••• ••••" } else "••••  ••••  ••••  ${c.last4.ifEmpty { "••••" }}",
                    fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, fontSize = (width.value * 0.058f).sp, color = ink, maxLines = 1)
                Spacer(Modifier.height(6.dp))
                Row {
                    Text(c.holder.uppercase().ifEmpty { "YOUR NAME" }, Modifier.weight(1f), fontSize = (width.value * 0.038f).sp, fontWeight = FontWeight.Bold,
                        color = ink.copy(alpha = 0.85f), maxLines = 1)
                    Text(c.expiry.ifEmpty { "MM/YY" }, fontFamily = FontFamily.Monospace, fontSize = (width.value * 0.04f).sp, fontWeight = FontWeight.Bold, color = ink)
                }
            }
        } else {
            Box(Modifier.fillMaxWidth().padding(top = width * 0.08f).height(width * 0.13f).background(Comic.ink))
            Row(Modifier.align(Alignment.Center).padding(horizontal = 16.dp).offset(y = width * 0.05f), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.weight(1f).height(width * 0.1f).background(Color.White).border(2.dp, Comic.ink))
                Text(if (revealed) c.cvv.ifEmpty { "—" } else "•••", Modifier.background(Comic.yellow).border(2.dp, Comic.ink)
                    .padding(horizontal = 10.dp, vertical = 4.dp), fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, color = Comic.ink)
            }
        }
    }
}

/** Search box with an ink outline. */
@Composable
fun SearchBox(query: String, onChange: (String) -> Unit, hint: String, tint: Color, modifier: Modifier = Modifier) {
    Row(modifier.fillMaxWidth().comic(Comic.paper(LocalDark.current), 3.dp).padding(horizontal = 14.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.Filled.Search, null, tint = LocalContentColor(), modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(8.dp))
        Box(Modifier.weight(1f)) {
            if (query.isEmpty()) Text(hint, fontSize = 15.sp, color = LocalContentColor().copy(alpha = 0.45f))
            TextInput(query, onChange, singleLine = true, textStyle = TextStyle(fontSize = 15.sp, color = LocalContentColor()),
                cursorBrush = androidx.compose.ui.graphics.SolidColor(tint), modifier = Modifier.fillMaxWidth())
        }
    }
}

/** Typing paper for notes. */
object Paper {
    val sheet = hex(0xFFF8E7)
    val ink = hex(0x1E1C22)
    val margin = hex(0xE5484D)
    val type get() = Fonts.typewriter
}
