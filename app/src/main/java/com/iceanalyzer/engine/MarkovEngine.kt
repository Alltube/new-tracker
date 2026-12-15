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