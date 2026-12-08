package com.tft.helper.logic

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Dữ liệu giả để test logic. KHÔNG phải dữ liệu Set 19 thật. */
class DecisionEngineTest {

    private val champs = listOf(
        ChampionInfo("A1", 2, listOf("Hệ X")),
        ChampionInfo("A2", 2, listOf("Hệ X")),
        ChampionInfo("A3", 3, listOf("Hệ Y")),
        ChampionInfo("A4", 4, listOf("Hệ Y")),
        ChampionInfo("A5", 5, listOf("Hệ Z")),
        ChampionInfo("A6", 1, listOf("Hệ Z")),
        ChampionInfo("A7", 3, listOf("Hệ Z")),
        ChampionInfo("A8", 4, listOf("Hệ X")),
    )
    private val traits = listOf(
        TraitInfo("Hệ X", listOf(2, 4, 6)),
        TraitInfo("Hệ Y", listOf(2, 4)),
        TraitInfo("Hệ Z", listOf(2, 4)),
    )
    private val comp = CompInfo(
        name = "Bài Test",
        tier = "S",
        champions = listOf("A1", "A2", "A3", "A4", "A5", "A6", "A7", "A8"),
        carryChampion = "A1",
        reroll = true,
        level = 7,
    )
    private val engine = DecisionEngine(champs, traits, listOf(comp))
    private val threeOwned = mapOf("A1" to 1, "A2" to 1, "A3" to 1)

    @Test
    fun mau15_giuMau_khongLenCap() {
        val a = engine.decide(Snapshot(gold = 30, level = 7, hp = 15, shop = emptySet(), copies = threeOwned))
        assertTrue(a.upgrade.startsWith("ROLL GIỮ MÁU"))
        assertFalse(a.upgrade.contains("LÊN CẤP"))
    }

    @Test
    fun mau35_co50Vang_giuVang_khongRoll() {
        val a = engine.decide(Snapshot(gold = 50, level = 7, hp = 35, shop = emptySet(), copies = threeOwned))
        assertEquals("GIỮ 50 vàng lấy lãi, không ROLL", a.upgrade)
    }

    @Test
    fun mau60_co25Vang_lenCap7() {
        val a = engine.decide(Snapshot(gold = 25, level = 6, hp = 60, shop = emptySet(), copies = threeOwned))
        assertEquals("NÊN LÊN CẤP 7 - Có 25 vàng", a.upgrade)
    }

    @Test
    fun thieu1Con_lenCap2Sao_goiYRoll() {
        // A1 đang có 2 bản 1 sao -> thiếu 1 con để lên 2 sao
        val copies = mapOf("A1" to 2, "A2" to 1, "A3" to 1)
        val a = engine.decide(Snapshot(gold = 10, level = 7, hp = 35, shop = emptySet(), copies = copies))
        assertEquals("ROLL Lv 7 - Thiếu 1 con lên 2 sao, ROLL 2 vàng", a.upgrade)
    }

    @Test
    fun bestComp_tachDaCo_vaConThieu() {
        val a = engine.decide(Snapshot(gold = 30, level = 7, hp = 35, shop = emptySet(), copies = threeOwned))
        assertEquals("Bài Test", a.bestComp)
        assertEquals(3, a.bestHave)
        assertEquals(8, a.bestTotal)
        assertEquals(listOf("A4", "A5", "A6", "A7", "A8"), a.bestMissing)
    }

    @Test
    fun khongDuDuLieu_baoChupThem() {
        val a = engine.decide(Snapshot(gold = 30, level = 7, hp = 35, shop = emptySet(), copies = mapOf("A1" to 1)))
        assertEquals("Chưa đủ dữ kiện, hãy chụp thêm 1 lần nữa", a.message)
    }

    @Test
    fun khongCoComp_baoChuaCoDuLieu() {
        val empty = DecisionEngine(champs, traits, emptyList())
        val a = empty.decide(Snapshot(gold = 30, level = 7, hp = 35, shop = emptySet(), copies = threeOwned))
        assertEquals("Chưa có dữ liệu đội hình Set 19", a.message)
    }
}
