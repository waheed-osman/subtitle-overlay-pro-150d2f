import '../models/subtitle_cue.dart';

class SubtitleParserService {
  /// يقرأ ملف SRT أو VTT. الترجمة هنا بتتعرض زي ما هي في الملف (من غير ترجمة تجريبية).
  static List<SubtitleCue> parse(String content, {String targetLang = 'ar'}) {
    final cues = <SubtitleCue>[];
    final normalized = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final blocks = normalized.split(RegExp(r'\n\s*\n'));

    var indexCounter = 1;
    for (final block in blocks) {
      final lines = block.trim().split('\n');
      if (lines.length < 2) continue;

      var timeLineIndex = -1;
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('-->')) {
          timeLineIndex = i;
          break;
        }
      }
      if (timeLineIndex == -1) continue;

      final timeParts = lines[timeLineIndex].split('-->');
      if (timeParts.length != 2) continue;

      final start = _parseTimestamp(timeParts[0].trim());
      final end = _parseTimestamp(timeParts[1].trim());

      final text = lines.sublist(timeLineIndex + 1).join('\n').trim();
      if (text.isEmpty) continue;

      cues.add(SubtitleCue(
        index: indexCounter++,
        startTime: start,
        endTime: end,
        text: text,
      ));
    }
    return cues;
  }

  static Duration _parseTimestamp(String raw) {
    try {
      final clean = raw.split(' ').first; // شيل أي تنسيق زيادة
      final parts = clean.split(':');
      if (parts.length == 3) {
        final hours = int.parse(parts[0]);
        final minutes = int.parse(parts[1]);
        final secParts = parts[2].split(RegExp(r'[,.]'));
        final seconds = int.parse(secParts[0]);
        final millis = secParts.length > 1
            ? int.parse(secParts[1].padRight(3, '0').substring(0, 3))
            : 0;
        return Duration(
            hours: hours,
            minutes: minutes,
            seconds: seconds,
            milliseconds: millis);
      } else if (parts.length == 2) {
        final minutes = int.parse(parts[0]);
        final secParts = parts[1].split(RegExp(r'[,.]'));
        final seconds = int.parse(secParts[0]);
        final millis = secParts.length > 1
            ? int.parse(secParts[1].padRight(3, '0').substring(0, 3))
            : 0;
        return Duration(
            minutes: minutes, seconds: seconds, milliseconds: millis);
      }
    } catch (_) {}
    return Duration.zero;
  }
}
