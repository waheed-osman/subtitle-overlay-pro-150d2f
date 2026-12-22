package com.movietranslator.overlay_native;

import android.content.Context;

import com.google.android.gms.tasks.Tasks;
import com.google.mlkit.common.model.DownloadConditions;
import com.google.mlkit.common.model.RemoteModelManager;
import com.google.mlkit.nl.translate.TranslateLanguage;
import com.google.mlkit.nl.translate.TranslateRemoteModel;
import com.google.mlkit.nl.translate.Translation;
import com.google.mlkit.nl.translate.Translator;
import com.google.mlkit.nl.translate.TranslatorOptions;

import java.io.BufferedInputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.HashMap;
import java.util.Map;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;

/** تحميل نماذج السمع (Vosk) ونماذج الترجمة (ML Kit) بأمان مع فحص الاكتمال والتخزين. */
final class ModelManager {
    private ModelManager() {}

    private static final String READY_MARKER = ".ready";
    private static final long MIN_FREE_BYTES = 120L * 1024L * 1024L;
    private static final Map<String, String> VOSK = new HashMap<>();

    static {
        VOSK.put("en", "vosk-model-small-en-us-0.15");
        VOSK.put("fr", "vosk-model-small-fr-0.22");
        VOSK.put("es", "vosk-model-small-es-0.42");
        VOSK.put("de", "vosk-model-small-de-0.15");
        VOSK.put("tr", "vosk-model-small-tr-0.3");
        VOSK.put("ru", "vosk-model-small-ru-0.22");
        VOSK.put("it", "vosk-model-small-it-0.22");
        VOSK.put("pt", "vosk-model-small-pt-0.3");
        VOSK.put("ko", "vosk-model-small-ko-0.22");
        VOSK.put("ja", "vosk-model-small-ja-0.22");
        VOSK.put("hi", "vosk-model-small-hi-0.22");
        VOSK.put("zh", "vosk-model-small-cn-0.22");
    }

    static File rootDir(Context ctx) {
        return new File(ctx.getFilesDir(), "vosk");
    }

    static File modelDir(Context ctx, String src) {
        String name = VOSK.get(src);
        if (name == null) return null;
        return new File(rootDir(ctx), name);
    }

    /** فحص دقيق لاكتمال نموذج Vosk لتجنب الملفات التالفة على Android TV. */
    static boolean isReady(File dir) {
        if (dir == null || !dir.isDirectory()) return false;
        File am = new File(dir, "am");
        File conf = new File(dir, "conf");
        File graph = new File(dir, "graph");
        File marker = new File(dir, READY_MARKER);
        boolean coreExists = am.isDirectory() && conf.isDirectory() && graph.isDirectory();
        if (!coreExists) return false;
        if (marker.exists()) return true;
        // توافق مع النماذج المحمّلة سابقاً قبل إضافة ملف العلامة
        File finalMdl = new File(am, "final.mdl");
        File modelConf = new File(conf, "model.conf");
        return finalMdl.exists() && finalMdl.length() > 100000L && modelConf.exists();
    }

    static long getFolderSize(File file) {
        if (file == null || !file.exists()) return 0L;
        if (file.isFile()) return file.length();
        long total = 0L;
        File[] children = file.listFiles();
        if (children != null) {
            for (File child : children) {
                total += getFolderSize(child);
            }
        }
        return total;
    }

    static boolean deleteRecursive(File file) {
        if (file == null || !file.exists()) return true;
        if (file.isDirectory()) {
            File[] children = file.listFiles();
            if (children != null) {
                for (File child : children) {
                    deleteRecursive(child);
                }
            }
        }
        return file.delete();
    }

    static boolean deleteModel(Context ctx, String src) {
        String name = VOSK.get(src);
        if (name == null) return false;
        File root = rootDir(ctx);
        deleteRecursive(new File(root, name + ".zip"));
        deleteRecursive(new File(root, name + ".zip.part"));
        deleteRecursive(new File(root, name + "_tmp"));
        return deleteRecursive(new File(root, name));
    }

