package com.tft.helper.service

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.Color
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.view.GestureDetector
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import com.tft.helper.capture.Region
import com.tft.helper.capture.ScreenCapture
import com.tft.helper.capture.fingerprint
import com.tft.helper.data.CompRepository
import com.tft.helper.logic.Snapshot
import com.tft.helper.ocr.MlKitHelper
import com.tft.helper.ocr.OcrParser
import com.tft.helper.ocr.OcrStats
import com.tft.helper.ocr.TraitTemplateMatcher
import com.tft.helper.ui.FloatingUI
import com.tft.helper.ui.MenuAction
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.abs

class FloatingService : Service() {

    companion object {
        const val EXTRA_RESULT_CODE = "result_code"
        const val EXTRA_DATA = "data"
        private const val CHANNEL_ID = "tft_helper_low"
        private const val NOTIF_ID = 1
        private const val CARD_HIDE_MS = 15_000L
    }

    private val job = SupervisorJob()
    private val scope = CoroutineScope(Dispatchers.Main + job)

    private lateinit var wm: WindowManager
    private lateinit var ui: FloatingUI

    private var projection: MediaProjection? = null
    private var capture: ScreenCapture? = null
    private var paused = false
    private var hideJob: Job? = null

    // Cache Shop: không đổi thì không OCR lại
    private var shopFp: Long? = null
    private var shopNames: Set<String> = emptySet()
    private var ocrStats = OcrStats(null, null, null)

    // Board
    private var boardCopies: Map<String, Int> = emptyMap()
    private var traitsFound: List<String> = emptyList()

    // Trạng thái chạm
    private var downX = 0f
    private var downY = 0f
    private var startX = 0
    private var startY = 0
    private var moved = false
    private var longPressed = false

    private val gestures by lazy {
        GestureDetector(this, object : GestureDetector.SimpleOnGestureListener() {
            override fun onLongPress(e: MotionEvent) {
                longPressed = true
                this@FloatingService.togglePause()
            }
        })
    }

    private val dragListener = View.OnTouchListener { _, e ->
        gestures.onTouchEvent(e)
        when (e.action) {
            MotionEvent.ACTION_DOWN -> {
                downX = e.rawX
                downY = e.rawY
                startX = ui.posX
                startY = ui.posY
                moved = false
                longPressed = false
            }
            MotionEvent.ACTION_MOVE -> {
                val dx = e.rawX - downX
                val dy = e.rawY - downY
                if (abs(dx) > 10 || abs(dy) > 10) moved = true
                ui.moveTo((startX + dx).toInt(), (startY + dy).toInt())
            }
            MotionEvent.ACTION_UP -> {
                if (!moved && !longPressed) ui.toggleMenu()
            }
        }
        true
    }

