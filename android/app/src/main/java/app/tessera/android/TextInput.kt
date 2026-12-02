package app.tessera.android

import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import kotlinx.coroutines.launch
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.input.VisualTransformation

/**
 * Text field that owns its editing state (text + cursor), so fast typing is never dropped
 * when the screen recomposes; it only adopts [value] when it changes from outside (e.g. "Generate").
 */
@Composable
fun TextInput(
    value: String, onValueChange: (String) -> Unit, modifier: Modifier = Modifier, textStyle: TextStyle = TextStyle.Default,
    singleLine: Boolean = false, cursorBrush: Brush, visualTransformation: VisualTransformation = VisualTransformation.None,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
) {
    var state by remember { mutableStateOf(TextFieldValue(value, TextRange(value.length))) }
    if (state.text != value) state = TextFieldValue(value, TextRange(value.length))
    BasicTextField(
        state, { next -> state = next; if (next.text != value) onValueChange(next.text) }, modifier,
        textStyle = textStyle, singleLine = singleLine, cursorBrush = cursorBrush,
        visualTransformation = visualTransformation, keyboardOptions = keyboardOptions,
    )
}

/**
 * The Mac's typewriter strike, on Android: each typed letter is hidden in the text and drawn as an
 * overlay that drops 10 dp onto the page and inks in over ~110 ms. Spaces and deletions don't strike.
 */
@Composable
fun TypewriterText(value: String, onValueChange: (String) -> Unit, textStyle: TextStyle, cursorBrush: Brush, modifier: Modifier = Modifier) {
    var state by remember { mutableStateOf(TextFieldValue(value, TextRange(value.length))) }
    if (state.text != value) state = TextFieldValue(value, TextRange(value.length))
    var strike by remember { mutableStateOf(-1) }
    val drop = remember { androidx.compose.animation.core.Animatable(1f) }
    var layout by remember { mutableStateOf<androidx.compose.ui.text.TextLayoutResult?>(null) }
    val scope = androidx.compose.runtime.rememberCoroutineScope()
    val density = androidx.compose.ui.platform.LocalDensity.current
    val reduceMotion = android.provider.Settings.Global.getFloat(
        androidx.compose.ui.platform.LocalContext.current.contentResolver, android.provider.Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
    val hiding = strike in state.text.indices && drop.value < 1f
    BasicTextField(
        state,
        { next ->
            val typed = next.text.length == state.text.length + 1 && next.selection.collapsed
            state = next
            if (next.text != value) onValueChange(next.text)
            val i = next.selection.start - 1
            if (typed && !reduceMotion && i in next.text.indices && !next.text[i].isWhitespace()) {
                strike = i
                scope.launch {
                    drop.snapTo(0f)
                    drop.animateTo(1f, androidx.compose.animation.core.tween(110, easing = androidx.compose.animation.core.FastOutLinearInEasing))
                }
            }
        },
        modifier, textStyle = textStyle, cursorBrush = cursorBrush,
        visualTransformation = {
            if (!hiding) androidx.compose.ui.text.input.TransformedText(it, androidx.compose.ui.text.input.OffsetMapping.Identity)
            else androidx.compose.ui.text.input.TransformedText(
                androidx.compose.ui.text.buildAnnotatedString {
                    append(it)
                    addStyle(androidx.compose.ui.text.SpanStyle(color = androidx.compose.ui.graphics.Color.Transparent), strike, strike + 1)
                }, androidx.compose.ui.text.input.OffsetMapping.Identity)
        },
        onTextLayout = { layout = it },
        decorationBox = { inner ->
            androidx.compose.foundation.layout.Box {
                inner()
                val l = layout
                if (hiding && l != null && strike < l.layoutInput.text.length) {
                    val box = l.getBoundingBox(strike)
                    androidx.compose.material3.Text(
                        state.text[strike].toString(), style = textStyle,
                        modifier = Modifier.graphicsLayer {
                            translationX = box.left
                            translationY = box.top - (1f - drop.value) * 10f * density.density
                            alpha = drop.value
                        },
                    )
                }
            }
        },
    )
}
