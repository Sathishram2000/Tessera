package app.tessera.android

import androidx.compose.ui.graphics.Color
import androidx.compose.foundation.layout.*
import androidx.compose.animation.animateColorAsState
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.foundation.shape.CircleShape
import android.Manifest
import android.view.WindowManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.input.OffsetMapping
import androidx.compose.ui.text.input.TransformedText
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import com.google.zxing.EncodeHintType
import com.google.zxing.common.BitMatrix
import com.google.zxing.qrcode.QRCodeWriter
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import kotlinx.coroutines.delay
import android.content.pm.PackageManager
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LifecycleResumeEffect
import android.app.Activity
import com.google.zxing.BarcodeFormat
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.MultiFormatReader
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.common.HybridBinarizer
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.concurrent.Executors

/** Sync with the Mac by QR codes, either way. Whoever receives takes only what is new to it. */
@Composable
fun SyncScreen() {
    val app = LocalApp.current
    var sending by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize().safeDrawingPadding().padding(start = 22.dp, end = 22.dp, top = 14.dp)) {
        TopBar("Sync with Mac", { IconButton(Ico.back, "Back") { app.back() } }) { Spacer(Modifier.width(52.dp)) }
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = 40.dp),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(18.dp)) {
            Row(Modifier.fillMaxWidth().background(DS.grey, CircleShape).padding(5.dp).selectableGroup()) {
                listOf(false to "Get from Mac", true to "Send to Mac").forEach { (value, label) ->
                    val on = sending == value
                    val fill by animateColorAsState(if (on) DS.blue else Color.Transparent, label = "tab")
                    Box(Modifier.weight(1f).heightIn(min = 48.dp).background(fill, CircleShape).press(0.97f) { sending = value }
                        .semantics { selected = on; role = Role.Tab }, Alignment.Center) { T(label, 16, 700, color = if (on) Color.White else DS.text) }
                }
            }
            if (sending) Send() else Receive()
            T("QR codes only. Tessera has no internet access.", 13, 500, color = DS.muted)
        }
    }
}

/** This phone's vault as looping QR codes for the Mac's camera, with the one-time code to type there. */
@Composable
private fun Send() {
    val app = LocalApp.current
    if (app.store.vault.count == 0) { Notice("There is nothing on this phone to send yet."); return }
    val code = remember { Sync.newCode() }
    var codes by remember { mutableStateOf<List<BitMatrix>>(emptyList()) }
    var i by remember { mutableIntStateOf(0) }
    LaunchedEffect(Unit) {
        val v = app.store.vault
        // small slices: big squares that a webcam can read off a phone
        codes = withContext(Dispatchers.Default) { Sync.frames(v, code, 200).map(::qr) }
        while (true) { delay(250); i = (i + 1) % codes.size }
    }
    // full brightness and no sleeping while the Mac reads the screen
    val window = (LocalContext.current as Activity).window
    DisposableEffect(Unit) {
        fun bright(level: Float) { window.attributes = window.attributes.apply { screenBrightness = level } }
        bright(WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_FULL); window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        onDispose { bright(WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE); window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) }
    }
    Notice("On your Mac, open Tessara, click Sync, then Get from phone. Hold this screen up to its camera.")
    Box(Modifier.enter(100, 700, from = 0.94f).fillMaxWidth().aspectRatio(1f).background(Color.White, RoundedCornerShape(34.dp)).padding(14.dp), Alignment.Center) {
        val m = codes.getOrNull(i)
        if (m == null) CircularProgressIndicator(color = DS.blue, strokeWidth = 6.dp)
        else Canvas(Modifier.fillMaxSize().semantics { contentDescription = "Sync code for your Mac" }) {
            val cell = size.width / m.width
            for (y in 0 until m.height) for (x in 0 until m.width) if (m[x, y]) drawRect(Color.Black, Offset(x * cell, y * cell), Size(cell + 0.5f, cell + 0.5f))
        }
    }
    T(if (codes.size > 1) "Part ${i + 1} of ${codes.size}, on a loop" else "Hold it still", 15, 600, color = DS.muted)
    T("Then type this code on your Mac", 16, 600)
    Box(Modifier.fillMaxWidth().background(DS.ink, CircleShape).padding(vertical = 18.dp), Alignment.Center) {
        androidx.compose.material3.Text(code.chunked(4).joinToString(" "), color = DS.lime, fontSize = 32.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, letterSpacing = 4.sp)
    }
    Notice("Your Mac takes only what's new or changed later on this phone.")
    SolidButton("Done", modifier = Modifier.fillMaxWidth()) { app.back() }
}