    override fun onCreate() {
        super.onCreate()
        wm = getSystemService(WINDOW_SERVICE) as WindowManager
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!Settings.canDrawOverlays(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        startForegroundLowPriority()

        if (projection == null) {
            val code = intent?.getIntExtra(EXTRA_RESULT_CODE, 0) ?: 0
            @Suppress("DEPRECATION")
            val data = intent?.getParcelableExtra<Intent>(EXTRA_DATA)
            if (data != null) setupProjection(code, data)
        }

        if (!::ui.isInitialized) {
            ui = FloatingUI(this, wm) { action -> onMenuAction(action) }
            ui.bubble.setOnTouchListener(dragListener)
            ui.attach()
        }
        return START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        job.cancel()
        if (::ui.isInitialized) ui.destroy()
        capture?.release()
        capture = null
        projection?.stop()
        projection = null
        super.onDestroy()
    }

    /** Foreground ưu tiên thấp: không làm nặng máy khi chạy nền. */
    private fun startForegroundLowPriority() {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "TFT Helper", NotificationManager.IMPORTANCE_LOW)
        )
        val notif = Notification.Builder(this, CHANNEL_ID)
            .setContentTitle("TFT Helper đang chạy")
            .setSmallIcon(android.R.drawable.ic_menu_view)
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } else {
            startForeground(NOTIF_ID, notif)
        }
    }

    private fun setupProjection(code: Int, data: Intent) {
        val mpm = getSystemService(MediaProjectionManager::class.java)
        val p = mpm.getMediaProjection(code, data) ?: return
        p.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() {
                capture?.release()
                capture = null
                projection = null
            }
        }, Handler(Looper.getMainLooper()))

        val dm = resources.displayMetrics
        val (w, h) = if (Build.VERSION.SDK_INT >= 30) {
            wm.currentWindowMetrics.bounds.let { it.width() to it.height() }
        } else {
            dm.widthPixels to dm.heightPixels
        }
        projection = p
        capture = ScreenCapture(p, w, h, dm.densityDpi)
    }

    private fun onMenuAction(action: MenuAction) {
        when (action) {
            MenuAction.SHOP -> onCapture(board = false)
            MenuAction.BOARD -> onCapture(board = true)
        }
    }

    /** Nhấn giữ bong bóng để tạm dừng OCR lúc Combat. */
    private fun togglePause() {
        paused = !paused
        ui.showMessage(if (paused) "Đã tạm dừng OCR (Combat). Nhấn giữ để tiếp tục." else "Đã tiếp tục.")
        showCardWithTimer()
    }

    private fun showCardWithTimer() {
        ui.showCard()
        hideJob?.cancel()
        hideJob = scope.launch {
            delay(CARD_HIDE_MS)
            ui.hideCard()
        }
    }

    private fun onCapture(board: Boolean) {
        val cap = capture ?: run {
            ui.showMessage("Chưa có quyền chụp. Mở app và bấm Bật bong bóng.")
            return showCardWithTimer()
        }
        if (!CompRepository.ready) {
            ui.showMessage("Đang tải dữ liệu, thử lại sau 1 giây.")
            return showCardWithTimer()
        }
        if (paused) {
            ui.showMessage("Đang tạm dừng (Combat). Nhấn giữ bong bóng để tiếp tục.")
            return showCardWithTimer()
        }

        scope.launch {
            val regions = if (board) arrayOf(Region.BOARD, Region.TRAITS) else arrayOf(Region.SHOP)
            val crops = cap.capture(*regions)
            if (crops == null) {
                ui.showMessage("Không chụp được, thử lại.")
                showCardWithTimer()
                return@launch
            }
            try {
                if (board) processBoard(crops[0], crops[1]) else processShop(crops[0])
            } finally {
                crops.forEach { it.recycle() } // xử lý xong xóa khỏi RAM
            }
            decideAndShow()
        }
    }

    private suspend fun processShop(bmp: Bitmap) {
        val fp = bmp.fingerprint()
        if (fp != shopFp) {
            val raw = MlKitHelper.readText(bmp)
            shopNames = OcrParser.matchChampions(raw, CompRepository.champions).toSet()
            ocrStats = OcrParser.parseStats(raw)
            shopFp = fp
        }
    }

    private suspend fun processBoard(board: Bitmap, traitsCrop: Bitmap) {
        val raw = MlKitHelper.readText(board)
        boardCopies = OcrParser.parseBoard(raw, CompRepository.champions)
            .mapValues { com.tft.helper.logic.DecisionEngine.copiesFromStars(it.value) }
        traitsFound = TraitTemplateMatcher.detect(traitsCrop)
    }

    private fun decideAndShow() {
        val m = CompRepository.manual.value
        val gold = m.gold ?: ocrStats.gold
        val level = m.level ?: ocrStats.level
        val hp = m.hp ?: ocrStats.hp
        if (gold == null || level == null || hp == null) {
            ui.showMessage("Thiếu Vàng/Lv/Máu. Chụp Shop lại hoặc nhập tay trong app.")
            return showCardWithTimer()
        }

        // Tick tay = 1 bản; board OCR ghi đè nếu cao hơn
        val copies = HashMap<String, Int>()
        CompRepository.owned.value.forEach { copies[it] = 1 }
        boardCopies.forEach { (name, c) -> copies[name] = maxOf(copies[name] ?: 0, c) }

        val advice = CompRepository.engine().decide(Snapshot(gold, level, hp, shopNames, copies))
        ui.showAdvice(advice, traitsFound)
        showCardWithTimer()
    }
}
