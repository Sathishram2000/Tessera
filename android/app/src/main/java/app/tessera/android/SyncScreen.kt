package app.tessera.android

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.QrCodeScanner
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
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
import androidx.core.content.ContextCompat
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

/** Scan the Mac's looping QR codes, type the one-time code, and replace this phone's vault with the Mac's. */
@Composable
fun SyncScreen() {
    val app = LocalApp.current
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val assembler = remember { Sync.Assembler() }
    var received by remember { mutableIntStateOf(0) }
    var total by remember { mutableIntStateOf(0) }
    var stage by remember { mutableStateOf("scan") }       // scan → code → working → done
    var code by remember { mutableStateOf("") }
    var error by remember { mutableStateOf<String?>(null) }
    var incoming by remember { mutableStateOf<Vault?>(null) }
    var granted by remember { mutableStateOf(ContextCompat.checkSelfPermission(ctx, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) }
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted = it }
    LaunchedEffect(Unit) { if (!granted) ask.launch(Manifest.permission.CAMERA) }

    Column(Modifier.fillMaxSize().imePadding()) {
        ScreenTitle("Sync from Mac", null) { app.syncing = false }
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 40.dp),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(18.dp)) {
            when (stage) {
                "scan" -> {
                    Text("On your Mac, open Tessera and click Sync to phone. Point the camera at the code until every part is collected.",
                        fontSize = 14.sp, color = LocalContentColor().copy(alpha = 0.7f), textAlign = TextAlign.Center)
                    Box(Modifier.size(300.dp).clip(RoundedCornerShape(28.dp)).background(Color.Black).border(2.dp, Route.Codes.tint.copy(alpha = 0.7f), RoundedCornerShape(28.dp)),
                        contentAlignment = Alignment.Center) {
                        if (granted) QrCamera { text ->
                            if (assembler.add(text)) {
                                received = assembler.received; total = assembler.total
                                if (assembler.complete && stage == "scan") stage = "code"
                            }
                        } else Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Icon(Icons.Filled.QrCodeScanner, null, tint = Color.White.copy(alpha = 0.7f), modifier = Modifier.size(48.dp))
                            Spacer(Modifier.height(10.dp))
                            Text("Allow the camera to scan", color = Color.White, fontSize = 14.sp, modifier = Modifier.clickable { ask.launch(Manifest.permission.CAMERA) })
                        }
                    }
                    Progress(received, total)
                }
                "code" -> {
                    Icon(Icons.Filled.Lock, null, tint = Route.Codes.tint, modifier = Modifier.size(40.dp))
                    Text("All $total part${if (total == 1) "" else "s"} received", fontSize = 20.sp, fontWeight = FontWeight.Bold, color = LocalContentColor())
                    Text("Type the 8-character code shown on your Mac.", fontSize = 14.sp, color = LocalContentColor().copy(alpha = 0.7f))
                    TextInput(code, { code = Sync.normalize(it).take(8); error = null }, singleLine = true,
                        textStyle = TextStyle(fontSize = 32.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, letterSpacing = 6.sp,
                            color = LocalContentColor(), textAlign = TextAlign.Center),
                        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Characters, autoCorrectEnabled = false),
                        cursorBrush = SolidColor(Route.Codes.tint),
                        modifier = Modifier.fillMaxWidth().glass(RoundedCornerShape(20.dp), LocalDark.current, Route.Codes.tint.copy(alpha = 0.3f), strong = true).padding(vertical = 18.dp))
                    error?.let { Text(it, color = hex(0xFF453A), fontSize = 13.sp) }
                    if (app.store.vault.count > 0) Callout("This replaces the ${app.store.vault.count} items on this phone with what's on your Mac.")
                    Box(Modifier.fillMaxWidth().background(if (code.length == 8) Route.Codes.tint else Route.Codes.tint.copy(alpha = 0.35f), RoundedCornerShape(50))
                        .clickable(enabled = code.length == 8) {
                            stage = "working"
                            scope.launch {
                                val result = withContext(Dispatchers.Default) { runCatching { Sync.open(assembler.blob(), code) } }
                                result.onSuccess { incoming = it; app.store.replace(it); stage = "done" }
                                    .onFailure { error = if (it is Sync.WrongCode) "That code doesn't match — check it on your Mac." else "Couldn't read the data: ${it.message}"; stage = "code" }
                            }
                        }.padding(vertical = 15.dp), contentAlignment = Alignment.Center) {
                        Text("Unlock and copy", color = Color.White, fontWeight = FontWeight.SemiBold, fontSize = 16.sp)
                    }
                }
                "working" -> {
                    Spacer(Modifier.height(60.dp))
                    CircularProgressIndicator(color = Route.Codes.tint)
                    Text("Decrypting…", fontSize = 15.sp, color = LocalContentColor())
                }
                else -> {
                    val v = incoming ?: Vault()
                    Spacer(Modifier.height(30.dp))
                    Icon(Icons.Filled.CheckCircle, null, tint = hex(0x34C759), modifier = Modifier.size(64.dp))
                    Text("Synced", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = LocalContentColor())
                    Text("${v.notes.size} notes · ${v.cards.size} cards · ${v.logins.size} passwords · ${v.otps.size} codes",
                        fontSize = 14.sp, color = LocalContentColor().copy(alpha = 0.7f), textAlign = TextAlign.Center)
                    GlassButton("Done", tint = Route.Codes.tint) { app.syncing = false; app.go(Route.Home) }
                }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Filled.Warning, null, tint = LocalContentColor().copy(alpha = 0.4f), modifier = Modifier.size(14.dp))
                Spacer(Modifier.width(6.dp))
                Text("Camera only — Tessera has no internet access.", fontSize = 12.sp, color = LocalContentColor().copy(alpha = 0.5f))
            }
        }
    }
}

@Composable
private fun Progress(received: Int, total: Int) {
    val tint = Route.Codes.tint
    val track = LocalContentColor().copy(alpha = 0.12f)
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(44.dp), contentAlignment = Alignment.Center) {
            Canvas(Modifier.size(44.dp)) {
                drawCircle(track, style = Stroke(5.dp.toPx()))
                if (total > 0) drawArc(tint, -90f, 360f * received / total, false, style = Stroke(5.dp.toPx(), cap = StrokeCap.Round))
            }
        }
        Spacer(Modifier.width(12.dp))
        Text(if (total == 0) "Looking for the code…" else "$received of $total parts", fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = LocalContentColor())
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
    DisposableEffect(Unit) { onDispose { executor.shutdown() } }
    AndroidView(factory = { c ->
        val view = PreviewView(c).apply { scaleType = PreviewView.ScaleType.FILL_CENTER }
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
