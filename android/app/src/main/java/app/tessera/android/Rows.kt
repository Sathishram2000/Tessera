package app.tessera.android

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

enum class Route(val title: String, val one: String, val icon: ImageVector) {
    Notes("Notes", "note", Ico.note), Cards("Wallet", "card", Ico.card), Passwords("Keys", "key", Ico.key), Codes("Codes", "code", Ico.clock);
    fun counted(n: Int) = "$n $one${if (n == 1) "" else "s"}"
    fun count(v: Vault) = when (this) { Notes -> v.notes.size; Cards -> v.cards.size; Passwords -> v.logins.size; Codes -> v.otps.size }
}

/** The blue → black → lime rotation of small circles. */
@Composable
private fun rotation(i: Int) = when (i % 3) { 0 -> DS.blue to Color.White; 1 -> DS.ink to Color.White; else -> DS.lime to DS.ink }

/** Compact row on Home: coloured circle, two lines, something at the end. */
@Composable
fun SmallRow(index: Int, title: String, subtitle: String, onClick: () -> Unit, modifier: Modifier = Modifier, icon: ImageVector? = null, letter: String = "", end: @Composable () -> Unit = {}) {
    val (fill, ink) = rotation(index)
    Row(modifier.press(0.98f, onClick = onClick).fillMaxWidth().background(DS.row, RoundedCornerShape(22.dp)).padding(12.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
        Box(Modifier.size(48.dp).background(fill, CircleShape), contentAlignment = Alignment.Center) {
            if (icon != null) Icon(icon, null, Modifier.size(23.dp), tint = ink) else T(letter.initial(), 20, 700, Modifier.clearAndSetSemantics {}, ink)
        }
        Column(Modifier.weight(1f)) { T(title, 16, 600); if (subtitle.isNotEmpty()) T(subtitle, 13, 500, color = DS.muted) }
        end()
    }
}

fun String.initial() = take(1).uppercase().ifEmpty { "?" }

/** Big card in the item lists, cycling blue, black and grey. */
@Composable
fun BigRow(index: Int, title: String, subtitle: String, value: String, onClick: () -> Unit, modifier: Modifier = Modifier, detail: String = "",
           badge: @Composable () -> Unit, actionIcon: ImageVector, action: String, onAction: () -> Unit) {
    val kind = index % 3
    val fill = when (kind) { 0 -> DS.blue; 1 -> DS.black; else -> DS.grey }
    On(if (kind == 2) DS.text else Color.White) {
        Row(modifier.press(0.98f, onClick = onClick).fillMaxWidth().background(fill, RoundedCornerShape(28.dp)).padding(start = 10.dp, end = 12.dp, top = 10.dp, bottom = 10.dp),
            Arrangement.spacedBy(16.dp), Alignment.CenterVertically) {
            Box(Modifier.size(76.dp).background(Color.White, CircleShape), contentAlignment = Alignment.Center) { On(DS.ink) { badge() } }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                T(title, 19, 500)
                T(subtitle, 15, 400, Modifier.alpha(0.85f))
                if (detail.isNotEmpty()) T(detail, 15, 400, Modifier.alpha(0.85f))
                if (value.isNotEmpty()) T(value, 22, 600)
            }
            CircleIcon(actionIcon, if (kind == 2) DS.field else Color.White.copy(alpha = 0.16f), LocalContentColor.current, 46.dp, 21.dp, Modifier.press(0.88f, onClick = onAction), action)
        }
    }
}

/** Ring that drains with the seconds left; amber at the end. */
@Composable
fun TimerRing(left: Int, period: Int, modifier: Modifier = Modifier, color: Color = DS.lime, width: Dp = 3.dp) {
    val f by animateFloatAsState(left.toFloat() / period, tween(if (left == period) 250 else 1000, easing = LinearEasing), label = "drain")
    Canvas(modifier.fillMaxSize().padding(width / 2)) { drawArc(if (left <= 5) DS.amber else color, -90f, 360f * f, false, style = Stroke(width.toPx(), cap = StrokeCap.Round)) }
}