private fun qr(text: String) = QRCodeWriter().encode(text, BarcodeFormat.QR_CODE, 0, 0, mapOf(EncodeHintType.ERROR_CORRECTION to ErrorCorrectionLevel.L, EncodeHintType.MARGIN to 2))

/** Scan the Mac's looping QR codes and type the one-time code. */
@Composable
private fun Receive() {
    val app = LocalApp.current
    val scope = rememberCoroutineScope()
    val assembler = remember { Sync.Assembler() }
    var received by remember { mutableIntStateOf(0) }
    var total by remember { mutableIntStateOf(0) }
    var stage by remember { mutableStateOf("scan") }       // scan → code → working → done
    var code by remember { mutableStateOf("") }
    var error by remember { mutableStateOf<String?>(null) }
    var result by remember { mutableStateOf<Pair<Vault, Merged>?>(null) }

    when (stage) {
        "scan" -> {
            Notice("On your Mac, open Tessara and click Sync. Point the camera at the code until every part is collected.")
            QrScanner { text ->
                if (assembler.add(text)) {
                    received = assembler.received; total = assembler.total
                    if (assembler.complete && stage == "scan") stage = "code"
                }
            }
            Progress(received, total)
        }
        "code" -> {
            T("All $total part${if (total == 1) "" else "s"} in", 34, 700)
            Notice("Now type the 8-character code shown on your Mac.")
            TextInput(code, { code = it; error = null }, singleLine = true,
                    // shown in capitals but kept as typed: rewriting the text would drop letters typed quickly
                    visualTransformation = { TransformedText(AnnotatedString(it.text.map(Char::uppercaseChar).joinToString("")), OffsetMapping.Identity) },
                textStyle = TextStyle(fontSize = 32.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, letterSpacing = 6.sp,
                    color = DS.text, textAlign = TextAlign.Center),
                keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Characters, autoCorrectEnabled = false),
                cursorBrush = SolidColor(DS.blue),
                modifier = Modifier.fillMaxWidth().semantics { contentDescription = "Code from your Mac" }.background(DS.grey, CircleShape).border(2.dp, DS.blue, CircleShape).padding(vertical = 18.dp))
            error?.let { Notice(it, DS.red, Color.White) }
            Notice("Only what's new or changed later on your Mac is taken. Nothing on this phone is deleted.")
            SolidButton("Unlock and add", modifier = Modifier.fillMaxWidth(), enabled = Sync.normalize(code).length == 8) {
                stage = "working"
                scope.launch {
                    val opened = withContext(Dispatchers.Default) { runCatching { Sync.open(assembler.blob(), code) } }
                    opened.onSuccess { result = it to app.store.merge(it); stage = "done" }
                        .onFailure { error = if (it is Sync.WrongCode) "That code doesn't match. Check it on your Mac." else "Couldn't read the data: ${it.message}"; stage = "code" }
                }
            }
        }
        "working" -> {
            Spacer(Modifier.height(60.dp))
            CircularProgressIndicator(color = DS.blue, strokeWidth = 6.dp)
            T("Decrypting…", 24, 700)
        }
        else -> {
            val (sent, m) = result ?: return
            val stamp = remember { java.text.SimpleDateFormat("d MMM yyyy, h:mm a", java.util.Locale.getDefault()).format(java.util.Date()) }
            Box(Modifier.enter(150, y = 40.dp).background(DS.grey, RoundedCornerShape(34.dp)).padding(18.dp)) {
                Paper("Tessera", "Synced from your Mac · $stamp", Ico.check,
                    listOf("New items added" to "${m.added}", "Items updated" to "${m.updated}", "Nothing newer" to "${sent.count - m.added - m.updated}"),
                    "On this phone" to "${m.vault.count} items", if (m.added + m.updated == 0) "This phone already had everything" else "This phone is up to date", "SYNCED")
            }
            SolidButton("Done", modifier = Modifier.fillMaxWidth()) { app.back() }
        }
    }
}

