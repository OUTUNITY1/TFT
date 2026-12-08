package com.tft.helper.logic

/** Dữ liệu truyền vào qua constructor, không đọc file, không singleton -> test được bằng JVM. */
data class ChampionInfo(
    val name: String,
    val cost: Int,
    val traits: List<String>,
    val items: List<String> = emptyList(),
)

data class TraitInfo(val name: String, val breakpoints: List<Int>)

data class CompInfo(
    val name: String,
    val tier: String,
    val champions: List<String>,
    val carryChampion: String?,
    val reroll: Boolean,
    val level: Int,
)

/** copies = số bản mỗi tướng đang có (1 sao = 1, 2 sao = 3, 3 sao = 9). */
data class Snapshot(
    val gold: Int,
    val level: Int,
    val hp: Int,
    val shop: Set<String>,
    val copies: Map<String, Int>,
)

data class Advice(
    val buy: String,
    val buyOk: Boolean,
    val sell: String,
    val upgrade: String,
    val bestComp: String?,
    val bestTier: String?,
    val bestHave: Int,
    val bestTotal: Int,
    val bestMissing: List<String>,
    val message: String?,
)

class DecisionEngine(
    champions: List<ChampionInfo>,
    traits: List<TraitInfo>,
    private val comps: List<CompInfo>,
) {
    private val champByName = champions.associateBy { it.name }
    private val traitByName = traits.associateBy { it.name }
    private val inAnyComp: Set<String> = comps.flatMap { it.champions }.toSet()

    fun decide(s: Snapshot): Advice {
        if (comps.isEmpty()) return notEnough("Chưa có dữ liệu đội hình Set 19")
        val best = comps.maxByOrNull { score(it, s) } ?: return notEnough()
        val have = best.champions.count { owned(s, it) }
        if (have < MIN_MATCH) return notEnough()

        val pick = pickBuy(best, s)
        return Advice(
            buy = pick?.let { "${it.champion} - ${it.cost} vàng - ${it.reason}" } ?: "KHÔNG MUA",
            buyOk = pick != null,
            sell = pickSell(best, s) ?: "KHÔNG BÁN",
            upgrade = upgrade(s, best),
            bestComp = best.name,
            bestTier = best.tier,
            bestHave = have,
            bestTotal = best.champions.size,
            bestMissing = best.champions.filterNot { owned(s, it) },
            message = null,
        )
    }

    private fun owned(s: Snapshot, name: String): Boolean = (s.copies[name] ?: 0) > 0

    /** +2 shop, +5 nếu mua giúp hệ lên mốc, +3 board, -3 tướng không thuộc đội hình nào. */
    private fun score(comp: CompInfo, s: Snapshot): Int {
        var pts = 0
        for (n in comp.champions) {
            if (n in s.shop) {
                pts += PTS_SHOP
                champByName[n]?.let { if (breakpointGain(it, s) != null) pts += PTS_BREAKPOINT }
            }
            if (owned(s, n)) pts += PTS_BOARD
        }
        // Trừ đều cho mọi bài nên không đổi thứ hạng, giữ đúng công thức yêu cầu
        val outside = s.copies.keys.count { it !in inAnyComp }
        return pts + PTS_NOT_IN_COMP * outside
    }

    /** Mua tướng này có đẩy hệ lên mốc kế tiếp không? Trả về "Hệ lên X" hoặc null. */
    private fun breakpointGain(c: ChampionInfo, s: Snapshot): String? {
        for (t in c.traits) {
            val bps = traitByName[t]?.breakpoints ?: continue
            val cur = s.copies.keys.count { champByName[it]?.traits?.contains(t) == true }
            if (cur + 1 in bps) return "$t lên ${cur + 1}"
        }
        return null
    }

    private data class BuyPick(val champion: String, val cost: Int, val reason: String)

    private fun pickBuy(best: CompInfo, s: Snapshot): BuyPick? {
        val picks = best.champions.mapNotNull { n ->
            if (n !in s.shop) return@mapNotNull null
            val c = champByName[n] ?: return@mapNotNull null
            if (c.cost > s.gold) return@mapNotNull null
            val gain = breakpointGain(c, s)
            // Tướng 1 vàng chỉ mạnh đầu game: từ Lv 7 không mua trừ khi giúp mốc
            if (s.level >= 7 && c.cost == 1 && gain == null) return@mapNotNull null
            val reason = when {
                gain != null -> "Giúp $gain"
                best.carryChampion == n -> "Carry của bài mạnh nhất"
                else -> return@mapNotNull null
            }
            BuyPick(n, c.cost, reason)
        }
        return picks.minByOrNull { (if (it.reason.startsWith("Giúp")) 0 else 100) + it.cost }
    }

    private fun pickSell(best: CompInfo, s: Snapshot): String? {
        if (s.copies.size < SELL_BENCH_THRESHOLD) return null
        val target = s.copies.keys
            .filter { it !in best.champions }
            .minByOrNull { champByName[it]?.cost ?: 99 } ?: return null
        return "$target ${starLabel(s.copies[target] ?: 1)} - Không thuộc bài mạnh nhất, bán lấy vàng để Roll"
    }

    private fun starLabel(copies: Int): String = when {
        copies >= 9 -> "3 sao"
        copies >= 3 -> "2 sao"
        else -> "1 sao"
    }

    /** Thứ tự: Máu <= 20 -> Máu 21..50 -> Máu > 50. Vàng >= 50 không ROLL trừ khi giữ máu. */
    private fun upgrade(s: Snapshot, best: CompInfo): String {
        val gold = s.gold
        return when {
            s.hp <= GameRules.HP_CRITICAL ->
                if (gold >= GameRules.ROLL_COST)
                    "ROLL GIỮ MÁU Lv ${s.level} - Không lên cấp, ghép đồ ngay để kiếm tướng 2 sao"
                else "BÁN tướng thừa lấy vàng rồi ROLL GIỮ MÁU"

            s.hp <= GameRules.HP_SAFE_MAX -> {
                val needOneForTwoStar = best.champions.any { s.copies[it] == 2 }
                when {
                    gold >= GameRules.GOLD_SAVE -> "GIỮ $gold vàng lấy lãi, không ROLL"
                    needOneForTwoStar && gold >= GameRules.ROLL_COST ->
                        "ROLL Lv ${s.level} - Thiếu 1 con lên 2 sao, ROLL ${GameRules.ROLL_COST} vàng"
                    else -> "CHỜ - giữ vàng, chưa cần ROLL"
                }
            }

            else -> {
                val next = s.level + 1
                val cost = GameRules.LEVEL_COST[next]
                when {
                    gold < GameRules.GOLD_LOW ->
                        "KHÔNG LÊN CẤP - Vàng thấp, ROLL hoặc mua tướng rẻ (Lv ${s.level})"
                    s.level < GameRules.MAX_LEVEL && cost != null && gold >= cost ->
                        "NÊN LÊN CẤP $next - Có $gold vàng" +
                            if (next >= 8) ", lên $next ra tướng 4-5 vàng" else ""
                    gold >= GameRules.GOLD_SAVE -> "GIỮ $gold vàng lấy lãi, không ROLL"
                    s.level >= GameRules.MAX_LEVEL -> "CHỜ - đã max Lv ${GameRules.MAX_LEVEL}, giữ vàng"
                    else -> "CHỜ - tích vàng để lên Lv $next"
                }
            }
        }
    }

    private fun notEnough(msg: String = "Chưa đủ dữ kiện, hãy chụp thêm 1 lần nữa") = Advice(
        buy = "KHÔNG MUA",
        buyOk = false,
        sell = "KHÔNG BÁN",
        upgrade = "CHỜ",
        bestComp = null,
        bestTier = null,
        bestHave = 0,
        bestTotal = 0,
        bestMissing = emptyList(),
        message = msg,
    )

    companion object {
        /** 1 sao = 1 bản, 2 sao = 3 bản, 3 sao = 9 bản. */
        fun copiesFromStars(stars: Int): Int = when (stars) {
            2 -> 3
            3 -> 9
            else -> 1
        }

        private const val MIN_MATCH = 3
        private const val PTS_SHOP = 2
        private const val PTS_BOARD = 3
        private const val PTS_BREAKPOINT = 5
        private const val PTS_NOT_IN_COMP = -3
        private const val SELL_BENCH_THRESHOLD = 6
    }
}
