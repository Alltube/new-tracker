package com.iceanalyzer.engine

import com.iceanalyzer.data.LeafColor

data class Signal(
    val type: String,
    val color: LeafColor,
    val message: String,
    val timestamp: Long = System.currentTimeMillis()
)

class SignalDetector {
    fun detect(last: LeafColor?, history: List<LeafColor>): Signal? {
        if (last == null) return null
        val streak = history.takeLastWhile { it == last }.size

        return when {
            last == LeafColor.RED && streak >= 3 ->
                Signal("HUGE_RED", last, "Huge Red Signal! (${streak}x streak)")
            last == LeafColor.YELLOW && streak >= 2 ->
                Signal("BIG_ORANGE", last, "Big Orange Signal!")
            last == LeafColor.BLUE && streak >= 2 ->
                Signal("LIL_BLUE", last, "Lil Blue Signal!")
            else -> null
        }
    }
}