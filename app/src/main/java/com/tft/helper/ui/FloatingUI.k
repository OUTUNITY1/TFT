package com.tft.helper.ui

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import com.tft.helper.logic.Advice

enum class MenuAction { SHOP, BOARD }

/** Toàn bộ view overlay: bong bóng, menu, bảng 3 cột. Một window duy nhất. */
class FloatingUI(
    private val ctx: Context,
    private val wm: WindowManager,
    onMenu: (MenuAction) -> Unit,
) {
    private fun dp(v: Int): Int = (v * ctx.resources.displayMetrics.density).toInt()

    private val root = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL }

    val bubble = TextView(ctx).apply {
        text = "TFT"
        setTextColor(Color.WHITE)
        textSize = 12f
        gravity = Gravity.CENTER
        background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(0xFF6A1B9A.toInt())
        }
    }

    private val menu = LinearLayout(ctx).apply {
        orientation = LinearLayout.VERTICAL
        visibility = View.GONE
    }

    private val card = LinearLayout(ctx).apply {
        orientation = LinearLayout.VERTICAL
        setBackgroundColor(0xDD000000.toInt())
        setPadding(dp(6), dp(6), dp(6), dp(6))
        visibility = View.GONE
    }

    private val colRow = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL }
    private val colBuy = column(0xFF616161.toInt(), Color.WHITE)
    private val colSell = column(0xFFC62828.toInt(), Color.WHITE)
    private val colUp = column(0xFFF9A825.toInt(), Color.BLACK)

    private val bestText = TextView(ctx).apply {
        setTextColor(Color.WHITE)
        textSize = 11f
        setPadding(0, dp(6), 0, 0)
    }

    private val msgText = TextView(ctx).apply {
        setTextColor(Color.WHITE)
        textSize = 12f
        visibility = View.GONE
    }

    val params = WindowManager.LayoutParams(
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.START
        x = 0
        y = dp(200)
    }

    init {
        root.addView(bubble, LinearLayout.LayoutParams(dp(50), dp(50)))

        menu.addView(menuButton("Chụp Shop") { hideMenu(); onMenu(MenuAction.SHOP) })
        menu.addView(menuButton("Chụp Board") { hideMenu(); onMenu(MenuAction.BOARD) })
        menu.addView(menuButton("Đóng") { hideMenu() })
        root.addView(menu)

        colRow.addView(colBuy)
        colRow.addView(colSell)
        colRow.addView(colUp)
        card.addView(colRow)
        card.addView(bestText)
        card.addView(msgText)
        root.addView(card, LinearLayout.LayoutParams(dp(300), LinearLayout.LayoutParams.WRAP_CONTENT))
    }

    val posX: Int get() = params.x
    val posY: Int get() = params.y

    fun attach() = wm.addView(root, params)

    fun destroy() {
        runCatching { wm.removeView(root) }
    }

    fun moveTo(x: Int, y: Int) {
        params.x = x
        params.y = y
        wm.updateViewLayout(root, params)
    }

    fun toggleMenu() {
        menu.visibility = if (menu.visibility == View.VISIBLE) View.GONE else View.VISIBLE
    }

    fun hideMenu() {
        menu.visibility = View.GONE
    }

    fun showAdvice(a: Advice, traits: List<String>) {
        colBuy.text = "[MUA]\n${a.buy}"
        colBuy.setBackgroundColor(if (a.buyOk) 0xFF2E7D32.toInt() else 0xFF616161.toInt())
        colSell.text = "[BÁN]\n${a.sell}"
        colUp.text = "[NÂNG CẤP]\n${a.upgrade}"
        val best = a.bestComp?.let { name ->
            "$name [${a.bestTier ?: "-"}] - Đã có ${a.bestHave}/${a.bestTotal}" +
                if (a.bestMissing.isEmpty()) " - Đủ tướng" else " - Còn thiếu: ${a.bestMissing.joinToString(", ")}"
        } ?: (a.message ?: "")
        val traitLine = if (traits.isEmpty()) "" else "\n[HỆ] ${traits.joinToString(", ")}"
        bestText.text = "[BÀI MẠNH NHẤT] $best$traitLine"
        colRow.visibility = View.VISIBLE
        bestText.visibility = View.VISIBLE
        msgText.visibility = View.GONE
    }

    fun showMessage(text: String) {
        colRow.visibility = View.GONE
        bestText.visibility = View.GONE
        msgText.text = text
        msgText.visibility = View.VISIBLE
    }

    fun showCard() {
        card.visibility = View.VISIBLE
    }

    fun hideCard() {
        card.visibility = View.GONE
    }

    private fun column(bg: Int, fg: Int): TextView = TextView(ctx).apply {
        setTextColor(fg)
        textSize = 11f
        setBackgroundColor(bg)
        setPadding(dp(4), dp(4), dp(4), dp(4))
        layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            .apply { setMargins(dp(2), 0, dp(2), 0) }
    }

    private fun menuButton(label: String, onClick: () -> Unit): TextView = TextView(ctx).apply {
        text = label
        setTextColor(Color.WHITE)
        textSize = 13f
        gravity = Gravity.CENTER
        setPadding(dp(12), dp(8), dp(12), dp(8))
        background = GradientDrawable().apply {
            cornerRadius = dp(8).toFloat()
            setColor(0xFF424242.toInt())
        }
        layoutParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { bottomMargin = dp(4) }
        setOnClickListener { onClick() }
    }
}
