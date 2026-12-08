package com.tft.helper.capture

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.Paint
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.os.Handler
import android.os.Looper
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withTimeoutOrNull
import java.io.ByteArrayOutputStream
import kotlin.coroutines.resume
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Vùng crop theo tỉ lệ 0.0-1.0 của màn hình. Không hardcode pixel. */
enum class Region(
    private val top: Float,
    private val bottom: Float,
    private val left: Float,
    private val right: Float,
) {
    SHOP(0.65f, 1f, 0f, 1f),          // đáy 35%: tướng shop, vàng, lv, máu
    BOARD(0.25f, 0.75f, 0f, 1f),      // giữa 50%: tướng trên board
    TRAITS(0.25f, 0.75f, 0f, 0.35f);  // góc trái: icon hệ

    fun crop(src: Bitmap): Bitmap {
        val x = (src.width * left).roundToInt()
        val y = (src.height * top).roundToInt()
        val w = (src.width * (right - left)).roundToInt()
        val h = (src.height * (bottom - top)).roundToInt()
        return Bitmap.createBitmap(src, x, y, w, h)
    }
}

/**
 * Giữ MỘT VirtualDisplay suốt phiên (Android 14 không cho tạo lại với cùng token).
 * Mỗi lần chụp: 1 frame 720p -> crop -> đen trắng + tương phản -> JPEG 50% trong RAM.
 * Không ghi file, không lưu ảnh người dùng.
 */
class ScreenCapture(projection: MediaProjection, screenW: Int, screenH: Int, dpi: Int) {

    private val scale = 720f / min(screenW, screenH)
    private val outW = (screenW * scale).roundToInt()
    private val outH = (screenH * scale).roundToInt()

    private val handler = Handler(Looper.getMainLooper())
    private var pending: ((Image?) -> Unit)? = null
    private val reader = ImageReader.newInstance(outW, outH, PixelFormat.RGBA_8888, 2)
    private val display: VirtualDisplay

    init {
        reader.setOnImageAvailableListener({ r ->
            val img = r.acquireLatestImage()
            val cb = pending
            pending = null
            if (cb != null) cb(img) else img?.close() // luôn drain để buffer không nghẽn
        }, handler)

        display = projection.createVirtualDisplay(
            "TFTHelper", outW, outH, dpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            reader.surface, null, null,
        )
    }

    /** Chụp 1 frame, trả các vùng theo đúng thứ tự truyền vào. Caller tự recycle. */
    suspend fun capture(vararg regions: Region): List<Bitmap>? {
        val image = withTimeoutOrNull(1_500) { awaitFrame() }
            ?: reader.acquireLatestImage()
            ?: return null
        return try {
            val full = image.toBitmap()
            val processed = regions.map { r ->
                val part = r.crop(full)
                val gray = preprocess(part)
                part.recycle()
                val jpeg = compressJpeg50(gray)
                gray.recycle()
                jpeg
            }
            full.recycle()
            processed
        } finally {
            image.close()
        }
    }

    private suspend fun awaitFrame(): Image? = suspendCancellableCoroutine { cont ->
        pending = { img -> if (cont.isActive) cont.resume(img) else img?.close() }
        cont.invokeOnCancellation { pending = null }
    }

    private fun Image.toBitmap(): Bitmap {
        val plane = planes[0]
        val rowPadding = plane.rowStride - plane.pixelStride * width
        val padded = Bitmap.createBitmap(
            width + rowPadding / plane.pixelStride, height, Bitmap.Config.ARGB_8888,
        )
        padded.copyPixelsFromBuffer(plane.buffer)
        return if (padded.width == width) padded
        else Bitmap.createBitmap(padded, 0, 0, width, height).also { padded.recycle() }
    }

    /** Đen trắng (luminance) + tăng tương phản 1.6 trong một ColorMatrix. */
    private fun preprocess(src: Bitmap): Bitmap {
        val out = Bitmap.createBitmap(src.width, src.height, Bitmap.Config.ARGB_8888)
        val c = 1.6f
        val t = (-0.5f * c + 0.5f) * 255f
        val cm = ColorMatrix(
            floatArrayOf(
                c * 0.299f, c * 0.587f, c * 0.114f, 0f, t,
                c * 0.299f, c * 0.587f, c * 0.114f, 0f, t,
                c * 0.299f, c * 0.587f, c * 0.114f, 0f, t,
                0f, 0f, 0f, 1f, 0f,
            ),
        )
        Canvas(out).drawBitmap(src, 0f, 0f, Paint().apply {
            colorFilter = ColorMatrixColorFilter(cm)
        })
        return out
    }

    private fun compressJpeg50(bmp: Bitmap): Bitmap {
        val out = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.JPEG, 50, out)
        val bytes = out.toByteArray()
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
    }

    fun release() {
        display.release()
        reader.close()
    }
}

/** Hash nhẹ (lấy mẫu 16x16) để biết Shop có đổi không, tránh OCR lại. */
fun Bitmap.fingerprint(): Long {
    var h = 1125899906842597L
    val sx = max(1, width / 16)
    val sy = max(1, height / 16)
    for (y in 0 until height step sy) {
        for (x in 0 until width step sx) {
            h = 31 * h + getPixel(x, y)
        }
    }
    return h
}
