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