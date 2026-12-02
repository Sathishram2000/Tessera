package app.tessera.android

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

// The phone's version of the Mac's motion: objects lean with the phone (as they lean toward the cursor
// on the Mac), squash and tilt toward your finger when pressed, and arrive with a staggered spring.

/** Device tilt in -1..1 on each axis, relative to how the phone was held when the screen opened. */
@Composable
fun rememberDeviceTilt(): State<Offset> {
    val ctx = LocalContext.current
    val tilt = remember { mutableStateOf(Offset.Zero) }
    DisposableEffect(Unit) {
        val sm = ctx.getSystemService(Context.SENSOR_SERVICE) as SensorManager
        val sensor = sm.getDefaultSensor(Sensor.TYPE_GRAVITY) ?: sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        var base: FloatArray? = null
        var x = 0f; var y = 0f
        val listener = object : SensorEventListener {
            override fun onSensorChanged(e: SensorEvent) {
                val b = base ?: e.values.clone().also { base = it }
                // low-pass so the objects drift rather than jitter
                x += ((-(e.values[0] - b[0]) / 4f).coerceIn(-1f, 1f) - x) * 0.12f
                y += (((e.values[1] - b[1]) / 4f).coerceIn(-1f, 1f) - y) * 0.12f
                tilt.value = Offset(x, y)
            }
            override fun onAccuracyChanged(s: Sensor?, a: Int) {}
        }
        if (sensor != null) sm.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_GAME)
        onDispose { sm.unregisterListener(listener) }
    }
    return tilt
}

/** Leans the content with the phone, like the Mac objects leaning toward the cursor. */
fun Modifier.lean(tilt: State<Offset>, degrees: Float = 9f) = this.graphicsLayer {
    rotationY = tilt.value.x * degrees
    rotationX = tilt.value.y * degrees
    cameraDistance = 16f * density
}

/** Press: squashes slightly and tilts toward the finger, springs back, light haptic; tap fires [onClick]. */
fun Modifier.pressTilt(onClick: () -> Unit) = composed {
    val scope = rememberCoroutineScope()
    val haptic = LocalHapticFeedback.current
    val scale = remember { Animatable(1f) }
    val rx = remember { Animatable(0f) }
    val ry = remember { Animatable(0f) }
    val springy = spring<Float>(dampingRatio = 0.55f, stiffness = Spring.StiffnessMediumLow)
    this
        .graphicsLayer {
            scaleX = scale.value; scaleY = scale.value
            rotationX = rx.value; rotationY = ry.value
            cameraDistance = 16f * density
        }
        .pointerInput(Unit) {
            awaitEachGesture {
                val down = awaitFirstDown()
                val px = (down.position.x / size.width - 0.5f) * 2
                val py = (down.position.y / size.height - 0.5f) * 2
                scope.launch { scale.animateTo(0.965f, tween(120)) }
                scope.launch { rx.animateTo(-py * 7f, tween(140)) }
                scope.launch { ry.animateTo(px * 7f, tween(140)) }
                val up = waitForUpOrCancellation()
                scope.launch { scale.animateTo(1f, springy) }
                scope.launch { rx.animateTo(0f, springy) }
                scope.launch { ry.animateTo(0f, springy) }
                if (up != null) { haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove); onClick() }
            }
        }
}

/** Arrives after [index] × 70 ms: rises 40 dp and fades in on a soft spring. */
fun Modifier.arrive(index: Int) = composed {
    val p = remember { Animatable(0f) }
    LaunchedEffect(Unit) { delay(index * 70L); p.animateTo(1f, spring(dampingRatio = 0.75f, stiffness = Spring.StiffnessLow)) }
    this.graphicsLayer {
        alpha = p.value.coerceIn(0f, 1f)
        translationY = (1f - p.value) * 40f * density
        val s = 0.94f + 0.06f * p.value
        scaleX = s; scaleY = s
    }
}

/** 0→1→0 every 1.1 s, for typewriter carets. */
@Composable
fun rememberBlink(): State<Float> = rememberInfiniteTransition(label = "blink").animateFloat(
    1f, 0f, infiniteRepeatable(tween(550, easing = LinearEasing), RepeatMode.Reverse), label = "caret",
)

/** Slow breathing pulse 0..1, for the vault seal. */
@Composable
fun rememberPulse(): State<Float> = rememberInfiniteTransition(label = "pulse").animateFloat(
    0f, 1f, infiniteRepeatable(tween(1800, easing = FastOutSlowInEasing), RepeatMode.Restart), label = "p",
)
