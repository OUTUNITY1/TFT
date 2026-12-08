package com.tft.helper.ocr

import com.tft.helper.logic.ChampionInfo
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** Test phần parse thuần của OCR (OcrParser). Chạy trên JVM, không cần emulator. */
class MlKitHelperTest {

    private val champs = listOf(
        ChampionInfo("Alpha", 1, listOf("Hệ X")),
        ChampionInfo("Bravo", 2, listOf("Hệ Y")),
        ChampionInfo("Charlie", 3, listOf("Hệ Z")),
        ChampionInfo("Ax", 1, listOf("Hệ X")), // quá ngắn, phải bị bỏ qua
    )

    @Test
    fun parseStats_vangCoDau_lv7_mau35() {
        val s = OcrParser.parseStats("Vàng 42 Lv7 Máu 35")
        assertEquals(OcrStats(42, 7, 35), s)
    }

    @Test
    fun parseStats_gold_LvCoKhoangTrang_HPCoDauHaiCham() {
        val s = OcrParser.parseStats("42 Gold LV 6 HP: 15")
        assertEquals(OcrStats(42, 6, 15), s)
    }

    @Test
    fun parseStats_noDiacritics_vangColon() {
        val s = OcrParser.parseStats("Vang: 30 LV7 Mau 60")
        assertEquals(OcrStats(30, 7, 60), s)
    }

    @Test
    fun parseStats_giaTriNgoaiKhoang_tra_null() {
        val s = OcrParser.parseStats("Lv12 Mau 150")
        assertNull(s.level)
        assertNull(s.hp)
    }

    @Test
    fun starsIn_2Sao_3Sao_macDinh1() {
        assertEquals(2, OcrParser.starsIn("Alpha 2 sao"))
        assertEquals(3, OcrParser.starsIn("Bravo ★★★"))
        assertEquals(1, OcrParser.starsIn("Charlie"))
    }

    @Test
    fun parseBoard_dongCoSao() {
        val map = OcrParser.parseBoard("Alpha 2 sao\nBravo ★★★\nCharlie", champs)
        assertEquals(mapOf("Alpha" to 2, "Bravo" to 3, "Charlie" to 1), map)
    }

    @Test
    fun matchChampions_khongPhanBiethoaThuong_boQuaTenNgan() {
        val found = OcrParser.matchChampions("ALPHA và bravo", champs)
        assertEquals(listOf("Alpha", "Bravo"), found)
        assertEquals(emptyList<String>(), OcrParser.matchChampions("Ax", champs))
    }
}
