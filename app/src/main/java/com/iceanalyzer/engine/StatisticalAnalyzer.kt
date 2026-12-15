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