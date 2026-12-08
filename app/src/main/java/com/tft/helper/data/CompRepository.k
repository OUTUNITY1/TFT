package com.tft.helper.data

import android.content.Context
import com.tft.helper.logic.ChampionInfo
import com.tft.helper.logic.CompInfo
import com.tft.helper.logic.DecisionEngine
import com.tft.helper.logic.TraitInfo
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray

/** Số liệu nhập tay. null = dùng kết quả OCR. */
data class ManualStats(val gold: Int? = null, val level: Int? = null, val hp: Int? = null)

object CompRepository {
    @Volatile
    var ready = false
        private set

    var champions: List<ChampionInfo> = emptyList()
        private set
    var traits: List<TraitInfo> = emptyList()
        private set
    var comps: List<CompInfo> = emptyList()
        private set

    private val _owned = MutableStateFlow<Set<String>>(emptySet())
    val owned: StateFlow<Set<String>> = _owned.asStateFlow()

    private val _manual = MutableStateFlow(ManualStats())
    val manual: StateFlow<ManualStats> = _manual.asStateFlow()

    /** Gọi 1 lần lúc mở app, chạy ở thread nền. File rỗng thì danh sách rỗng. */
    @Synchronized
    fun load(context: Context) {
        if (ready) return
        val app = context.applicationContext
        champions = parse(app, "champions_set19.json", ::parseChampions)
        traits = parse(app, "traits_set19.json", ::parseTraits)
        comps = parse(app, "comps_set19.json", ::parseComps)
        ready = true
    }

    fun engine(): DecisionEngine = DecisionEngine(champions, traits, comps)

    fun toggle(name: String) {
        _owned.value = if (name in _owned.value) _owned.value - name else _owned.value + name
    }

    fun setManual(gold: Int?, level: Int?, hp: Int?) {
        _manual.value = ManualStats(gold, level, hp)
    }

    private fun <T> parse(ctx: Context, file: String, fn: (String) -> List<T>): List<T> =
        runCatching { fn(ctx.assets.open(file).bufferedReader().use { it.readText() }) }
            .getOrDefault(emptyList())

    private fun JSONArray.strings(): List<String> = List(length()) { getString(it) }
    private fun JSONArray.ints(): List<Int> = List(length()) { getInt(it) }

    private fun parseChampions(json: String): List<ChampionInfo> {
        val a = JSONArray(json)
        return List(a.length()) { i ->
            val o = a.getJSONObject(i)
            ChampionInfo(
                name = o.getString("name"),
                cost = o.getInt("cost").coerceIn(1, 7),
                traits = o.getJSONArray("traits").strings(),
                items = o.optJSONArray("items")?.strings().orEmpty(),
            )
        }
    }

    private fun parseTraits(json: String): List<TraitInfo> {
        val a = JSONArray(json)
        return List(a.length()) { i ->
            val o = a.getJSONObject(i)
            TraitInfo(
                name = o.getString("name"),
                breakpoints = o.getJSONArray("breakpoints").ints(),
            )
        }
    }

    private fun parseComps(json: String): List<CompInfo> {
        val a = JSONArray(json)
        return List(a.length()) { i ->
            val o = a.getJSONObject(i)
            CompInfo(
                name = o.getString("name"),
                tier = o.optString("tier", "B"),
                champions = o.getJSONArray("champions").strings(),
                carryChampion = o.optJSONObject("carry")?.optString("champion")?.takeIf { it.isNotEmpty() },
                reroll = o.optBoolean("reroll", true),
                level = o.optInt("level", 7),
            )
        }
    }
}
