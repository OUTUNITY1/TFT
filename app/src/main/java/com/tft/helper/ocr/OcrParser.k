package com.tft.helper.ocr

import com.tft.helper.logic.ChampionInfo
import java.text.Normalizer

data class OcrStats(val gold: Int?, val level: Int?, val hp: Int?)

/**
 * Parse text OCR. Thuần Kotlin, không import android.*.
 * Bỏ dấu trước khi khớp nên "Vàng", "Vang", "Máu", "Mau" đều đọc được.
 */
object OcrParser {
    private val diacritics = Regex("\\p{M}+")
    private val nonAlnum = Regex("[^a-z0-9]")
    private val starSao = Regex("""([123])\s*(?:sao|★)""")

    private val goldPatterns = listOf(
        Regex("""(?:vang|gold)\s*[:.]?\s*(\d{1,3})"""),
        Regex("""(\d{1,3})\s*(?:vang|gold|g\b)"""),
    )
    private val levelPatterns = listOf(Regex("""(?:lv|level|cap)\s*[.:]?\s*(\d)\b"""))
    private val hpPatterns = listOf(Regex("""(?:hp|mau)\s*[:.]?\s*(\d{1,3})"""))

    /** Bỏ dấu + chữ thường, giữ khoảng trắng. */
    fun stripDiacritics(s: String): String =
        Normalizer.normalize(s, Normalizer.Form.NFD).replace(diacritics, "").lowercase()

    private fun normalizeName(s: String): String = stripDiacritics(s).replace(nonAlnum, "")

    /** Đọc Vàng / Lv / Máu. Giá trị ngoài khoảng hợp lệ -> null. */
    fun parseStats(text: String): OcrStats {
        val t = stripDiacritics(text)
        return OcrStats(
            gold = firstInt(t, goldPatterns)?.takeIf { it in 0..200 },
            level = firstInt(t, levelPatterns)?.takeIf { it in 1..9 },
            hp = firstInt(t, hpPatterns)?.takeIf { it in 0..100 },
        )
    }

    /** Tên tướng xuất hiện trong text. Bỏ tên dưới 3 ký tự để tránh khớp nhầm. */
    fun matchChampions(text: String, champs: List<ChampionInfo>): List<String> {
        val t = normalizeName(text)
        return champs
            .filter { val n = normalizeName(it.name); n.length >= 3 && t.contains(n) }
            .map { it.name }
    }

    /** Tướng trên board -> số sao (1..3). Mặc định 1 sao nếu không thấy ký hiệu. */
    fun parseBoard(text: String, champs: List<ChampionInfo>): Map<String, Int> {
        val out = mutableMapOf<String, Int>()
        for (line in text.lines()) {
            val names = matchChampions(line, champs)
            if (names.isEmpty()) continue
            val stars = starsIn(line)
            for (n in names) out[n] = maxOf(out[n] ?: 0, stars)
        }
        return out
    }

    fun starsIn(line: String): Int {
        val t = stripDiacritics(line)
        starSao.find(t)?.let { return it.groupValues[1].toInt() }
        val n = t.count { it == '★' || it == '*' }
        return if (n in 1..3) n else 1
    }

    private fun firstInt(text: String, patterns: List<Regex>): Int? =
        patterns.firstNotNullOfOrNull { p ->
            p.find(text)?.groupValues?.drop(1)?.firstOrNull { it.isNotEmpty() }?.toIntOrNull()
        }
}