    /** يحمّل ويجهّز النماذج مع إعادة المحاولة والفك الآمن داخل مجلد مؤقت. */
    static void prepare(Context ctx, String src, String tgt) throws Exception {
        Bridge.progress = 0;
        Bridge.progressLabel = "فحص نموذج السمع";
        String name = VOSK.get(src);
        if (name == null) {
            throw new IllegalArgumentException("لغة الفيلم غير مدعومة: " + src);
        }

        File root = rootDir(ctx);
        if (!root.exists() && !root.mkdirs()) {
            throw new IllegalStateException("تعذّر إنشاء مجلد النماذج على الجهاز");
        }

        File dir = new File(root, name);
        if (!isReady(dir)) {
            long freeBytes = root.getUsableSpace();
            if (freeBytes > 0 && freeBytes < MIN_FREE_BYTES) {
                long freeMb = freeBytes / (1024L * 1024L);
                throw new IllegalStateException(
                        "المساحة الحرة غير كافية (" + freeMb + " ميجا). يرجى توفير 120 ميجا على الأقل.");
            }

            // تنظيف أي بقايا تحميل أو فك ضغط سابق غير مكتمل
            deleteRecursive(dir);
            File tmpDir = new File(root, name + "_tmp");
            deleteRecursive(tmpDir);
            File partZip = new File(root, name + ".zip.part");
            File finalZip = new File(root, name + ".zip");
            deleteRecursive(partZip);
            deleteRecursive(finalZip);

            String url = "https://alphacephei.com/vosk/models/" + name + ".zip";
            Bridge.progressLabel = "تحميل نموذج السمع";
            downloadWithRetry(url, partZip, 3);
            if (!partZip.renameTo(finalZip)) {
                throw new IllegalStateException("فشل تثبيت ملف التحميل المؤقت");
            }

            Bridge.progress = 90;
            Bridge.progressLabel = "فك ضغط نموذج السمع";
            if (!tmpDir.mkdirs()) {
                throw new IllegalStateException("تعذّر إنشاء مجلد فك الضغط المؤقت");
            }
            try {
                unzip(finalZip, tmpDir);
                File extracted = new File(tmpDir, name);
                if (!extracted.isDirectory()) {
                    extracted = tmpDir;
                }
                if (!isReady(extracted)) {
                    throw new IllegalStateException("نموذج السمع غير مكتمل بعد فك الضغط");
                }
                // نقل ذرّي إلى المسار النهائي بعد التحقق من سلامة الملفات
                if (extracted.equals(tmpDir)) {
                    if (!tmpDir.renameTo(dir)) {
                        throw new IllegalStateException("فشل نقل النموذج إلى المجلد النهائي");
                    }
                } else {
                    if (!extracted.renameTo(dir)) {
                        throw new IllegalStateException("فشل نقل النموذج المفكوك");
                    }
                    deleteRecursive(tmpDir);
                }
                writeReadyMarker(dir);
            } catch (Exception e) {
                deleteRecursive(tmpDir);
                deleteRecursive(dir);
                throw e;
            } finally {
                deleteRecursive(finalZip);
                deleteRecursive(partZip);
            }
        }

        if (!isReady(dir)) {
            throw new IllegalStateException("نموذج السمع غير جاهز أو تالف");
        }

        // تجهيز نموذج ML Kit فقط إذا لم يكن محمّلاً مسبقاً
        if (!src.equals(tgt)) {
            Bridge.progress = 94;
            Bridge.progressLabel = "فحص نموذج الترجمة";
            prepareMlKitModel(src, tgt);
        }

        Bridge.progress = 100;
        Bridge.progressLabel = "جاهز";
    }

    private static void writeReadyMarker(File dir) {
        File marker = new File(dir, READY_MARKER);
        try (OutputStream os = new FileOutputStream(marker)) {
            os.write("ok".getBytes("UTF-8"));
        } catch (Exception ignored) {
        }
    }

