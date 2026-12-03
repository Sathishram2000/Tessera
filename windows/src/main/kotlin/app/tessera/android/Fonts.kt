package app.tessera.android

import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.platform.Typeface
import org.jetbrains.skia.FontMgr

/** Windows' own faces: Impact for the comic lettering, Courier New for typewritten notes (with fallbacks elsewhere). */
object Fonts {
    private fun system(vararg names: String, bold: Boolean = false, italic: Boolean = false): FontFamily {
        val style = org.jetbrains.skia.FontStyle(if (bold) 700 else 400, 5, if (italic) org.jetbrains.skia.FontSlant.ITALIC else org.jetbrains.skia.FontSlant.UPRIGHT)
        for (n in names) FontMgr.default.matchFamilyStyle(n, style)?.let { return FontFamily(Typeface(it)) }
        return FontFamily.Default
    }
    val display = system("Impact", "Arial Narrow", "Helvetica Neue", italic = true)
    val typewriter = system("Courier New", "American Typewriter", "Courier")
}
