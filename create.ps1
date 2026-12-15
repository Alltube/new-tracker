$root = "D:\new tracker"
Set-Location $root

$dirs = @(
  "app\src\main\java\com\iceanalyzer\data",
  "app\src\main\java\com\iceanalyzer\engine",
  "app\src\main\java\com\iceanalyzer\ocr",
  "app\src\main\java\com\iceanalyzer\ui",
  "app\src\main\res\values",
  ".github\workflows"
)
foreach ($d in $dirs) { New-Item -ItemType Directory -Force -Path (Join-Path $root $d) | Out-Null }

function W($p,$c){ [IO.File]::WriteAllText((Join-Path $root $p),$c,[Text.UTF8Encoding]::new($false)) }

W "settings.gradle.kts" @'
pluginManagement {
    repositories { google(); mavenCentral(); gradlePluginPortal() }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories { google(); mavenCentral() }
}
rootProject.name = "IceFishingAnalyzer"
include(":app")
'@

W "build.gradle.kts" @'
plugins {
    id("com.android.application") version "8.2.2" apply false
    id("org.jetbrains.kotlin.android") version "1.9.22" apply false
    id("com.google.devtools.ksp") version "1.9.22-1.0.17" apply false
}
'@

W "gradle.properties" @'
org.gradle.jvmargs=-Xmx2048m
android.useAndroidX=true
kotlin.code.style=official
android.nonTransitiveRClass=true
'@

W ".gitignore" @'
*.iml
.gradle/
local.properties
.idea/
build/
*.apk
'@

