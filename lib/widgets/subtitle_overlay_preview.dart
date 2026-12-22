import 'package:flutter/material.dart';
import '../models/overlay_config.dart';

class SubtitleOverlayPreview extends StatelessWidget {
  final OverlayConfig config;
  final String sampleText;

  const SubtitleOverlayPreview({
    super.key,
    required this.config,
    this.sampleText = 'Welcome to Subtitle Overlay Pro\nمرحباً بك في تراكب الترجمة الفورية',
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = Color(config.backgroundColorHex).withValues(alpha: config.backgroundOpacity);
    final textColor = Color(config.textColorHex);

    return Directionality(
      textDirection: config.isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.15),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          sampleText,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: config.fontSize,
            color: textColor,
            fontWeight: FontWeight.bold,
            height: 1.3,
            shadows: [
              Shadow(
                color: Colors.black,
                blurRadius: 4,
                offset: const Offset(1, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
