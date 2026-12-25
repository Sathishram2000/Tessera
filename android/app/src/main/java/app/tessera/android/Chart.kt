package app.tessera.android

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.EaseInOut
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.util.Calendar

/** What the line chart plots, and the point its pill highlights. */
class ChartData(val values: List<Float>, val marked: Int, val top: Pair<String, String>, val bottom: Pair<String, String>)

private const val DAY = 86_400_000L

/** Notes and keys changed on each of the last 14 days; null when nothing was. */
fun activityChart(times: List<Double>, now: Long = System.currentTimeMillis()): ChartData? {
    val today = Calendar.getInstance().apply { timeInMillis = now; set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0) }
    // calendar days, not 24 h steps, so a clock change doesn't shift the buckets
    val starts = (-13..1).map { d -> (today.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, d) }.timeInMillis }
    val counts = starts.zipWithNext { a, b -> times.count { it >= a && it < b } }
    val best = counts.indices.maxBy { counts[it] }
    if (counts[best] == 0) return null
    val day = if (best == 13) "today" else java.text.SimpleDateFormat("d MMM", java.util.Locale.getDefault()).format(java.util.Date(starts[best] + DAY / 2))
    return ChartData(counts.map { it.toFloat() }, best, "Busiest day · $day" to "${counts[best]} change${if (counts[best] == 1) "" else "s"}", "Last 14 days" to "${counts.sum()} in all")
}

/** Strength of every key, oldest first, marking the weakest; needs two to draw a line. */
fun strengthChart(logins: List<Login>): ChartData? {
    if (logins.size < 2) return null
    val scores = logins.sortedBy { it.updated }.map { it.site to Strength.score(it.password) }
    val weakest = scores.indices.minBy { scores[it].second }
    return ChartData(scores.map { it.second.toFloat() }, weakest, "Weakest · ${scores[weakest].first}" to strengthWord(scores[weakest].second),
        "Average" to "${scores.sumOf { it.second } * 25 / scores.size}%")
}

/** Bill Lense's chart: the pill drops down, the line draws itself, then the dots and labels pop in. */
@Composable
fun LineChart(data: ChartData, modifier: Modifier = Modifier) = key(data.values, data.marked) {
    val pill = remember { Animatable(0f) }; val line = remember { Animatable(0f) }; val area = remember { Animatable(0f) }
    val dotA = remember { Animatable(0f) }; val dotB = remember { Animatable(0f) }
    LaunchedEffect(Unit) {
        launch { pill.animateTo(1f, eased(700, 500)) }
        launch { line.animateTo(1f, tween(1400, 300, EaseInOut)) }
        launch { area.animateTo(1f, tween(800, 1000)) }
        launch { delay(1200); dotA.animateTo(1f, springy(400f, 15f)) }
        launch { delay(1350); dotB.animateTo(1f, springy(400f, 15f)) }
    }
    val n = data.values.size; val max = data.values.max().coerceAtLeast(1f)
    val at = 0.12f + data.marked / (n - 1f) * 0.76f          // keeps the pill clear of the edges
    val y = 40 + 200 - data.values[data.marked] / max * 150    // in dp
    val right = at < 0.55f                                      // labels go on whichever side has room
    val ink = DS.text; val pageColor = DS.page; val pillColor = DS.grey; val rule = DS.muted.copy(alpha = 0.4f)
    BoxWithConstraints(modifier.fillMaxWidth().height(300.dp)) {
        Canvas(Modifier.fillMaxSize()) {
            val d = 1.dp.toPx(); val px = size.width * at; val base = 240 * d
            val pts = data.values.mapIndexed { i, v -> Offset(size.width * (0.12f + i / (n - 1f) * 0.76f), base - v / max * 150 * d) }
            scale(1f, pill.value, Offset(px, 0f)) { drawRoundRect(pillColor, Offset(px - 32 * d, 0f), Size(64 * d, size.height), CornerRadius(32 * d)) }
            drawLine(rule, Offset(0f, base), Offset(size.width, base), d, pathEffect = PathEffect.dashPathEffect(floatArrayOf(3 * d, 4 * d)))
            val path = Path().apply {
                moveTo(0f, pts[0].y); lineTo(pts[0].x, pts[0].y)
                for (i in 1 until n) { val a = pts[i - 1]; val b = pts[i]; val dx = (b.x - a.x) / 2; cubicTo(a.x + dx, a.y, b.x - dx, b.y, b.x, b.y) }
                lineTo(size.width, pts.last().y)
            }
            drawPath(Path().apply { addPath(path); lineTo(size.width, 280 * d); lineTo(0f, 280 * d); close() },
                Brush.verticalGradient(listOf(DS.blue.copy(alpha = 0.28f), DS.blue.copy(alpha = 0f)), 40 * d, 280 * d), alpha = area.value)
            val measure = PathMeasure().apply { setPath(path, false) }
            drawPath(Path().also { measure.getSegment(0f, measure.length * line.value, it, true) }, DS.blue, style = Stroke(2.5f * d, cap = StrokeCap.Round, join = StrokeJoin.Round))
            // connectors, then the two dots
            val side = if (right) 1 else -1
            for ((p, cy) in listOf(dotA.value to y * d, dotB.value to 272 * d)) drawLine(ink.copy(alpha = p.coerceIn(0f, 1f)), Offset(px + side * 10 * d, cy), Offset(px + side * 38 * d, cy), 2 * d)
            drawCircle(ink, 11 * d * dotA.value, Offset(px, y * d)); drawCircle(pageColor, 7 * d * dotA.value, Offset(px, y * d))
            drawCircle(ink, 8 * d * dotB.value, Offset(px, 272 * d))
        }
        @Composable fun label(text: Pair<String, String>, centre: Float, delay: Int, from: Int) {
            val gap = maxWidth * at + 44.dp; val other = maxWidth * (1 - at) + 44.dp
            Column(Modifier.align(if (right) Alignment.TopStart else Alignment.TopEnd).padding(start = if (right) gap else 12.dp, end = if (right) 12.dp else other)
                .offset(y = (centre - 24).dp).enter(delay, 500, 0.dp, from.dp), horizontalAlignment = if (right) Alignment.Start else Alignment.End) {
                T(text.first, 14, 500, color = DS.muted); T(text.second, 22, 600)
            }
        }
        label(data.top, y, 1300, 12)
        label(data.bottom, 272f, 1450, -12)
    }
}