@Composable
private fun Progress(received: Int, total: Int) {
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        T(if (total == 0) "Looking for the code…" else "$received of $total parts", 18, 600)
        // one bar of the barcode lights up at a time
        Row(Modifier.fillMaxWidth().height(44.dp), Arrangement.SpaceBetween) {
            repeat(38) { k -> val c by animateColorAsState(if (total > 0 && k < 38f * received / total) DS.blue else DS.muted.copy(alpha = 0.3f), label = "bar"); Box(Modifier.fillMaxHeight().width(((k * 7 + 4) % 3 + 2).dp).background(c)) }
        }
    }
}

/** Square camera view that reports every QR code it sees; asks for the camera first if needed. */
@Composable
fun QrScanner(onText: (String) -> Unit) {
    val ctx = LocalContext.current
    var granted by remember { mutableStateOf(ContextCompat.checkSelfPermission(ctx, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) }
    // asked directly: biometric's old FragmentActivity crashes on the request codes activity-compose picks. The answer is read on return.
    fun ask() = ActivityCompat.requestPermissions(ctx as Activity, arrayOf(Manifest.permission.CAMERA), 1)
    LaunchedEffect(Unit) { if (!granted) ask() }
    LifecycleResumeEffect(Unit) { granted = ContextCompat.checkSelfPermission(ctx, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED; onPauseOrDispose {} }
    Box(Modifier.enter(100, 700, from = 0.94f).fillMaxWidth().aspectRatio(1f).clip(RoundedCornerShape(34.dp)).background(Color(0xFF0D0D0D)),
        contentAlignment = Alignment.Center) {
        if (granted) QrCamera(onText)
        else Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp)) {
            CircleIcon(Ico.scan, DS.blue, Color.White, 80.dp, 34.dp, Modifier.pulse(DS.blue))
            SolidButton("Allow the camera", DS.lime, ink = DS.ink) { ask() }
        }
    }
}

/** CameraX preview with a ZXing QR reader on every frame (decoding happens on-device). */
@Composable
private fun QrCamera(onText: (String) -> Unit) {
    val ctx = LocalContext.current
    val owner = LocalLifecycleOwner.current
    val executor = remember { Executors.newSingleThreadExecutor() }
    val reader = remember {
        MultiFormatReader().apply { setHints(mapOf(DecodeHintType.POSSIBLE_FORMATS to listOf(BarcodeFormat.QR_CODE), DecodeHintType.TRY_HARDER to true)) }
    }
    val main = remember { ContextCompat.getMainExecutor(ctx) }
    // turn the camera off when leaving the page
    DisposableEffect(Unit) { onDispose { ProcessCameraProvider.getInstance(ctx).let { f -> f.addListener({ f.get().unbindAll(); executor.shutdown() }, main) } } }
    AndroidView(factory = { c ->
        val view = PreviewView(c).apply { scaleType = PreviewView.ScaleType.FILL_CENTER; implementationMode = PreviewView.ImplementationMode.COMPATIBLE }   // moves and clips with the sheet
        val future = ProcessCameraProvider.getInstance(c)
        future.addListener({
            val provider = future.get()
            val preview = Preview.Builder().build().also { it.surfaceProvider = view.surfaceProvider }
            val analysis = ImageAnalysis.Builder().setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST).build()
            analysis.setAnalyzer(executor) { image -> decode(image, reader)?.let { t -> main.execute { onText(t) } } }
            provider.unbindAll()
            provider.bindToLifecycle(owner, CameraSelector.DEFAULT_BACK_CAMERA, preview, analysis)
        }, main)
        view
    }, modifier = Modifier.fillMaxSize())
}

private fun decode(image: ImageProxy, reader: MultiFormatReader): String? = image.use {
    val plane = it.planes[0]
    val buf = plane.buffer
    val w = it.width; val h = it.height
    val stride = plane.rowStride
    val data = ByteArray(w * h)
    for (row in 0 until h) { buf.position(row * stride); buf.get(data, row * w, w) }
    try {
        reader.decodeWithState(BinaryBitmap(HybridBinarizer(PlanarYUVLuminanceSource(data, w, h, 0, 0, w, h, false)))).text
    } catch (e: Exception) { null } finally { reader.reset() }
}