W "app\build.gradle.kts" @'
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("com.google.devtools.ksp")
}
android {
    namespace = "com.iceanalyzer"
    compileSdk = 34
    defaultConfig {
        applicationId = "com.iceanalyzer"
        minSdk = 24
        targetSdk = 34
        versionCode = 1
        versionName = "1.0"
    }
    buildTypes {
        release {
            isMinifyEnabled = false
            signingConfig = signingConfigs.getByName("debug")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    buildFeatures { compose = true }
    composeOptions { kotlinCompilerExtensionVersion = "1.5.8" }
}
dependencies {
    implementation("androidx.core:core-ktx:1.12.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.7.0")
    implementation("androidx.activity:activity-compose:1.8.2")
    implementation(platform("androidx.compose:compose-bom:2024.02.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-graphics")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.7.0")
    implementation("androidx.room:room-runtime:2.6.1")
    implementation("androidx.room:room-ktx:2.6.1")
    ksp("androidx.room:room-compiler:2.6.1")
}
'@

W "app\src\main\AndroidManifest.xml" @'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PROJECTION"/>
    <application
        android:allowBackup="true"
        android:label="Ice Fishing Analyzer"
        android:theme="@style/Theme.Material3.Dark.NoActionBar">
        <activity android:name=".MainActivity" android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity>
        <service android:name=".ocr.ScreenCaptureService"
            android:foregroundServiceType="mediaProjection"
            android:exported="false"/>
    </application>
</manifest>
'@

W "app\src\main\java\com\iceanalyzer\data\OutcomeEntity.kt" @'
package com.iceanalyzer.data
import androidx.room.Entity
import androidx.room.PrimaryKey

enum class LeafColor(val label: String, val hex: Long) {
    RED("Red", 0xFFE53935),
    BLUE("Blue", 0xFF1E88E5),
    GREEN("Green", 0xFF43A047),
    YELLOW("Yellow", 0xFFFDD835),
    PURPLE("Purple", 0xFF8E24AA)
}

@Entity(tableName = "outcomes")
data class OutcomeEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val color: LeafColor,
    val timestamp: Long = System.currentTimeMillis()
)
'@

W "app\src\main\java\com\iceanalyzer\data\OutcomeDao.kt" @'
package com.iceanalyzer.data
import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import kotlinx.coroutines.flow.Flow

@Dao
interface OutcomeDao {
    @Insert suspend fun insert(o: OutcomeEntity)
    @Query("SELECT * FROM outcomes ORDER BY id ASC") fun all(): Flow<List<OutcomeEntity>>
    @Query("DELETE FROM outcomes") suspend fun clear()
    @Query("DELETE FROM outcomes WHERE id = (SELECT id FROM outcomes ORDER BY id DESC LIMIT 1)")
    suspend fun deleteLast()
}
'@

W "app\src\main\java\com\iceanalyzer\data\AppDatabase.kt" @'
package com.iceanalyzer.data
import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase

@Database(entities = [OutcomeEntity::class], version = 1, exportSchema = false)
abstract class AppDatabase : RoomDatabase() {
    abstract fun outcomeDao(): OutcomeDao
    companion object {
        @Volatile private var INSTANCE: AppDatabase? = null
        fun get(context: Context): AppDatabase =
            INSTANCE ?: synchronized(this) {
                INSTANCE ?: Room.databaseBuilder(
                    context.applicationContext,
                    AppDatabase::class.java, "ice.db"
                ).build().also { INSTANCE = it }
            }
    }
}
'@

W "app\src\main\java\com\iceanalyzer\engine\StatisticalAnalyzer.kt" @'
package com.iceanalyzer.engine
import com.iceanalyzer.data.LeafColor
import kotlin.math.ln
import kotlin.math.pow

class StatisticalAnalyzer {
    fun frequency(list: List<LeafColor>): Map<LeafColor, Double> {
        if (list.isEmpty()) return LeafColor.values().associateWith { 0.2 }
        val n = list.size.toDouble()
        return LeafColor.values().associateWith { c -> list.count { it == c } / n }
    }
    fun chiSquare(list: List<LeafColor>): Double {
        if (list.isEmpty()) return 0.0
        val expected = list.size / 5.0
        return LeafColor.values().sumOf { c ->
            val observed = list.count { it == c }.toDouble()
            (observed - expected).pow(2) / expected
        }
    }
    fun entropy(list: List<LeafColor>): Double {
        val freq = frequency(list).values.filter { it > 0 }
        return -freq.sumOf { it * (ln(it) / ln(2.0)) }
    }
    fun currentStreak(list: List<LeafColor>): Pair<LeafColor, Int> {
        if (list.isEmpty()) return LeafColor.RED to 0
        val last = list.last()
        var count = 0
        for (i in list.indices.reversed()) {
            if (list[i] == last) count++ else break
        }
        return last to count
    }
}
'@

W "app\src\main\java\com\iceanalyzer\engine\MarkovEngine.kt" @'
package com.iceanalyzer.engine
import com.iceanalyzer.data.LeafColor

class MarkovEngine(private val order: Int = 2) {
    private var matrix: Map<String, DoubleArray> = emptyMap()
    fun train(history: List<LeafColor>) {
        if (history.size <= order) { matrix = emptyMap(); return }
        val counts = mutableMapOf<String, IntArray>()
        for (i in order until history.size) {
            val state = stateKey(history, i)
            val next = history[i].ordinal
            counts.getOrPut(state) { IntArray(5) }[next]++
        }
        matrix = counts.mapValues { (_, arr) ->
            val total = arr.sum().toDouble().coerceAtLeast(1.0)
            DoubleArray(5) { arr[it] / total }
        }
    }
    fun predict(history: List<LeafColor>): DoubleArray {
        if (history.size < order) return DoubleArray(5) { 0.2 }
        val state = stateKey(history, history.size)
        return matrix[state] ?: DoubleArray(5) { 0.2 }
    }
    private fun stateKey(history: List<LeafColor>, index: Int): String =
        (index - order until index).joinToString("") { history[it].ordinal.toString() }
}
'@

W "app\src\main\java\com\iceanalyzer\engine\EnsemblePredictor.kt" @'
package com.iceanalyzer.engine
import com.iceanalyzer.data.LeafColor

data class PredictionResult(
    val probabilities: DoubleArray,
    val topPick: LeafColor,
    val confidence: Double
)

class EnsemblePredictor {
    private val markov = MarkovEngine(2)
    private val stats = StatisticalAnalyzer()
    fun predict(history: List<LeafColor>): PredictionResult {
        markov.train(history)
        val m = markov.predict(history)
        val recent = stats.frequency(history.takeLast(20))
        val r = DoubleArray(5) { recent[LeafColor.values()[it]] ?: 0.2 }
        val combined = DoubleArray(5) { 0.65 * m[it] + 0.35 * r[it] }
        val sum = combined.sum().coerceAtLeast(1e-9)
        val norm = DoubleArray(5) { combined[it] / sum }
        val topIdx = norm.indices.maxByOrNull { norm[it] } ?: 0
        return PredictionResult(norm, LeafColor.values()[topIdx], norm[topIdx])
    }
}
'@

W "app\src\main\java\com\iceanalyzer\ocr\ColorDetector.kt" @'
package com.iceanalyzer.ocr
import android.graphics.Bitmap
import android.graphics.Color
import com.iceanalyzer.data.LeafColor
import kotlin.math.abs

class ColorDetector {
    fun detect(bitmap: Bitmap, regionFraction: Float = 0.2f): LeafColor? {
        val w = bitmap.width; val h = bitmap.height
        val startX = (w * (0.5f - regionFraction / 2)).toInt().coerceAtLeast(0)
        val startY = (h * (0.5f - regionFraction / 2)).toInt().coerceAtLeast(0)
        val endX = (w * (0.5f + regionFraction / 2)).toInt().coerceAtMost(w)
        val endY = (h * (0.5f + regionFraction / 2)).toInt().coerceAtMost(h)
        val counts = IntArray(LeafColor.values().size)
        for (y in startY until endY step 4) {
            for (x in startX until endX step 4) {
                val pixel = bitmap.getPixel(x, y)
                val nearest = nearestLeafColor(pixel)
                if (nearest != null) counts[nearest.ordinal]++
            }
        }
        val maxIdx = counts.indices.maxByOrNull { counts[it] } ?: return null
        val total = counts.sum()
        if (total == 0) return null
        val confidence = counts[maxIdx].toFloat() / total
        return if (confidence >= 0.35f) LeafColor.values()[maxIdx] else null
    }
    private fun nearestLeafColor(pixel: Int): LeafColor? {
        val r = Color.red(pixel); val g = Color.green(pixel); val b = Color.blue(pixel)
        if (r + g + b < 120 || r + g + b > 720) return null
        var best: LeafColor? = null
        var bestDist = Float.MAX_VALUE
        LeafColor.values().forEach { c ->
            val cr = ((c.hex shr 16) and 0xFF).toInt()
            val cg = ((c.hex shr 8) and 0xFF).toInt()
            val cb = (c.hex and 0xFF).toInt()
            val dist = abs(r - cr) + abs(g - cg) + abs(b - cb)
            if (dist < bestDist && dist < 150) { bestDist = dist.toFloat(); best = c }
        }
        return best
    }
}
'@

W "app\src\main\java\com\iceanalyzer\ocr\ScreenCaptureService.kt" @'
package com.iceanalyzer.ocr
import android.app.*
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.IBinder
import android.util.DisplayMetrics
import android.view.WindowManager
import androidx.core.app.NotificationCompat
import com.iceanalyzer.data.LeafColor

class ScreenCaptureService : Service() {
    companion object {
        const val CHANNEL_ID = "screen_capture"
        const val NOTIF_ID = 1001
        const val EXTRA_RESULT_CODE = "result_code"
        const val EXTRA_RESULT_DATA = "result_data"
        const val EXTRA_INTERVAL_MS = "interval_ms"
        var onColorDetected: ((LeafColor) -> Unit)? = null
        var running: Boolean = false
            private set
    }
    private var mediaProjection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var imageReader: ImageReader? = null
    private val detector = ColorDetector()
    private var lastColor: LeafColor? = null
    private var intervalMs = 1500L
    override fun onBind(intent: Intent?): IBinder? = null
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val resultCode = intent?.getIntExtra(EXTRA_RESULT_CODE, 0) ?: return START_NOT_STICKY
        val resultData: Intent? = if (Build.VERSION.SDK_INT >= 33)
            intent.getParcelableExtra(EXTRA_RESULT_DATA, Intent::class.java)
        else @Suppress("DEPRECATION") intent.getParcelableExtra(EXTRA_RESULT_DATA)
        if (resultData == null) return START_NOT_STICKY
        intervalMs = intent.getLongExtra(EXTRA_INTERVAL_MS, 1500L)
        startForeground(NOTIF_ID, buildNotification())
        startCapture(resultCode, resultData)
        running = true
        return START_STICKY
    }
    private fun startCapture(resultCode: Int, resultData: Intent) {
        val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        mediaProjection = mpm.getMediaProjection(resultCode, resultData)
        val metrics = DisplayMetrics()
        val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        @Suppress("DEPRECATION") wm.defaultDisplay.getMetrics(metrics)
        imageReader = ImageReader.newInstance(metrics.widthPixels, metrics.heightPixels, PixelFormat.RGBA_8888, 2)
        virtualDisplay = mediaProjection?.createVirtualDisplay(
            "IceCapture", metrics.widthPixels, metrics.heightPixels, metrics.densityDpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, imageReader?.surface, null, null
        )
        val handler = android.os.Handler(android.os.Looper.getMainLooper())
        val runnable = object : Runnable {
            override fun run() {
                captureFrame()
                if (running) handler.postDelayed(this, intervalMs)
            }
        }
        handler.post(runnable)
    }
    private fun captureFrame() {
        val image = imageReader?.acquireLatestImage() ?: return
        try {
            val plane = image.planes[0]
            val buffer = plane.buffer
            val pixelStride = plane.pixelStride
            val rowStride = plane.rowStride
            val rowPadding = rowStride - pixelStride * image.width
            val bmpWidth = image.width + rowPadding / pixelStride
            val bitmap = Bitmap.createBitmap(bmpWidth, image.height, Bitmap.Config.ARGB_8888)
            bitmap.copyPixelsFromBuffer(buffer)
            val color = detector.detect(bitmap)
            if (color != null && color != lastColor) {
                lastColor = color
                onColorDetected?.invoke(color)
            }
            bitmap.recycle()
        } finally { image.close() }
    }
    private fun buildNotification(): Notification {
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Screen Capture", NotificationManager.IMPORTANCE_LOW)
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Ice Fishing Analyzer")
            .setContentText("Screen capture चालु छ...")
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setOngoing(true)
            .build()
    }
    override fun onDestroy() {
        running = false
        virtualDisplay?.release()
        mediaProjection?.stop()
        imageReader?.close()
        super.onDestroy()
    }
}
'@

W "app\src\main\java\com\iceanalyzer\ui\AnalyzerViewModel.kt" @'
package com.iceanalyzer.ui
import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.iceanalyzer.data.*
import com.iceanalyzer.engine.*
import kotlinx.coroutines.flow.*
import kotlinx.coroutines.launch

data class AnalyzerState(
    val history: List<LeafColor> = emptyList(),
    val prediction: PredictionResult? = null,
    val entropy: Double = 0.0,
    val chiSquare: Double = 0.0,
    val streak: Pair<LeafColor, Int> = LeafColor.RED to 0
)

class AnalyzerViewModel(app: Application) : AndroidViewModel(app) {
    private val dao = AppDatabase.get(app).outcomeDao()
    private val predictor = EnsemblePredictor()
    private val stats = StatisticalAnalyzer()
    private val _state = MutableStateFlow(AnalyzerState())
    val state: StateFlow<AnalyzerState> = _state.asStateFlow()

    init {
        viewModelScope.launch {
            dao.all().collect { rows -> recompute(rows.map { it.color }) }
        }
    }
    private fun recompute(history: List<LeafColor>) {
        val pred = if (history.size >= 3) predictor.predict(history) else null
        _state.value = AnalyzerState(
            history = history,
            prediction = pred,
            entropy = stats.entropy(history.takeLast(50)),
            chiSquare = stats.chiSquare(history.takeLast(50)),
            streak = stats.currentStreak(history)
        )
    }
    fun add(c: LeafColor) = viewModelScope.launch { dao.insert(OutcomeEntity(color = c)) }
    fun undo() = viewModelScope.launch { dao.deleteLast() }
    fun clearAll() = viewModelScope.launch { dao.clear() }
}
'@

W "app\src\main\java\com\iceanalyzer\MainActivity.kt" @'
package com.iceanalyzer
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.os.Bundle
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
    Column(Modifier.fillMaxSize().padding(16.dp)) {
        Text("Ice Fishing Analyzer", color = Color.White, fontSize = 22.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(12.dp))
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
            OutlinedButton(onClick = { vm.undo() }, modifier = Modifier.weight(1f)) { Text("Undo", color = Color(0xFFFFB74D), fontSize = 12.sp) }
            OutlinedButton(onClick = { vm.clearAll() }, modifier = Modifier.weight(1f)) { Text("Clear", color = Color(0xFFFF6B6B), fontSize = 12.sp) }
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
'@

W "app\src\main\res\values\strings.xml" @'
<resources><string name="app_name">Ice Fishing Analyzer</string></resources>
'@

W "app\src\main\res\values\themes.xml" @'
<resources>
    <style name="Theme.Material3.Dark.NoActionBar" parent="android:Theme.Material.NoActionBar">
        <item name="android:windowBackground">@android:color/black</item>
    </style>
</resources>
'@

W ".github\workflows\build.yml" @'
name: Build APK
on:
  push:
    branches: [ main ]
  workflow_dispatch:
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'
      - uses: gradle/gradle-build-action@v3
      - name: Build APK
        run: gradle assembleDebug
      - uses: actions/upload-artifact@v4
        with:
          name: IceFishingAnalyzer-APK
          path: app/build/outputs/apk/debug/app-debug.apk
'@

Write-Host "PROJECT READY: $root" -ForegroundColor Green