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
    val streak: Pair<LeafColor, Int> = LeafColor.RED to 0,
    val signal: Signal? = null
)

class AnalyzerViewModel(app: Application) : AndroidViewModel(app) {
    private val dao = AppDatabase.get(app).outcomeDao()
    private val predictor = EnsemblePredictor()
    private val stats = StatisticalAnalyzer()
    private val signalDetector = SignalDetector()
    private val _state = MutableStateFlow(AnalyzerState())
    val state: StateFlow<AnalyzerState> = _state.asStateFlow()

    init {
        viewModelScope.launch {
            dao.all().collect { rows -> recompute(rows.map { it.color }) }
        }
    }
    private fun recompute(history: List<LeafColor>) {
        val pred = if (history.size >= 3) predictor.predict(history) else null
        val last = history.lastOrNull()
        _state.value = AnalyzerState(
            history = history,
            prediction = pred,
            entropy = stats.entropy(history.takeLast(50)),
            chiSquare = stats.chiSquare(history.takeLast(50)),
            streak = stats.currentStreak(history),
            signal = signalDetector.detect(last, history)
        )
    }
    fun add(c: LeafColor) = viewModelScope.launch { dao.insert(OutcomeEntity(color = c)) }
    fun undo() = viewModelScope.launch { dao.deleteLast() }
    fun clearAll() = viewModelScope.launch { dao.clear() }
}