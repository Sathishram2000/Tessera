package app.tessera.android

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.security.MessageDigest

// The same physical objects as the Mac app: payment card, spiral notepad, keys, hardware token.

val metal = Brush.horizontalGradient(listOf(hex(0xF7F7FA), hex(0xB4B5C0), hex(0xE9E9F0), hex(0x8A8B98), hex(0xC9CAD4)))
private val sheen = Brush.linearGradient(listOf(Color.White.copy(alpha = 0.32f), Color.Transparent), Offset.Zero, Offset(400f, 400f))

private fun Dp.sp() = this.value.sp

// MARK: Payment card

@Composable
fun CardFace(card: Card, width: Dp, revealed: Boolean = false, modifier: Modifier = Modifier) {
    val s = width / 360.dp
    val colors = cardStyles[card.style.mod(cardStyles.size)]
    val shape = RoundedCornerShape(16.dp * s)
    Box(
        modifier
            .size(width, width / 1.586f)
            .shadow(14.dp * s, shape, ambientColor = colors[1], spotColor = colors[1])
            .clip(shape)
            .background(Brush.linearGradient(colors))
    ) {
        Box(Modifier.size(width * 1.1f).offset(width * 0.45f, -width * 0.45f).background(Color.White.copy(alpha = 0.14f), CircleShape))
        Box(Modifier.fillMaxSize().background(sheen))
        Column(Modifier.fillMaxSize().padding(18.dp * s), verticalArrangement = Arrangement.SpaceBetween) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(card.nickname.ifEmpty { "Card" }, color = Color.White, fontSize = (14 * s).sp, fontWeight = FontWeight.SemiBold,
                    maxLines = 1, modifier = Modifier.weight(1f))
                Text(card.brand, color = Color.White, fontSize = (17 * s).sp, fontWeight = FontWeight.Black, fontStyle = FontStyle.Italic)
            }
            Box(Modifier.size(36.dp * s, 27.dp * s).background(Brush.linearGradient(listOf(hex(0xF6E27A), hex(0xC9A646))), RoundedCornerShape(5.dp * s)))
            Text(if (revealed) card.grouped else "••••  ••••  ••••  ${card.last4}", color = Color.White,
                fontSize = (18 * s).sp, fontFamily = FontFamily.Monospace, maxLines = 1)
            Row {
                Text(card.holder.uppercase().ifEmpty { " " }, color = Color.White, fontSize = (11 * s).sp,
                    fontWeight = FontWeight.SemiBold, maxLines = 1, modifier = Modifier.weight(1f))
                Text(card.expiry, color = Color.White, fontSize = (11 * s).sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

@Composable
fun CardBack(card: Card, width: Dp) {
    val colors = cardStyles[card.style.mod(cardStyles.size)]
    val shape = RoundedCornerShape(16.dp * (width / 360.dp))
    Column(
        Modifier.size(width, width / 1.586f).shadow(14.dp, shape).clip(shape).background(Brush.linearGradient(colors)),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Spacer(Modifier.height(18.dp))
        Box(Modifier.fillMaxWidth().height(38.dp).background(Color.Black.copy(alpha = 0.75f)))
        Row(Modifier.padding(horizontal = 18.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f).height(30.dp).background(Color.White.copy(alpha = 0.85f), RoundedCornerShape(4.dp)))
            Spacer(Modifier.width(10.dp))
            Text(card.cvv, color = Color.White, fontFamily = FontFamily.Monospace, fontSize = 16.sp, fontWeight = FontWeight.Bold)
        }
        Text(card.grouped, color = Color.White, fontFamily = FontFamily.Monospace, fontSize = 15.sp, modifier = Modifier.padding(horizontal = 18.dp))
    }
}

// MARK: Spiral notepad and pencil

@Composable
fun Notepad(title: String, text: String, stamp: String?, width: Dp, height: Dp, modifier: Modifier = Modifier) {
    val f = (width * 0.058f).sp()
    val step = width * 0.058f * 1.8f
    val page = RoundedCornerShape(width * 0.03f)
    Box(modifier.size(width, height)) {
        Box(Modifier.matchParentSize().offset(width * 0.03f, width * 0.05f).background(hex(0xB4561C), page))
        Box(Modifier.matchParentSize().offset(width * 0.03f, width * 0.035f).background(Brush.linearGradient(listOf(hex(0xFFB547), hex(0xE8692A))), page))
        listOf(0xE9DFC9, 0xEFE6D3, 0xF5EEDE).forEachIndexed { i, c ->
            Box(Modifier.matchParentSize().offset(width * (0.024f - i * 0.008f), width * (0.027f - i * 0.009f))
                .background(hex(c.toLong()), page).border(0.5.dp, Color.Black.copy(alpha = 0.08f), page))
        }
        Box(Modifier.matchParentSize().shadow(6.dp, page).clip(page).background(Brush.verticalGradient(listOf(hex(0xFFFDF8), hex(0xF8F1E2))))) {
            Canvas(Modifier.matchParentSize()) {
                var y = (width * 0.34f).toPx()
                while (y < size.height) {
                    drawRect(hex(0x9EC3E6).copy(alpha = 0.7f), Offset(0f, y), Size(size.width, 1f)); y += step.toPx()
                }
                drawRect(hex(0xE0605A).copy(alpha = 0.55f), Offset((width * 0.14f).toPx(), (width * 0.14f).toPx()), Size(2f, size.height))
            }
            Box(Modifier.fillMaxWidth().height(width * 0.1f).background(Brush.verticalGradient(listOf(Color.Black.copy(alpha = 0.13f), Color.Transparent))))
            Column(Modifier.padding(start = width * 0.19f, end = width * 0.08f)) {
                Row(Modifier.height(width * 0.32f), verticalAlignment = Alignment.Bottom) {
                    Text(title, fontFamily = TypeFace, fontWeight = FontWeight.Bold, fontSize = f * 1.3f, color = Ink.ink,
                        maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                    if (stamp != null) Stamp(stamp, (width * 0.036f).sp())
                }
                Text(text, fontFamily = TypeFace, fontSize = f, lineHeight = step.sp(), color = Ink.ink.copy(alpha = 0.92f),
                    maxLines = 9, overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(top = step * 0.2f))
            }
        }
        Row(Modifier.fillMaxWidth().padding(horizontal = width * 0.05f).offset(y = -width * 0.045f), horizontalArrangement = Arrangement.SpaceEvenly) {
            repeat(10) {
                Box(Modifier.size(width * 0.035f, width * 0.15f)) {
                    Box(Modifier.align(Alignment.BottomCenter).offset(y = -width * 0.02f).size(width * 0.035f, width * 0.03f).background(hex(0x2E2A35).copy(alpha = 0.8f), CircleShape))
                    Box(Modifier.align(Alignment.TopCenter).size(width * 0.028f, width * 0.1f).border(width * 0.012f, metal, RoundedCornerShape(50)))
                }
            }
        }
    }
}

@Composable
fun Stamp(text: String, size: androidx.compose.ui.unit.TextUnit) {
    Text(text, fontFamily = TypeFace, fontWeight = FontWeight.Bold, fontSize = size, color = Ink.red.copy(alpha = 0.85f), letterSpacing = 1.sp,
        modifier = Modifier.rotate(-7f).border(1.dp, Ink.red.copy(alpha = 0.75f), RoundedCornerShape(3.dp)).padding(horizontal = 5.dp, vertical = 1.dp))
}

@Composable
fun Pencil(length: Dp, modifier: Modifier = Modifier) {
    val t = length * 0.075f
    Column(modifier.width(t).shadow(4.dp, RoundedCornerShape(t * 0.45f))) {
        Box(Modifier.size(t, length * 0.08f).background(Brush.horizontalGradient(listOf(hex(0xFFB3C4), hex(0xF07894), hex(0xC9506E))), RoundedCornerShape(topStart = t * 0.45f, topEnd = t * 0.45f)))
        Box(Modifier.size(t, length * 0.075f).background(metal))
        Row(Modifier.size(t, length * 0.845f)) {
            Box(Modifier.weight(1f).fillMaxSize().background(hex(0xFFD45A)))
            Box(Modifier.weight(1f).fillMaxSize().background(hex(0xFFB21F)))
            Box(Modifier.weight(1f).fillMaxSize().background(hex(0xD98614)))
        }
    }
}

// MARK: Keys

fun keyCuts(password: String): List<Int> =
    MessageDigest.getInstance("SHA-256").digest(password.toByteArray()).take(5).map { (it.toInt() and 0xFF) % 4 }

@Composable
fun KeyView(letter: String, colors: List<Color>, cuts: List<Int>, warn: Boolean, width: Dp, height: Dp, modifier: Modifier = Modifier) {
    val head = RoundedCornerShape(width * 0.3f)
    Column(modifier.size(width, height), horizontalAlignment = Alignment.CenterHorizontally) {
        Box(Modifier.size(width, width * 0.92f).shadow(6.dp, head).clip(head).background(Brush.linearGradient(colors))) {
            Box(Modifier.matchParentSize().background(Brush.verticalGradient(listOf(Color.White.copy(alpha = 0.28f), Color.Transparent, Color.Black.copy(alpha = 0.15f)))))
            Box(Modifier.matchParentSize().border(1.4.dp, Brush.linearGradient(listOf(Color.White.copy(alpha = 0.7f), Color.Black.copy(alpha = 0.3f))), head))
            Box(Modifier.align(Alignment.TopCenter).padding(top = width * 0.08f).size(width * 0.17f).background(Color.Black.copy(alpha = 0.55f), CircleShape).border(width * 0.03f, metal, CircleShape))
            Text(letter, color = Color.White, fontWeight = FontWeight.Black, fontSize = (width * 0.36f).sp(), modifier = Modifier.align(Alignment.Center).offset(y = width * 0.08f))
            if (warn) Icon(Icons.Filled.Warning, null, tint = hex(0xFFB020), modifier = Modifier.align(Alignment.TopEnd).padding(width * 0.1f).size(width * 0.18f))
        }
        Box(Modifier.size(width * 0.5f, width * 0.08f).background(metal))
        Box(Modifier.size(width * 0.38f, width * 0.05f).background(metal))
        Canvas(Modifier.width(width * 0.34f).weight(1f).offset(x = -width * 0.04f)) {
            val p = Path()
            val w = size.width; val h = size.height
            val span = h * 0.8f / cuts.size
            p.moveTo(0f, 0f); p.lineTo(w, 0f)
            cuts.forEachIndexed { i, c ->
                val y = h * 0.06f + i * span; val d = w * (0.18f + c * 0.11f)
                p.lineTo(w, y); p.lineTo(w - d, y + span * 0.35f); p.lineTo(w - d, y + span * 0.65f); p.lineTo(w, y + span)
            }
            p.lineTo(w, h - w * 0.5f); p.lineTo(w / 2, h); p.lineTo(0f, h); p.close()
            drawPath(p, metal)
            drawPath(p, Color.Black.copy(alpha = 0.25f), style = Stroke(1f))
            drawRect(Color.Black.copy(alpha = 0.22f), Offset(w * 0.4f, h * 0.05f), Size(1.5f, h * 0.85f))
            drawRect(Color.White.copy(alpha = 0.55f), Offset(w * 0.4f + 2f, h * 0.05f), Size(1f, h * 0.85f))
        }
    }
}

// MARK: Hardware 2FA token

@Composable
fun TokenFob(issuer: String, code: String?, left: Int, period: Int, colors: List<Color>, width: Dp, height: Dp, modifier: Modifier = Modifier) {
    val shell = RoundedCornerShape(width * 0.24f)
    val bars = Math.ceil(left.toDouble() / period * 6).toInt()
    val lcdInk = hex(0x1C2619)
    Box(modifier.size(width, height)) {
        Box(Modifier.matchParentSize().offset(width * 0.025f, width * 0.04f).background(lerp(colors[1], Color.Black, 0.45f), shell))
        Box(Modifier.matchParentSize().shadow(10.dp, shell, spotColor = colors[1]).clip(shell).background(Brush.linearGradient(colors))) {
            Box(Modifier.matchParentSize().background(Brush.verticalGradient(listOf(Color.White.copy(alpha = 0.25f), Color.Transparent, Color.Black.copy(alpha = 0.18f)))))
            Box(Modifier.offset(width * 0.1f, height * 0.08f).size(width * 0.12f, height * 0.5f).rotate(8f)
                .background(Brush.verticalGradient(listOf(Color.White.copy(alpha = 0.45f), Color.Transparent)), RoundedCornerShape(50)))
            Box(Modifier.matchParentSize().border(1.5.dp, Brush.linearGradient(listOf(Color.White.copy(alpha = 0.7f), Color.Black.copy(alpha = 0.3f))), shell))
            Column(Modifier.fillMaxSize().padding(top = width * 0.09f), horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(width * 0.06f)) {
                Box(Modifier.size(width * 0.2f, width * 0.08f).background(Color.Black.copy(alpha = 0.45f), RoundedCornerShape(50)).border(1.dp, Color.White.copy(alpha = 0.35f), RoundedCornerShape(50)))
                Text(issuer.uppercase(), color = Color.White.copy(alpha = 0.9f), fontWeight = FontWeight.Black, fontSize = (width * 0.062f).sp(),
                    letterSpacing = 1.6.sp, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(horizontal = width * 0.12f))
                Box(Modifier.padding(horizontal = width * 0.09f).background(hex(0x15151C), RoundedCornerShape(width * 0.07f)).padding(width * 0.03f)) {
                    Column(
                        Modifier.fillMaxWidth().background(Brush.verticalGradient(listOf(hex(0xC7DDB5), hex(0xA6C391))), RoundedCornerShape(width * 0.05f)).padding(width * 0.06f),
                        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(width * 0.04f),
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            Text("888 888", color = lcdInk.copy(alpha = 0.07f), fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, fontSize = (width * 0.14f).sp())
                            Text(code?.let(::spaced) ?: "––– –––", color = lcdInk, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, fontSize = (width * 0.14f).sp(), maxLines = 1)
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(width * 0.025f)) {
                            repeat(6) { i -> Box(Modifier.weight(1f).height(width * 0.032f).background(lcdInk.copy(alpha = if (i < bars) 0.85f else 0.1f), RoundedCornerShape(1.dp))) }
                        }
                    }
                }
                Box(Modifier.size(width * 0.2f).shadow(2.dp, CircleShape).background(Brush.verticalGradient(listOf(lerp(colors[0], Color.White, 0.3f), colors[1])), CircleShape)
                    .border(1.dp, Color.White.copy(alpha = 0.4f), CircleShape))
            }
        }
    }
}

val keyPalettes = listOf(listOf(hex(0x34C3D6), hex(0x2F6BFF)), listOf(hex(0x5BE08C), hex(0x16A37A)), listOf(hex(0xFFB347), hex(0xFF5F6D)))
val codePalettes = listOf(listOf(hex(0xA78BFF), hex(0x5B5BFF)), listOf(hex(0x45B8FF), hex(0x6A5BFF)))

/** Monogram tile: a gradient square with the name's first letter; hue from the name, same formula as the Mac. */
@Composable
fun Monogram(name: String, size: Dp) {
    val hue = (name.lowercase().fold(0L) { acc, c -> acc + c.code * 31L } % 360).toFloat()
    val colors = listOf(Color.hsv(hue, 0.55f, 0.95f), Color.hsv((hue + 28.8f) % 360f, 0.75f, 0.75f))
    Box(Modifier.size(size).background(Brush.linearGradient(colors), RoundedCornerShape(size * 0.3f)), contentAlignment = Alignment.Center) {
        Text(name.firstOrNull()?.uppercase() ?: "?", color = Color.White, fontWeight = FontWeight.SemiBold, fontSize = (size * 0.44f).sp())
    }
}
