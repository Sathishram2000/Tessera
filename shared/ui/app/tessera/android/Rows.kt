package app.tessera.android

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.core.LinearEasing
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

// List rows made of the thing itself, matching the Mac sidebar:
// notes are taped paper slips, cards sit in a wallet stack, keys hang as luggage tags, codes are ticket stubs.

/** Tap target without the default ripple (the rows animate instead). */
@Composable
private fun Modifier.tap(onClick: () -> Unit) = this.clickable(remember { MutableInteractionSource() }, null, onClick = onClick)

// MARK: Notes

@Composable
fun NoteSlip(n: Note, index: Int, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val words = n.body.split(Regex("\\s+")).count { it.isNotEmpty() }
    val preview = n.body.lines().filter { it.isNotBlank() }.take(2).joinToString(" · ")
    val tilt = if (index % 2 == 0) -0.8f else 0.7f
    Box(modifier.fillMaxWidth().padding(top = 10.dp).rotate(tilt).tap(onClick)) {
        Row(Modifier.fillMaxWidth().comic(Paper.sheet, 3.dp, RoundedCornerShape(3.dp))) {
            Box(Modifier.padding(start = 14.dp).width(2.dp).height(104.dp).background(Paper.margin.copy(alpha = 0.6f)))
            Column(Modifier.padding(start = 12.dp, end = 14.dp, top = 14.dp, bottom = 12.dp), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                Text(n.title.ifEmpty { "Untitled" }, fontFamily = Paper.type, fontWeight = FontWeight.Bold, fontSize = 17.sp, color = Paper.ink,
                    maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(preview.ifEmpty { "A blank page…" }, fontFamily = Paper.type, fontSize = 13.sp, color = Paper.ink.copy(alpha = 0.65f),
                    maxLines = 2, overflow = TextOverflow.Ellipsis)
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(relativeDay(n.updated).uppercase(), Modifier.rotate(-3f).border(1.5.dp, Paper.margin, RoundedCornerShape(2.dp))
                        .padding(horizontal = 5.dp, vertical = 1.dp), fontFamily = Paper.type, fontWeight = FontWeight.Bold, fontSize = 10.sp, color = Paper.margin)
                    Spacer(Modifier.weight(1f))
                    Text("$words word${if (words == 1) "" else "s"}", fontFamily = Paper.type, fontSize = 11.sp, color = Paper.ink.copy(alpha = 0.5f))
                }
            }
        }
        // strip of tape holding the slip down
        Box(Modifier.align(if (index % 2 == 0) Alignment.TopStart else Alignment.TopEnd)
            .padding(start = 70.dp, end = 70.dp).offset(y = (-8).dp).rotate(if (index % 2 == 0) -5f else 4f)
            .size(54.dp, 15.dp).background(Comic.yellow.copy(alpha = 0.8f)).border(1.dp, Comic.ink.copy(alpha = 0.25f)))
    }
}

// MARK: Wallet

/** Card in a wallet slot; stacked with negative spacing so each card's top strip peeks out. */
@Composable
fun WalletSlot(c: Card, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val fill = Comic.cardFills[Math.floorMod(c.style, Comic.cardFills.size)]
    val ink = Comic.on(fill)
    Box(modifier.fillMaxWidth().height(150.dp).tap(onClick).comic(fill, 4.dp, RoundedCornerShape(12.dp), 2.5.dp)) {
        Canvas(Modifier.fillMaxSize()) {   // halftone corner
            val step = 9.dp.toPx()
            var y = step / 2
            while (y < size.height * 0.55f) {
                var x = size.width * 0.5f
                while (x < size.width) { drawCircle(Color.White.copy(alpha = 0.22f * (x / size.width)), 1.6.dp.toPx(), Offset(x, y)); x += step }
                y += step
            }
        }
        Column(Modifier.fillMaxSize().padding(horizontal = 16.dp, vertical = 12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(c.nickname.ifEmpty { c.brand }.uppercase(), Modifier.weight(1f), fontFamily = Display, fontSize = 20.sp, color = ink, maxLines = 1)
                Text("•• ${c.last4}", fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, fontSize = 16.sp, color = ink)
            }
            Spacer(Modifier.height(30.dp))   // the chip sits below the strip that peeks out of the wallet
            Box(Modifier.size(32.dp, 23.dp).background(Comic.yellow).border(2.dp, Comic.ink))
            Spacer(Modifier.weight(1f))
            Row(verticalAlignment = Alignment.Bottom) {
                Text(c.holder.uppercase(), Modifier.weight(1f), fontFamily = Display, fontSize = 13.sp, color = ink.copy(alpha = 0.85f), maxLines = 1)
                Text(c.expiry, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, fontSize = 12.sp, color = ink)
                Text(c.brand.uppercase(), Modifier.padding(start = 8.dp), fontFamily = Display, fontSize = 22.sp, color = ink)
            }
        }
    }
}

// MARK: Keys

