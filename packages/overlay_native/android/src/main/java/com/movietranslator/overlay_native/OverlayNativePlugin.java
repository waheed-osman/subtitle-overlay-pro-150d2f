package com.movietranslator.overlay_native;

import android.Manifest;
import android.app.Activity;
import android.app.UiModeManager;
import android.content.ActivityNotFoundException;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.media.projection.MediaProjectionManager;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;

import java.io.File;
import java.util.HashMap;
import java.util.Map;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.PluginRegistry;

/** جسر بين فلاتر والجزء الأصلي: الأذونات، إدارة النماذج، بدء/إيقاف الترجمة اللحظية ودعم Android TV. */
public class OverlayNativePlugin implements FlutterPlugin, ActivityAware,
        MethodChannel.MethodCallHandler, PluginRegistry.ActivityResultListener {

    private static final int CAPTURE_REQUEST = 1001;

    private MethodChannel channel;
    private Context ctx;
    private Activity activity;
    private ActivityPluginBinding binding;

    private String pendingSrc = "en";
    private String pendingTgt = "ar";
    private String pendingMovie = "";

    private boolean isTvDevice() {
        try {
            UiModeManager um = (UiModeManager) ctx.getSystemService(Context.UI_MODE_SERVICE);
            return um != null && um.getCurrentModeType() == Configuration.UI_MODE_TYPE_TELEVISION;
        } catch (Exception ignored) {
            return false;
        }
    }

    @Override
    public void onAttachedToEngine(FlutterPluginBinding b) {
        ctx = b.getApplicationContext();
        Bridge.isTv = isTvDevice();
        channel = new MethodChannel(b.getBinaryMessenger(), "movie_translator/native");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(FlutterPluginBinding b) {
        if (channel != null) channel.setMethodCallHandler(null);
        channel = null;
    }

    @Override
    public void onAttachedToActivity(ActivityPluginBinding b) {
        activity = b.getActivity();
        binding = b;
        b.addActivityResultListener(this);
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        detach();
    }

    @Override
    public void onReattachedToActivityForConfigChanges(ActivityPluginBinding b) {
        onAttachedToActivity(b);
    }

    @Override
    public void onDetachedFromActivity() {
        detach();
    }

    private void detach() {
        if (binding != null) binding.removeActivityResultListener(this);
        binding = null;
        activity = null;
    }

    @Override
    public void onMethodCall(MethodCall call, final MethodChannel.Result result) {
        try {
            switch (call.method) {
                case "permissions": {
                    boolean tv = isTvDevice();
                    Bridge.isTv = tv;
                    Map<String, Object> m = new HashMap<>();
                    m.put("supported", Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q);
                    m.put("overlay", Settings.canDrawOverlays(ctx));
                    m.put("audio", ctx.checkSelfPermission(Manifest.permission.RECORD_AUDIO)
                            == PackageManager.PERMISSION_GRANTED);
                    m.put("isTv", tv);
                    result.success(m);
                    break;
                }
                case "openOverlaySettings": {
                    Intent i = new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:" + ctx.getPackageName()));
                    i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                    try {
                        if (i.resolveActivity(ctx.getPackageManager()) != null) {
                            ctx.startActivity(i);
                            result.success(true);
                        } else {
                            result.error("no_overlay_ui",
                                    "شاشة التلفاز لا تدعم فتح صفحة الإذن مباشرة. فعّل «الظهور فوق التطبيقات» يدوياً من إعدادات التطبيقات.",
                                    null);
                        }
                    } catch (ActivityNotFoundException ex) {
                        result.error("no_overlay_ui",
                                "تعذّر فتح شاشة الإذن على هذا التلفاز. فعّل «الظهور فوق التطبيقات» يدوياً من إعدادات التطبيقات.",
                                null);
                    }
                    break;
                }
                case "requestAudio": {
                    if (activity == null) {
                        result.error("no_activity", "الشاشة مش جاهزة", null);
                        break;
                    }
                    String[] perms = Build.VERSION.SDK_INT >= 33
                            ? new String[]{Manifest.permission.RECORD_AUDIO,
                            Manifest.permission.POST_NOTIFICATIONS}
                            : new String[]{Manifest.permission.RECORD_AUDIO};
                    activity.requestPermissions(perms, 77);
                    result.success(null);
                    break;
                }
                case "modelStatus": {
                    final String src = argOr(call, "src", "en");
                    final Context appCtx = ctx;
                    new Thread(new Runnable() {
                        @Override
                        public void run() {
                            File dir = ModelManager.modelDir(appCtx, src);
                            final boolean ready = ModelManager.isReady(dir);
                            final double sizeMb = ready ? (ModelManager.getFolderSize(dir) / (1024.0 * 1024.0)) : 0.0;
                            final double freeMb = ModelManager.rootDir(appCtx).getUsableSpace() / (1024.0 * 1024.0);
                            Bridge.MAIN.post(new Runnable() {
                                @Override
                                public void run() {
                                    Map<String, Object> m = new HashMap<>();
                                    m.put("ready", ready);
                                    m.put("sizeMb", Math.round(sizeMb * 10.0) / 10.0);
                                    m.put("freeMb", Math.round(freeMb));
                                    result.success(m);
                                }
                            });
                        }
                    }).start();
                    break;
                }
                case "deleteModel": {
                    final String src = argOr(call, "src", "en");
                    final Context appCtx = ctx;
                    new Thread(new Runnable() {
                        @Override
                        public void run() {
                            final boolean ok = ModelManager.deleteModel(appCtx, src);
                            Bridge.MAIN.post(new Runnable() {
                                @Override
                                public void run() {
                                    result.success(ok);
                                }
                            });
                        }
                    }).start();
                    break;
                }
                case "prepare": {
                    final String src = argOr(call, "src", "en");
                    final String tgt = argOr(call, "tgt", "ar");
                    final String modelId = argOr(call, "modelId", "fast_neural");
                    Bridge.activeModelId = modelId;
                    final Context appCtx = ctx;
                    new Thread(new Runnable() {
                        @Override
                        public void run() {
                            try {
                                ModelManager.prepare(appCtx, src, tgt);
                                Bridge.MAIN.post(new Runnable() {
                                    @Override
                                    public void run() {
                                        result.success(true);
                                    }
                                });
                            } catch (final Throwable e) {
                                final String msg = e.getMessage() != null && !e.getMessage().isEmpty()
                                        ? e.getMessage()
                                        : e.getClass().getSimpleName();
                                Bridge.MAIN.post(new Runnable() {
                                    @Override
                                    public void run() {
                                        result.error("prepare", msg, null);
                                    }
                                });
                            }
                        }
                    }).start();
                    break;
                }
                case "progress": {
                    Map<String, Object> m = new HashMap<>();
                    m.put("percent", Bridge.progress);
                    m.put("label", Bridge.progressLabel);
                    result.success(m);
                    break;
                }
                case "start": {
                    if (activity == null) {
                        result.error("no_activity", "الشاشة مش جاهزة", null);
                        break;
                    }
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                        result.error("unsupported", "يحتاج أندرويد 10 أو أحدث", null);
                        break;
                    }
                    pendingSrc = argOr(call, "src", "en");
                    pendingTgt = argOr(call, "tgt", "ar");
                    pendingMovie = argOr(call, "movie", "");
                    Bridge.activeModelId = argOr(call, "modelId", "fast_neural");
                    Bridge.lastError = "";
                    Bridge.silenceWarning = false;
                    MediaProjectionManager mpm = (MediaProjectionManager)
                            activity.getSystemService(Context.MEDIA_PROJECTION_SERVICE);
                    if (mpm == null) {
                        result.error("no_projection", "خدمة التقاط الصوت غير متاحة على هذا الجهاز", null);
                        break;
                    }
                    activity.startActivityForResult(mpm.createScreenCaptureIntent(), CAPTURE_REQUEST);
                    result.success(true);
                    break;
                }
                case "stop": {
                    Intent i = new Intent(ctx, TranslateService.class);
                    i.setAction("STOP");
                    ctx.startService(i);
                    result.success(true);
                    break;
                }
                case "status": {
                    Map<String, Object> m = new HashMap<>();
                    m.put("running", Bridge.running);
                    m.put("paused", Bridge.paused);
                    m.put("silenceWarning", Bridge.silenceWarning);
                    m.put("isTv", Bridge.isTv);
                    m.put("text", Bridge.lastText);
                    m.put("error", Bridge.lastError);
                    m.put("saved", Bridge.savedPath);
                    result.success(m);
                    break;
                }
                case "style": {
                    Number size = call.argument("size");
                    Number color = call.argument("color");
                    Number bg = call.argument("bg");
                    Number pos = call.argument("pos");
                    Boolean bilingual = call.argument("bilingual");
                    Boolean rtl = call.argument("rtl");
                    String modelId = call.argument("modelId");
                    if (size != null) Bridge.fontSize = size.doubleValue();
                    if (color != null) Bridge.textColor = (int) color.longValue();
                    if (bg != null) Bridge.bgColor = (int) bg.longValue();
                    if (pos != null) Bridge.verticalPos = pos.doubleValue();
                    if (bilingual != null) Bridge.bilingual = bilingual;
                    if (rtl != null) Bridge.rtl = rtl;
                    if (modelId != null) Bridge.activeModelId = modelId;
                    Runnable r = Bridge.onStyleChanged;
                    if (r != null) Bridge.MAIN.post(r);
                    result.success(true);
                    break;
                }
                default:
                    result.notImplemented();
                    break;
            }
        } catch (Throwable e) {
            result.error("native", e.getMessage() == null ? e.toString() : e.getMessage(), null);
        }
    }

    private static String argOr(MethodCall call, String key, String def) {
        String v = call.argument(key);
        return v == null ? def : v;
    }

    @Override
    public boolean onActivityResult(int requestCode, int resultCode, Intent data) {
        if (requestCode != CAPTURE_REQUEST) return false;
        if (resultCode == Activity.RESULT_OK && data != null) {
            try {
                Intent i = new Intent(ctx, TranslateService.class);
                i.putExtra("resultCode", resultCode);
                i.putExtra("data", data);
                i.putExtra("src", pendingSrc);
                i.putExtra("tgt", pendingTgt);
                i.putExtra("movie", pendingMovie);
                ctx.startForegroundService(i);
            } catch (Throwable e) {
                Bridge.lastError = "فشل تشغيل خدمة الترجمة: "
                        + (e.getMessage() != null ? e.getMessage() : e.getClass().getSimpleName());
            }
        } else {
            Bridge.lastError = "تم رفض إذن التقاط الصوت";
        }
        return true;
    }
}