    private static void prepareMlKitModel(String src, String tgt) throws Exception {
        String s = TranslateLanguage.fromLanguageTag(src);
        String t = TranslateLanguage.fromLanguageTag(tgt);
        if (s == null || t == null) {
            throw new IllegalArgumentException("زوج اللغات غير مدعوم في الترجمة");
        }

        RemoteModelManager modelManager = RemoteModelManager.getInstance();
        TranslateRemoteModel srcModel = new TranslateRemoteModel.Builder(s).build();
        TranslateRemoteModel tgtModel = new TranslateRemoteModel.Builder(t).build();
        boolean srcDownloaded = false;
        boolean tgtDownloaded = false;
        try {
            srcDownloaded = Tasks.await(modelManager.isModelDownloaded(srcModel));
            tgtDownloaded = Tasks.await(modelManager.isModelDownloaded(tgtModel));
        } catch (Exception ignored) {
        }

        if (srcDownloaded && tgtDownloaded) {
            return;
        }

        Bridge.progressLabel = "تحميل نموذج الترجمة إلى العربية";
        Exception lastEx = null;
        for (int attempt = 1; attempt <= 3; attempt++) {
            Translator tr = Translation.getClient(
                    new TranslatorOptions.Builder()
                            .setSourceLanguage(s)
                            .setTargetLanguage(t)
                            .build());
            try {
                Tasks.await(tr.downloadModelIfNeeded(new DownloadConditions.Builder().build()));
                return;
            } catch (Exception ex) {
                lastEx = ex;
                if (attempt < 3) {
                    Thread.sleep(1500L * attempt);
                }
            } finally {
                tr.close();
            }
        }
        throw new IllegalStateException(
                "تعذّر تحميل نموذج الترجمة (تأكد من الاتصال وخدمات Google Play): "
                        + (lastEx != null && lastEx.getMessage() != null ? lastEx.getMessage() : "خطأ غير معروف"));
    }

    private static void downloadWithRetry(String url, File out, int maxAttempts) throws Exception {
        Exception last = null;
        for (int attempt = 1; attempt <= maxAttempts; attempt++) {
            try {
                if (attempt > 1) {
                    Bridge.progressLabel = "إعادة محاولة التحميل (" + attempt + "/" + maxAttempts + ")";
                }
                download(url, out);
                if (out.exists() && out.length() > 1000000L) {
                    return;
                }
                throw new IllegalStateException("حجم ملف النموذج المحمّل غير مكتمل");
            } catch (Exception e) {
                last = e;
                deleteRecursive(out);
                if (attempt < maxAttempts) {
                    Thread.sleep(1500L * attempt);
                }
            }
        }
        throw last != null ? last : new IllegalStateException("فشل تحميل نموذج السمع");
    }

    private static void download(String url, File out) throws Exception {
        HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
        c.setConnectTimeout(25000);
        c.setReadTimeout(45000);
        c.setInstanceFollowRedirects(true);
        c.setRequestProperty("User-Agent", "SubtitleOverlayPro-AndroidTV/1.0");
        try {
            int code = c.getResponseCode();
            if (code < 200 || code >= 300) {
                throw new IllegalStateException("الخادم رفض التحميل (كود HTTP " + code + ")");
            }
            long total = c.getContentLengthLong();
            try (InputStream in = new BufferedInputStream(c.getInputStream());
                 OutputStream os = new FileOutputStream(out)) {
                byte[] buf = new byte[64 * 1024];
                long done = 0;
                int n;
                while ((n = in.read(buf)) > 0) {
                    os.write(buf, 0, n);
                    done += n;
                    if (total > 0) {
                        Bridge.progress = (int) Math.min(89L, done * 89L / total);
                    }
                }
                os.flush();
            }
        } finally {
            c.disconnect();
        }
    }

    private static void unzip(File zip, File dest) throws Exception {
        String destPath = dest.getCanonicalPath() + File.separator;
        try (ZipInputStream zis = new ZipInputStream(new BufferedInputStream(new FileInputStream(zip)))) {
            ZipEntry e;
            byte[] buf = new byte[64 * 1024];
            while ((e = zis.getNextEntry()) != null) {
                File f = new File(dest, e.getName());
                if (!f.getCanonicalPath().startsWith(destPath)) {
                    throw new SecurityException("ملف مشبوه داخل الأرشيف");
                }
                if (e.isDirectory()) {
                    //noinspection ResultOfMethodCallIgnored
                    f.mkdirs();
                } else {
                    File parent = f.getParentFile();
                    if (parent != null && !parent.exists()) {
                        //noinspection ResultOfMethodCallIgnored
                        parent.mkdirs();
                    }
                    try (OutputStream os = new FileOutputStream(f)) {
                        int n;
                        while ((n = zis.read(buf)) > 0) os.write(buf, 0, n);
                    }
                }
                zis.closeEntry();
            }
        }
    }
}
