class SubtitleCue {
  final int index;
  final Duration startTime;
  final Duration endTime;
  final String text;
  final String? translatedText;

  SubtitleCue({
    required this.index,
    required this.startTime,
    required this.endTime,
    required this.text,
    this.translatedText,
  });

  String get displayContent => translatedText != null && translatedText!.isNotEmpty
      ? '$text\n$translatedText'
      : text;
}
