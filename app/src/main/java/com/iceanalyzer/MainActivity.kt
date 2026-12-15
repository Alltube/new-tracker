package com.iceanalyzer
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.media.projection.MediaProjectionManager
import android.os.Bundle
import android.os.VibrationEffect
import android.os.Vibrator
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import com.iceanalyzer.data.LeafColor
import com.iceanalyzer.ocr.ScreenCaptureService
import com.iceanalyzer.ui.AnalyzerViewModel

class MainActivity : ComponentActivity() {
    private val vm: AnalyzerViewModel by viewModels()
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                Surface(Modifier.fillMaxSize(), color = Color(0xFF0E1116)) {
                    AnalyzerScreen(vm)
                }
            }
        }
    }
}

@Composable
fun AnalyzerScreen(vm: AnalyzerViewModel) {
    val state by vm.state.collectAsState()
    val context = LocalContext.current

    LaunchedEffect(state.signal?.timestamp) {
        val sig = state.signal
        if (sig != null) {
            try {
                val vibrator = context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                vibrator.vibrate(VibrationEffect.createOneShot(500, VibrationEffect.DEFAULT_AMPLITUDE))
                RingtoneManager.getRingtone(
                    context,
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                ).play()
            } catch (_: Exception) {}
        }
    }

    Column(Modifier.fillMaxSize().padding(16.dp)) {
        Text("Ice Fishing Analyzer", color = Color.White, fontSize = 22.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(8.dp))

        val sig = state.signal
        if (sig != null) {
            Card(Modifier.fillMaxWidth().padding(vertical = 6.dp),
                colors = CardDefaults.cardColors(containerColor = Color(0xFFB71C1C))) {
                Text(sig.message, color = Color.White, fontWeight = FontWeight.Bold,
                    fontSize = 16.sp, modifier = Modifier.padding(12.dp))
            }
        }

        Spacer(Modifier.height(6.dp))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            LeafColor.values().forEach { c ->
                Button(onClick = { vm.add(c) }, modifier = Modifier.weight(1f).height(56.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = Color(c.hex)),
                    shape = RoundedCornerShape(12.dp), contentPadding = PaddingValues(0.dp)) {
                    Text(c.label.take(1), color = Color.White, fontWeight = FontWeight.Bold, fontSize = 18.sp)
                }
            }
        }
        Spacer(Modifier.height(8.dp))
        OcrToggleRow(vm, context)
        Spacer(Modifier.height(8.dp))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            OutlinedButton(onClick = { vm.undo() }, modifier = Modifier.weight(1f)) {
                Text("Undo", color = Color(0xFFFFB74D), fontSize = 12.sp)
            }
            OutlinedButton(onClick = { vm.clearAll() }, modifier = Modifier.weight(1f)) {
                Text("Clear", color = Color(0xFFFF6B6B), fontSize = 12.sp)
            }
        }
        Spacer(Modifier.height(10.dp))
        Text("History (${state.history.size})", color = Color(0xFF9AA4B2), fontSize = 12.sp)
        LazyRow(Modifier.fillMaxWidth().padding(vertical = 6.dp),
            horizontalArrangement = Arrangement.spacedBy(4.dp), reverseLayout = true) {
            items(state.history.takeLast(40)) { c ->
                Box(Modifier.size(22.dp).clip(CircleShape).background(Color(c.hex)))
            }
        }
        Spacer(Modifier.height(10.dp))
        Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color(0xFF1A1F27))) {
            Column(Modifier.padding(14.dp)) {
                Text("Next Prediction", color = Color(0xFF9AA4B2), fontSize = 12.sp)
                Spacer(Modifier.height(6.dp))
                val p = state.prediction
                if (p == null) Text("Need more data (min 3 outcomes)", color = Color.White)
                else {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(34.dp).clip(CircleShape).background(Color(p.topPick.hex)))
                        Spacer(Modifier.width(10.dp))
                        Column {
                            Text(p.topPick.label, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 18.sp)
                            Text("Confidence: ${"%.1f".format(p.confidence * 100)}%", color = Color(0xFF9AA4B2), fontSize = 12.sp)
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                    LeafColor.values().forEachIndexed { i, c ->
                        val prob = p.probabilities[i]
                        Row(Modifier.fillMaxWidth().padding(vertical = 2.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text(c.label.take(3), color = Color.White, fontSize = 11.sp, modifier = Modifier.width(42.dp))
                            Box(Modifier.weight(1f).height(14.dp).clip(RoundedCornerShape(7.dp)).background(Color(0xFF2A303A))) {
                                Box(Modifier.fillMaxWidth(prob.toFloat()).height(14.dp).clip(RoundedCornerShape(7.dp)).background(Color(c.hex)))
                            }
                            Text("${"%.0f".format(prob * 100)}%", color = Color.White, fontSize = 11.sp, modifier = Modifier.width(44.dp).padding(start = 6.dp))
                        }
                    }
                }
            }
        }
        Spacer(Modifier.height(10.dp))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            StatBox("Entropy", "%.2f".format(state.entropy), Modifier.weight(1f))
            StatBox("Chi2", "%.1f".format(state.chiSquare), Modifier.weight(1f))
            StatBox("Streak", "${state.streak.first.label.take(1)}x${state.streak.second}", Modifier.weight(1f))
        }
        Spacer(Modifier.weight(1f))
        Text("Statistical analysis only. Not a guarantee.", color = Color(0xFF7A8595), fontSize = 10.sp)
    }
}

@Composable
fun OcrToggleRow(vm: AnalyzerViewModel, context: Context) {
    var capturing by remember { mutableStateOf(ScreenCaptureService.running) }
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        if (result.resultCode == android.app.Activity.RESULT_OK && result.data != null) {
            val intent = Intent(context, ScreenCaptureService::class.java).apply {
                putExtra(ScreenCaptureService.EXTRA_RESULT_CODE, result.resultCode)
                putExtra(ScreenCaptureService.EXTRA_RESULT_DATA, result.data)
                putExtra(ScreenCaptureService.EXTRA_INTERVAL_MS, 1500L)
            }
            ContextCompat.startForegroundService(context, intent)
            capturing = true
        }
    }
    DisposableEffect(Unit) {
        ScreenCaptureService.onColorDetected = { color -> vm.add(color) }
        onDispose { ScreenCaptureService.onColorDetected = null }
    }
    Button(onClick = {
        if (capturing) { context.stopService(Intent(context, ScreenCaptureService::class.java)); capturing = false }
        else {
            val mpm = context.getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            launcher.launch(mpm.createScreenCaptureIntent())
        }
    }, modifier = Modifier.fillMaxWidth(),
        colors = ButtonDefaults.buttonColors(containerColor = if (capturing) Color(0xFFE53935) else Color(0xFF2E7D32))
    ) { Text(if (capturing) "Stop Auto Capture" else "Start Auto Capture") }
}

@Composable
fun StatBox(label: String, value: String, modifier: Modifier = Modifier) {
    Card(modifier, colors = CardDefaults.cardColors(containerColor = Color(0xFF1A1F27))) {
        Column(Modifier.padding(10.dp)) {
            Text(label, color = Color(0xFF9AA4B2), fontSize = 10.sp)
            Text(value, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp)
        }
    }
}