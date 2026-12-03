package app.tessera.android

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Labelled field: ink box that switches to the section colour, with a thick underline, while focused. */
@Composable
fun ComicField(
    label: String, value: String, onChange: (String) -> Unit, tint: Color, prompt: String = "", mono: Boolean = false,
    secure: Boolean = false, keyboard: KeyboardType = KeyboardType.Text, modifier: Modifier = Modifier, trailing: @Composable (() -> Unit)? = null,
) {
    var focused by remember { mutableStateOf(false) }
    Column(modifier) {
        Text(label.uppercase(), fontFamily = Display, fontSize = 14.sp, color = LocalContentColor().copy(alpha = 0.7f))
        Spacer(Modifier.height(6.dp))
        Row(
            Modifier.fillMaxWidth().background(Comic.paper(LocalDark.current), Comic.shape)
                .border(2.dp, Comic.ink, Comic.shape)
                .drawBehind { if (focused) drawRect(tint, topLeft = androidx.compose.ui.geometry.Offset(0f, size.height - 4.dp.toPx()), size = androidx.compose.ui.geometry.Size(size.width, 4.dp.toPx())) }
                .padding(horizontal = 14.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.weight(1f)) {
                if (value.isEmpty()) Text(prompt, fontSize = 15.sp, color = LocalContentColor().copy(alpha = 0.35f), fontFamily = if (mono) FontFamily.Monospace else FontFamily.Default)
                TextInput(value, onChange, singleLine = true,
                    textStyle = TextStyle(fontSize = 15.sp, color = LocalContentColor(), fontFamily = if (mono) FontFamily.Monospace else FontFamily.Default),
                    cursorBrush = SolidColor(tint), visualTransformation = if (secure) PasswordVisualTransformation() else VisualTransformation.None,
                    keyboardOptions = KeyboardOptions(keyboardType = keyboard),
                    modifier = Modifier.fillMaxWidth().onFocusChanged { focused = it.isFocused })
            }
            trailing?.invoke()
        }
    }
}
