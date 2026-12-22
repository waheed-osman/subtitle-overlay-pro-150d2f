import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/languages.dart';
import '../models/overlay_config.dart';
import '../models/subtitle_cue.dart';
import '../services/native_service.dart';
import '../services/subtitle_parser_service.dart';

class AppProvider extends ChangeNotifier {
  OverlayConfig _config = OverlayConfig.defaultConfig();

  bool _nativeSupported = true;
  bool _hasOverlayPermission = false;
  bool _hasAudioPermission = false;
  bool _isTv = false;

  bool _isRunning = false;
  bool _isPaused = false;
  bool _isPreparing = false;
  bool _silenceWarning = false;
  bool _modelReady = false;
  double _modelSizeMb = 0.0;
  int _freeSpaceMb = 0;

  int _progressPercent = 0;
  String _progressLabel = '';
  String _liveText = '';
  String _savedPath = '';
  String _message = '';

  String _currentFileName = 'لم يتم اختيار ملف';
  List<SubtitleCue> _currentCues = [];

  Timer? _timer;

  OverlayConfig get config => _config;
  bool get nativeSupported => _nativeSupported;
  bool get hasOverlayPermission => _hasOverlayPermission;
  bool get hasAudioPermission => _hasAudioPermission;
  bool get isTv => _isTv;
  bool get isRunning => _isRunning;
  bool get isPaused => _isPaused;
  bool get isPreparing => _isPreparing;
  bool get silenceWarning => _silenceWarning;
  bool get modelReady => _modelReady;
  double get modelSizeMb => _modelSizeMb;
  int get freeSpaceMb => _freeSpaceMb;
  int get progressPercent => _progressPercent;
  String get progressLabel => _progressLabel;
  String get liveText => _liveText;
  String get savedPath => _savedPath;
  String get message => _message;
  String get currentFileName => _currentFileName;
  List<SubtitleCue> get currentCues => _currentCues;

  AppProvider() {
    _init();
  }

