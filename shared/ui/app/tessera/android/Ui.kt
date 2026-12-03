package app.tessera.android

import androidx.compose.runtime.staticCompositionLocalOf
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

// Shared by the Android and Windows apps. Each app supplies an `object Fonts` with `display` and `typewriter`.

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

/** Typing paper for notes. */
object Paper {
    val sheet = hex(0xFFF8E7)
    val ink = hex(0x1E1C22)
    val margin = hex(0xE5484D)
    val type get() = Fonts.typewriter
}
