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