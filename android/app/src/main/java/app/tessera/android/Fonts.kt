package app.tessera.android

import androidx.compose.ui.text.font.FontFamily

/** Android's built-in faces for the comic lettering and the typewriter notes. */
object Fonts {
    val display = FontFamily(android.graphics.Typeface.create("sans-serif-condensed", android.graphics.Typeface.BOLD_ITALIC))
    val typewriter = FontFamily(android.graphics.Typeface.create("serif-monospace", android.graphics.Typeface.NORMAL))
}
