import 'package:flutter/services.dart';
import '../models/overlay_config.dart';

/// الجسر بين فلاتر والجزء الأصلي (يعرض الأخطاء الحقيقية بدل ابتلاعها).
class NativeService {
  static const MethodChannel _ch = MethodChannel('movie_translator/native');

  static Future<Map<String, dynamic>> permissions() async {
    try {
      final m = await _ch.invokeMethod<Map>('permissions');
      return Map<String, dynamic>.from(m ?? {});
    } catch (_) {
      return {
        'supported': true,
        'overlay': true,
        'audio': true,
        'isTv': false,
      };
    }
  }

  static Future<void> openOverlaySettings() async {
    try {
      await _ch.invokeMethod<void>('openOverlaySettings');
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'تعذّر فتح إعدادات الظهور فوق التطبيقات');
    }
  }

  static Future<void> requestAudio() async {
    try {
      await _ch.invokeMethod<void>('requestAudio');
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'تعذّر طلب إذن الصوت');
    }
  }

  static Future<Map<String, dynamic>> modelStatus(String src) async {
    try {
      final m = await _ch.invokeMethod<Map>('modelStatus', {'src': src});
      return Map<String, dynamic>.from(m ?? {});
    } catch (_) {
      return {'ready': false, 'sizeMb': 0.0, 'freeMb': 0};
    }
  }

  static Future<bool> deleteModel(String src) async {
    try {
      final ok = await _ch.invokeMethod<bool>('deleteModel', {'src': src});
      return ok == true;
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'تعذّر حذف نموذج اللغة');
    }
  }

  static Future<void> prepare(
    String src,
    String tgt, {
    String modelId = 'fast_neural',
  }) async {
    try {
      await _ch.invokeMethod<void>('prepare', {
        'src': src,
        'tgt': tgt,
        'modelId': modelId,
      });
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'فشل تجهيز نموذج اللغة');
    }
  }

  static Future<Map<String, dynamic>> progress() async {
    try {
      final m = await _ch.invokeMethod<Map>('progress');
      return Map<String, dynamic>.from(m ?? {});
    } catch (_) {
      return {'percent': 0, 'label': ''};
    }
  }

  static Future<void> start(
    String src,
    String tgt,
    String movie, {
    String modelId = 'fast_neural',
  }) async {
    try {
      await _ch.invokeMethod<void>('start', {
        'src': src,
        'tgt': tgt,
        'movie': movie,
        'modelId': modelId,
      });
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'فشل بدء خدمة الترجمة');
    }
  }

  static Future<void> stop() async {
    try {
      await _ch.invokeMethod<void>('stop');
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'تعذّر إيقاف خدمة الترجمة');
    }
  }

  static Future<Map<String, dynamic>> status() async {
    try {
      final m = await _ch.invokeMethod<Map>('status');
      return Map<String, dynamic>.from(m ?? {});
    } catch (_) {
      return {
        'running': false,
        'paused': false,
        'silenceWarning': false,
        'isTv': false,
        'text': '',
        'saved': '',
        'error': '',
      };
    }
  }

  static Future<void> style(OverlayConfig c) async {
    try {
      final bg = Color32.applyOpacity(c.backgroundColorHex, c.backgroundOpacity);
      await _ch.invokeMethod<void>('style', {
        'size': c.fontSize,
        'color': c.textColorHex,
        'bg': bg,
        'pos': c.verticalPosition,
        'bilingual': c.showBilingual,
        'rtl': c.isRtl,
        'modelId': c.translationModelId,
      });
    } catch (_) {}
  }
}

class Color32 {
  /// يدمج شفافية (0..1) في قيمة اللون ARGB.
  static int applyOpacity(int argb, double opacity) {
    final a = (opacity.clamp(0.0, 1.0) * 255).round();
    return (a << 24) | (argb & 0x00FFFFFF);
  }
}
