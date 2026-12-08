package com.tft.helper

import android.app.Application
import com.tft.helper.data.CompRepository

class TFTApp : Application() {
    override fun onCreate() {
        super.onCreate()
        // Đọc dữ liệu 1 lần ở nền, không chặn lúc mở app
        Thread { CompRepository.load(this) }.start()
    }
}