/** Line in a dark detail screen: white circle, label over value, buttons. */
@Composable
fun DetailRow(icon: ImageVector, label: String, value: String, modifier: Modifier = Modifier, mono: Boolean = false, ink: Color = Color.White, lines: Int = 1, onClick: (() -> Unit)? = null, end: @Composable () -> Unit = {}) {
    Row(modifier.then(if (onClick != null) Modifier.press(0.98f, onClick = onClick) else Modifier).fillMaxWidth().heightIn(min = 60.dp).background(Color(0xFF2A2A2A), RoundedCornerShape(30.dp)).padding(6.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        CircleIcon(icon, Color.White, DS.ink, 48.dp, 21.dp)
        Column(Modifier.weight(1f)) { T(label, 12, 600, color = DS.dim); T(value.ifEmpty { "—" }, 17, 600, color = ink, mono = mono, lines = lines) }
        end()
    }
}

@Composable
fun RowButton(icon: ImageVector, label: String, onClick: () -> Unit) = CircleIcon(icon, DS.control, Color.White, 44.dp, 20.dp, Modifier.press(0.88f, onClick = onClick), label)

// MARK: Payment card

/** Fill and text colour per saved card style (0–4), in the same order as the Mac app. */
val cardStyles = listOf(Color(0xFF0D0D0D) to Color.White, DS.blue to Color.White, DS.lime to DS.ink, Color(0xFFC9CCD3) to DS.ink, Color(0xFF08216B) to Color.White)
private fun styleOf(c: Card) = cardStyles[Math.floorMod(c.style, cardStyles.size)]

/** The front, or the back with the stripe and security code. */
@Composable
fun PaymentCard(c: Card, width: Dp, back: Boolean = false, revealed: Boolean = false, modifier: Modifier = Modifier) {
    val (fill, ink) = styleOf(c)
    On(ink) {
        Column(modifier.size(width, width / 1.586f).clip(RoundedCornerShape(26.dp)).silk(fill).padding(vertical = 20.dp)) {
            val inset = Modifier.fillMaxWidth().padding(horizontal = 22.dp)
            if (back) {
                Box(Modifier.fillMaxWidth().height(40.dp).background(Color.Black.copy(alpha = 0.85f)))
                Row(inset.padding(top = 16.dp), Arrangement.spacedBy(8.dp)) {
                    Box(Modifier.weight(1f).height(36.dp).background(Color.White, CircleShape).padding(horizontal = 14.dp), Alignment.CenterStart) { T(c.holder, 12, 600, color = DS.ink) }
                    Box(Modifier.size(72.dp, 36.dp).background(Color.White, CircleShape), Alignment.Center) { T(if (revealed) c.cvv.ifEmpty { "—" } else "•••", 16, 700, color = DS.ink) }
                }
                Spacer(Modifier.weight(1f))
                T("Valid thru ${c.expiry}", 13, 500, inset)
            } else {
                Row(inset, verticalAlignment = Alignment.CenterVertically) {
                    T(c.nickname.ifEmpty { "Card" }, 16, 500, Modifier.weight(1f).alpha(0.8f)); T(c.brand, 20, 700)
                }
                Spacer(Modifier.weight(1f))
                T(if (revealed) c.grouped.ifEmpty { "•••• •••• •••• ••••" } else "••••  ••••  ••••  ${c.last4}", 23, 600, inset)
                Spacer(Modifier.weight(1f))
                Row(inset, Arrangement.spacedBy(14.dp)) { T(c.holder.ifEmpty { "Your name" }, 13, 600); T(c.expiry.ifEmpty { "MM/YY" }, 13, 500, Modifier.alpha(0.8f)) }
            }
        }
    }
}

/** A card in the wallet stack; [Overlap] leaves its top strip showing. */
@Composable
fun WalletSlot(c: Card, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val (fill, ink) = styleOf(c)
    val shape = RoundedCornerShape(28.dp)
    On(ink) {
        Column(modifier.press(0.98f, onClick = onClick).fillMaxWidth().height(170.dp).border(2.dp, DS.page, shape).padding(2.dp).clip(shape).silk(fill).padding(horizontal = 22.dp, vertical = 20.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) { T(c.nickname.ifEmpty { c.brand }, 20, 600, Modifier.weight(1f)); T("•• ${c.last4}", 17, 600) }
            Spacer(Modifier.weight(1f))
            Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { T(c.holder, 13, 600, Modifier.weight(1f)); T(c.expiry, 13, 600); T(c.brand, 19, 700) }
        }
    }
}

/** Stacks children so each one overlaps the previous, leaving [step] of it showing. */
@Composable
fun Overlap(step: Dp, content: @Composable () -> Unit) {
    Layout(content) { ms, c ->
        val ps = ms.map { it.measure(c.copy(minHeight = 0)) }
        val st = step.roundToPx()
        layout(c.maxWidth, if (ps.isEmpty()) 0 else st * (ps.size - 1) + ps.last().height) { ps.forEachIndexed { i, p -> p.place(0, i * st) } }
    }
}
