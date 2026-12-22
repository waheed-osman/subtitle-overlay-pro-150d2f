package com.movietranslator.overlay_native;

import android.os.Handler;
import android.os.Looper;

/** حالة مشتركة بين الإضافة والخدمة (نفس العملية). */
final class Bridge {
    private Bridge() {}

    // شكل الترجمة على الشاشة
    static volatile double fontSize = 22.0;
    static volatile int textColor = 0xFFFFFFFF;
    static volatile int bgColor = 0xA6000000;
    static volatile double verticalPos = 0.85;
    static volatile boolean bilingual = true;
    static volatile boolean rtl = true;

    // بيئة التشغيل والنموذج
    static volatile boolean isTv = false;
    static volatile String activeModelId = "fast_neural";

    // حالة التشغيل
    static volatile boolean running = false;
    static volatile boolean paused = false;
    static volatile boolean silenceWarning = false;
    static volatile String lastText = "";
    static volatile String lastError = "";
    static volatile String savedPath = "";

    // تقدم تجهيز اللغة
    static volatile int progress = 0;
    static volatile String progressLabel = "";

    static volatile Runnable onStyleChanged = null;

    static final Handler MAIN = new Handler(Looper.getMainLooper());
}
