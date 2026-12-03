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
    /** Rewrites an edit before it lands (text and caret), e.g. the notes calculator. */
    transform: (TextFieldValue) -> TextFieldValue = { it },
) {
    var state by remember { mutableStateOf(TextFieldValue(value, TextRange(value.length))) }
    if (state.text != value) state = TextFieldValue(value, TextRange(value.length))
    BasicTextField(
        state, { raw -> val next = transform(raw); state = next; if (next.text != value) onValueChange(next.text) }, modifier,
        textStyle = textStyle, singleLine = singleLine, cursorBrush = cursorBrush,
        visualTransformation = visualTransformation, keyboardOptions = keyboardOptions,
    )
}