/** Luggage tag: chamfered left end with a punched hole. */
object KeyTagShape : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline {
        val c = minOf(with(density) { 20.dp.toPx() }, size.height * 0.34f)
        val tag = Path().apply {
            moveTo(c, 0f); lineTo(size.width, 0f); lineTo(size.width, size.height); lineTo(c, size.height)
            lineTo(0f, size.height - c); lineTo(0f, c); close()
        }
        val r = with(density) { 6.5.dp.toPx() }
        val cx = with(density) { 23.dp.toPx() }
        val hole = Path().apply { addOval(Rect(Offset(cx, size.height / 2), r)) }
        return Outline.Generic(Path().apply { op(tag, hole, PathOperation.Difference) })
    }
}

@Composable
fun KeyTagRow(l: Login, reused: Boolean, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val weak = Strength.isWeak(l.password)
    val (stamp, stampColor) = when { weak -> "WEAK" to Comic.pink; reused -> "REUSED" to Comic.orange; else -> "SAFE" to Comic.forest }
    Box(modifier.fillMaxWidth().tap(onClick)) {
        Row(Modifier.fillMaxWidth().comic(Comic.teal, 3.dp, KeyTagShape, 2.5.dp).padding(start = 42.dp, end = 14.dp, top = 12.dp, bottom = 12.dp),
            verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(38.dp).background(Comic.ink, CircleShape), contentAlignment = Alignment.Center) {
                Text(l.site.take(1).uppercase().ifEmpty { "?" }, fontFamily = Display, fontSize = 20.sp, color = Color.White)
            }
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Text(l.site.uppercase(), fontFamily = Display, fontSize = 20.sp, color = Comic.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(l.username.ifEmpty { "no username" }, fontSize = 12.sp, fontWeight = FontWeight.Medium, color = Comic.ink.copy(alpha = 0.75f),
                    maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            Text(stamp, Modifier.rotate(-8f).background(Color.White.copy(alpha = 0.85f), RoundedCornerShape(3.dp))
                .border(2.dp, stampColor, RoundedCornerShape(3.dp)).padding(horizontal = 6.dp, vertical = 2.dp),
                fontFamily = Display, fontSize = 13.sp, color = stampColor)
        }
        // the string through the hole
        Box(Modifier.align(Alignment.CenterStart).offset(x = 2.dp, y = (-10).dp).rotate(-25f).size(26.dp, 3.dp).background(Comic.ink, RoundedCornerShape(2.dp)))
    }
}

// MARK: Codes

/** Ticket stub: round notches on both sides. */
object TicketShape : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline {
        val n = with(density) { 10.dp.toPx() }
        val body = Path().apply { addRoundRect(RoundRect(Rect(Offset.Zero, size), CornerRadius(with(density) { 4.dp.toPx() }))) }
        val notches = Path().apply {
            addOval(Rect(Offset(0f, size.height / 2), n)); addOval(Rect(Offset(size.width, size.height / 2), n))
        }
        return Outline.Generic(Path().apply { op(body, notches, PathOperation.Difference) })
    }
}

@Composable
fun CodeTicket(a: OTPAccount, now: Long, onClick: () -> Unit, modifier: Modifier = Modifier, highlight: Boolean = false) {
    val code = TOTP.code(a.secret, now, a.digits, a.period)
    val left = TOTP.secondsLeft(a.period, now)
    val fill = if (highlight) Comic.yellow else Comic.violet
    val ink = Comic.on(fill)
    val fraction by animateFloatAsState(left.toFloat() / a.period, tween(if (left == a.period) 250 else 1000, easing = LinearEasing), label = "drain")
    Column(modifier.fillMaxWidth().tap(onClick).comic(fill, 3.dp, TicketShape, 2.5.dp).padding(horizontal = 24.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(a.issuer.ifEmpty { "Account" }.uppercase(), Modifier.weight(1f), fontFamily = Display, fontSize = 17.sp, color = ink, maxLines = 1)
            Text("${left}s", fontFamily = Display, fontSize = 15.sp, color = if (left <= 5) Comic.pink else ink.copy(alpha = 0.8f))
        }
        Text(code?.let(::spaced) ?: "––– –––", fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Black, fontSize = 28.sp, color = ink)
        Canvas(Modifier.fillMaxWidth().height(2.dp)) {   // perforation
            drawLine(ink.copy(alpha = 0.5f), Offset(0f, 1f), Offset(size.width, 1f), 1.5.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(10f, 10f)))
        }
        Box(Modifier.fillMaxWidth().height(7.dp).background(Comic.ink.copy(alpha = 0.35f))) {
            Box(Modifier.fillMaxWidth(fraction.coerceIn(0f, 1f)).fillMaxHeight()
                .background(if (left <= 5) Comic.pink else if (highlight) Comic.violet else Comic.yellow))
        }
        if (a.account.isNotEmpty()) Text(a.account, fontSize = 11.sp, fontWeight = FontWeight.Medium, color = ink.copy(alpha = 0.75f), maxLines = 1)
    }
}
