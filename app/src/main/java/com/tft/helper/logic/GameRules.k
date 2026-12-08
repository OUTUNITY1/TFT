package com.tft.helper.logic

/** Hằng số luật TFT Set 19. Thuần Kotlin, không import android.* */
object GameRules {
    const val ROLL_COST = 2
    const val GOLD_SAVE = 50      // giữ vàng lấy lãi
    const val GOLD_LOW = 20       // dưới mốc này không lên cấp
    const val HP_CRITICAL = 20    // Máu <= 20: giữ máu
    const val HP_SAFE_MAX = 50    // Máu 21..50: chơi an toàn
    const val MAX_LEVEL = 9

    /** Vàng cần để lên cấp: Lv 6 = 12, Lv 7 = 20, Lv 8 = 32, Lv 9 = 48. */
    val LEVEL_COST: Map<Int, Int> = mapOf(6 to 12, 7 to 20, 8 to 32, 9 to 48)
}