  Future<void> _init() async {
    await _loadSettings();
    await refreshPermissions();
    await checkModelStatus();
    await _pushStyle();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // ------------------------------------------------------------ الإعدادات

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final configJson = prefs.getString('overlay_config');
      if (configJson != null) {
        _config = OverlayConfig.fromJson(jsonDecode(configJson));
      }
      _config = _config.copyWith(
        sourceLang: safeLang(sourceLangs, _config.sourceLang, 'en'),
        targetLang: 'ar', // دائماً لغة عربية حصرياً
      );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('overlay_config', jsonEncode(_config.toJson()));
    } catch (_) {}
  }

  Future<void> _pushStyle() async {
    try {
      await NativeService.style(_config);
    } catch (_) {}
  }

  void updateConfig(OverlayConfig newConfig) {
    final langChanged = newConfig.sourceLang != _config.sourceLang;
    _config = newConfig.copyWith(targetLang: 'ar');
    notifyListeners();
    _saveSettings();
    _pushStyle();
    if (langChanged) {
      checkModelStatus();
    }
  }

  // ------------------------------------------------------------ الأذونات وحالة النموذج

  Future<void> refreshPermissions() async {
    try {
      final p = await NativeService.permissions();
      _nativeSupported = p['supported'] != false;
      _hasOverlayPermission = p['overlay'] == true;
      _hasAudioPermission = p['audio'] == true;
      _isTv = p['isTv'] == true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> checkModelStatus() async {
    try {
      final s = await NativeService.modelStatus(_config.sourceLang);
      _modelReady = s['ready'] == true;
      _modelSizeMb = (s['sizeMb'] as num?)?.toDouble() ?? 0.0;
      _freeSpaceMb = (s['freeMb'] as num?)?.toInt() ?? 0;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> deleteCurrentModel() async {
    if (_isRunning || _isPreparing) return;
    try {
      await NativeService.deleteModel(_config.sourceLang);
      await checkModelStatus();
      _setMessage(
          'تم حذف نموذج اللغة. اضغط «ابدأ الترجمة» لإعادة تحميله بشكل سليم.');
    } catch (e) {
      _setMessage(_cleanError(e));
    }
  }

  Future<void> openOverlaySettings() async {
    try {
      await NativeService.openOverlaySettings();
    } catch (e) {
      _setMessage(_cleanError(e));
    }
  }

  Future<void> requestAudio() async {
    try {
      await NativeService.requestAudio();
    } catch (e) {
      _setMessage(_cleanError(e));
    }
  }

  // ------------------------------------------------------------ الترجمة اللحظية

  String _cleanError(Object e) {
    final s = e.toString();
    return s.startsWith('Exception: ') ? s.substring(11) : s;
  }

  void _setMessage(String m) {
    _message = m;
    notifyListeners();
  }

  Future<void> startTranslation(String movieName) async {
    if (_isRunning || _isPreparing) return;
    _setMessage('');
    try {
      await refreshPermissions();
      if (!_nativeSupported) {
        _setMessage('التقاط صوت الفيلم يحتاج أندرويد 10 أو أحدث.');
        return;
      }
      if (!_hasOverlayPermission) {
        try {
          await openOverlaySettings();
          _setMessage(
              'فعّل «الظهور فوق التطبيقات الأخرى» للتطبيق، وارجع واضغط ابدأ تاني.');
        } catch (e) {
          _setMessage(_cleanError(e));
        }
        return;
      }
      if (!_hasAudioPermission) {
        await requestAudio();
        _setMessage('وافق على إذن الصوت اللي ظهر، وبعدها اضغط ابدأ تاني.');
        return;
      }

      _isPreparing = true;
      _progressPercent = 0;
      _progressLabel = 'فحص جاهزية نموذج اللغة...';
      _setMessage(_modelReady
          ? 'جاري التحقق من نموذج اللغة المحمّل...'
          : 'جاري تحميل نموذج السمع والترجمة (أول مرة بس، محتاج نت)...');

      await NativeService.prepare(
        _config.sourceLang,
        'ar',
        modelId: _config.translationModelId,
      );
      _isPreparing = false;
      await checkModelStatus();
      await _pushStyle();
      await NativeService.start(
        _config.sourceLang,
        'ar',
        movieName.trim(),
        modelId: _config.translationModelId,
      );
      _setMessage(_isTv
          ? 'اختر «ابدأ الآن» من النافذة بالريموت، ثم شغّل الفيلم. لإيقاف الترجمة ارجع للتطبيق أو اضغط إيقاف من الإشعار.'
          : 'اختار «ابدأ الآن» في النافذة اللي ظهرت، وبعدها افتح الفيلم وشغّله. الترجمة العربية معروضة حصرياً بالنموذج المختار.');
    } catch (e) {
      _isPreparing = false;
      await checkModelStatus();
      _setMessage('فشل التجهيز: ${_cleanError(e)}');
    }
  }

  Future<void> stopTranslation() async {
    try {
      await NativeService.stop();
    } catch (e) {
      _setMessage('خطأ: ${_cleanError(e)}');
    }
  }

  Future<void> _poll() async {
    try {
      final s = await NativeService.status();
      if (_isPreparing) {
        final p = await NativeService.progress();
        _progressPercent = (p['percent'] as int?) ?? 0;
        _progressLabel = (p['label'] ?? '').toString();
      }
      _isRunning = s['running'] == true;
      _isPaused = s['paused'] == true;
      _silenceWarning = s['silenceWarning'] == true;
      _isTv = s['isTv'] == true || _isTv;
      _liveText = (s['text'] ?? '').toString();
      _savedPath = (s['saved'] ?? '').toString();
      final err = (s['error'] ?? '').toString();
      if (err.isNotEmpty) _message = 'خطأ: $err';
      notifyListeners();
    } catch (_) {}
  }

  // ------------------------------------------------------------ ملفات SRT

  void loadSubtitleContent(String content, String fileName) {
    _currentFileName = fileName;
    _currentCues = SubtitleParserService.parse(content, targetLang: 'ar');
    notifyListeners();
  }
}
