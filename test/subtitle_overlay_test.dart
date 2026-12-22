import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subtitle_overlay_pro/models/overlay_config.dart';
import 'package:subtitle_overlay_pro/models/subtitle_cue.dart';
import 'package:subtitle_overlay_pro/services/subtitle_parser_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(<String, Object>{});
  group('SubtitleOverlayPro Tests', () {
    test('OverlayConfig default values and JSON serialization forces Arabic targetLang and model selection', () {
      final config = OverlayConfig.defaultConfig();
      expect(config.fontSize, 20.0);
      expect(config.isRtl, true);
      expect(config.targetLang, 'ar');
      expect(config.translationModelId, 'fast_neural');

      final updated = config.copyWith(translationModelId: 'deep_cinema');
      expect(updated.translationModelId, 'deep_cinema');

      final json = updated.toJson();
      final restored = OverlayConfig.fromJson(json);

      expect(restored.fontSize, config.fontSize);
      expect(restored.targetLang, 'ar');
      expect(restored.translationModelId, 'deep_cinema');
      expect(restored.backgroundOpacity, config.backgroundOpacity);
    });

    test('SubtitleParserService parses SRT correctly with Arabic target', () {
      const sampleSrt = '''
1
00:00:01,000 --> 00:00:03,500
Hello test subtitle.

2
00:00:04,000 --> 00:00:07,000
Second test subtitle.
''';

      final cues = SubtitleParserService.parse(sampleSrt, targetLang: 'ar');
      expect(cues.length, 2);
      expect(cues[0].index, 1);
      expect(cues[0].text, 'Hello test subtitle.');
      expect(cues[0].translatedText, isNull);
      expect(cues[1].index, 2);
      expect(cues[1].startTime, const Duration(seconds: 4));
    });

    test('SubtitleCue displayContent handles translation', () {
      final cue = SubtitleCue(
        index: 1,
        startTime: Duration.zero,
        endTime: const Duration(seconds: 2),
        text: 'Hello',
        translatedText: 'مرحباً',
      );

      expect(cue.displayContent, 'Hello\nمرحباً');
    });
  });
}
