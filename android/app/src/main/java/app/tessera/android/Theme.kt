package app.tessera.android

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CreditCard
import androidx.compose.material.icons.filled.GridView
import androidx.compose.material.icons.filled.Key
import androidx.compose.material.icons.filled.LockClock
import androidx.compose.material.icons.filled.StickyNote2
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import kotlin.math.cos
import kotlin.math.sin

fun hex(h: Long) = Color(0xFF000000 or h)

/** Same five places and colours as the Mac app. */
enum class Route(val title: String, val tint: Color, val hues: List<Long>, val icon: ImageVector) {
    Home("Home", hex(0x6E6BFF), listOf(0x7C7BFF, 0x4FC3F7, 0xF48FB1, 0xB39DDB), Icons.Filled.GridView),
    Notes("Notes", hex(0xF29A38), listOf(0xFFC857, 0xF29A38, 0xFF7A6B, 0xFFE3A3), Icons.Filled.StickyNote2),
    Cards("Cards", hex(0xF0508C), listOf(0xF0508C, 0xA45CFF, 0xFF8FB8, 0xFFB38A), Icons.Filled.CreditCard),
    Passwords("Passwords", hex(0x23B47E), listOf(0x23B47E, 0x34C3D6, 0x9BE38C, 0x4D8DFF), Icons.Filled.Key),
    Codes("Codes", hex(0x7B5CFF), listOf(0x7B5CFF, 0x45B8FF, 0xC48BFF, 0x5BE0D0), Icons.Filled.LockClock),
}

val TypeFace = FontFamily(Font(R.font.courierprime_regular), Font(R.font.courierprime_bold, FontWeight.Bold))

object Ink {
    val paper = hex(0xFFFCF4)
    val ink = hex(0x2B2A33)
    val rule = hex(0xA9CBEA)
    val red = hex(0xE0605A)
}

val cardStyles = listOf(
    listOf(hex(0xFF5F9E), hex(0x8E5CFF)), listOf(hex(0x38B6FF), hex(0x6A5BFF)), listOf(hex(0xFFB347), hex(0xFF5F6D)),
    listOf(hex(0x2BD9A0), hex(0x1E9BD7)), listOf(hex(0x3A3B4A), hex(0x14151C)),
)

/** Slowly drifting colour field — the Android stand-in for the Mac's mesh gradient behind the glass. */
@Composable
fun LivingBackground(route: Route) {
    val dark = isSystemInDarkTheme()
    val t by rememberInfiniteTransition(label = "bg").animateFloat(
        0f, (2 * Math.PI).toFloat(), infiniteRepeatable(tween(24_000, easing = LinearEasing), RepeatMode.Restart), label = "t",
    )
    val base = if (dark) hex(0x0B0B12) else hex(0xF7F7FB)
    val hues = route.hues.map { lerp(hex(it), if (dark) Color.Black else Color.White, if (dark) 0.45f else 0.3f) }
    Canvas(Modifier.fillMaxSize()) {
        drawRect(base)
        val r = size.maxDimension * 0.75f
        val spots = listOf(Offset(0.15f, 0.1f), Offset(0.9f, 0.3f), Offset(0.2f, 0.85f), Offset(0.85f, 0.95f))
        spots.forEachIndexed { i, p ->
            val a = t + i * 1.7f
            val c = Offset(size.width * (p.x + 0.08f * cos(a)), size.height * (p.y + 0.06f * sin(a * 1.3f)))
            drawCircle(Brush.radialGradient(listOf(hues[i].copy(alpha = if (dark) 0.85f else 0.75f), Color.Transparent), c, r), r, c)
        }
    }
}

/** Frosted "glass": translucent fill with a lit edge. */
fun Modifier.glass(shape: Shape, dark: Boolean, tint: Color = Color.Transparent, strong: Boolean = false): Modifier {
    val fill = if (dark) Color.White.copy(alpha = if (strong) 0.14f else 0.09f) else Color.White.copy(alpha = if (strong) 0.7f else 0.5f)
    return this
        .clip(shape)
        .background(Brush.verticalGradient(listOf(lerp(fill, tint, 0.35f).copy(alpha = fill.alpha + tint.alpha * 0.25f), fill)))
        .border(
            1f.toDp(),
            Brush.linearGradient(listOf(Color.White.copy(alpha = if (dark) 0.35f else 0.9f), Color.White.copy(alpha = 0.05f))),
            shape,
        )
}

private fun Float.toDp() = androidx.compose.ui.unit.Dp(this)
