package app.tessera.android

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.unit.dp

// Bill Lense's line icons (its src/ui.jsx), plus the vault's own drawn the same way: 24 grid, 2 px round strokes.

private fun line(vararg paths: String, width: Float = 2f) = ImageVector.Builder("icon", 24.dp, 24.dp, 24f, 24f).apply {
    paths.forEach { addPath(addPathNodes(it), stroke = SolidColor(Color.Black), strokeLineWidth = width, strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round) }
}.build()

private fun solid(vararg paths: String) = ImageVector.Builder("icon", 24.dp, 24.dp, 24f, 24f).apply {
    paths.forEach { addPath(addPathNodes(it), fill = SolidColor(Color.Black)) }
}.build()

private fun dot(x: Float, y: Float, r: Float) = "M${x - r},${y} a$r,$r 0 1,0 ${2 * r},0 a$r,$r 0 1,0 ${-2 * r},0 z"
private fun box(x: Float, y: Float, w: Float, h: Float, r: Float) =
    "M${x + r},$y h${w - 2 * r} a$r,$r 0 0,1 $r,$r v${h - 2 * r} a$r,$r 0 0,1 ${-r},$r h${-(w - 2 * r)} a$r,$r 0 0,1 ${-r},${-r} v${-(h - 2 * r)} a$r,$r 0 0,1 $r,${-r} z"

object Ico {
    val dots = solid(dot(12f, 5f, 2.6f), dot(5f, 12f, 2.6f), dot(19f, 12f, 2.6f), dot(12f, 19f, 2.6f))
    val search = line(dot(11f, 11f, 7.5f), "M20.5,20.5 l-4,-4")
    val back = line("M15,18 l-6,-6 l6,-6")
    val x = line("M6,6 l12,12 M18,6 L6,18", width = 2.4f)
    val plus = line("M12,5 v14 M5,12 h14", width = 2.6f)
    val check = line("M5,12.5 l4.5,4.5 L19,7.5")
    val arrowUpRight = line("M7,17 L17,7 M8,7 h9 v9")
    val trash = line("M4,7 h16 M10,11 v6 M14,11 v6 M6,7 l1,13 h10 l1,-13 M9,7 V4 h6 v3")
    val eye = line("M2,12 s3.6,-7 10,-7 s10,7 10,7 s-3.6,7 -10,7 S2,12 2,12 z", dot(12f, 12f, 3f))
    val eyeOff = line("M2,12 s3.6,-7 10,-7 s10,7 10,7 s-3.6,7 -10,7 S2,12 2,12 z", dot(12f, 12f, 3f), "M4,20 L20,4")
    val bell = line("M6,8 a6,6 0 1,1 12,0 c0,7 3,8 3,8 H3 s3,-1 3,-8", "M10.3,20 a1.9,1.9 0 0,0 3.4,0")
    val sliders = line(dot(6f, 8f, 2f), "M12,8 h8", dot(18f, 16f, 2f), "M4,16 h8")
    val sparkle = solid("M12,0 c0.6,6.6 5.4,11.4 12,12 c-6.6,0.6 -11.4,5.4 -12,12 c-0.6,-6.6 -5.4,-11.4 -12,-12 C6.6,11.4 11.4,6.6 12,0 z")

    val note = line("M6,3 h12 a2,2 0 0,1 2,2 v9 l-6,7 H6 a2,2 0 0,1 -2,-2 V5 a2,2 0 0,1 2,-2 z", "M14,21 v-5 a2,2 0 0,1 2,-2 h4", "M8,8 h8 M8,12 h4")
    val card = line(box(2.5f, 5f, 19f, 14f, 3f), "M2.5,10 h19 M6.5,15 h4")
    val key = line(dot(8f, 15.5f, 4.5f), "M11.2,12.3 L20,3.5 M16,7.5 l3,3 M13.5,10 l2,2")
    val clock = line(box(4f, 4f, 16f, 16f, 5f), "M12,8 v4 l2.5,1.5")
    val copy = line(box(9f, 9f, 11f, 11f, 3f), "M15,5.5 A2.5,2.5 0 0,0 12.5,4 h-6 A2.5,2.5 0 0,0 4,6.5 v6 A2.5,2.5 0 0,0 5.5,15")
    val edit = line("M4,20 l1,-4.5 L16.5,4 a2.1,2.1 0 0,1 3.5,3.5 L8.5,19 z M14,6.5 l3.5,3.5")
    val scan = line("M4,8 V6 a2,2 0 0,1 2,-2 h2 M16,4 h2 a2,2 0 0,1 2,2 v2 M20,16 v2 a2,2 0 0,1 -2,2 h-2 M8,20 H6 a2,2 0 0,1 -2,-2 v-2", box(8.5f, 8.5f, 7f, 7f, 1.5f))
    val flip = line("M4,11 a8,8 0 0,1 14,-4.5 L20,9 M20,4 v5 h-5 M20,13 a8,8 0 0,1 -14,4.5 L4,15 M4,20 v-5 h5")
    val shield = line("M12,3 l8,3 v6 c0,5 -3.5,8 -8,9.5 C7.5,20 4,17 4,12 V6 z", "M8.5,12 l2.5,2.5 l4.5,-5")
    val tap = line("M7,9 a5,5 0 0,1 0,6 M11,6.5 a9,9 0 0,1 0,11 M15,4 a13,13 0 0,1 0,16")
    val finger = line("M12,11 v2.5 c0,2.5 -0.6,4.7 -1.8,6.8", "M8.5,18.5 c0.7,-1.6 1,-3.3 1,-5 V11 a2.5,2.5 0 0,1 5,0 v2.5 c0,2.3 -0.4,4.5 -1.2,6.5",
        "M5.5,16 c0.4,-1.1 0.5,-2 0.5,-3 V11 a6,6 0 0,1 12,0 v2.5 c0,1.6 -0.2,3.1 -0.6,4.5", "M4,7 a9.5,9.5 0 0,1 16.5,0.5", width = 1.6f)
}
