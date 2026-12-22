class OverlayConfig {
  final String presetName;
  final double fontSize;
  final int textColorHex;
  final int backgroundColorHex;
  final double backgroundOpacity;
  final bool isRtl;
  final String sourceLang;
  final String targetLang;
  final double verticalPosition; // 0.0 (top) to 1.0 (bottom)
  final bool showBilingual;
  final String translationModelId;

  OverlayConfig({
    required this.presetName,
    required this.fontSize,
    required this.textColorHex,
    required this.backgroundColorHex,
    required this.backgroundOpacity,
    required this.isRtl,
    required this.sourceLang,
    required this.targetLang,
    required this.verticalPosition,
    required this.showBilingual,
    required this.translationModelId,
  });

  Map<String, dynamic> toJson() => {
        'presetName': presetName,
        'fontSize': fontSize,
        'textColorHex': textColorHex,
        'backgroundColorHex': backgroundColorHex,
        'backgroundOpacity': backgroundOpacity,
        'isRtl': isRtl,
        'sourceLang': sourceLang,
        'targetLang': 'ar', // دائماً العربية
        'verticalPosition': verticalPosition,
        'showBilingual': showBilingual,
        'translationModelId': translationModelId,
      };

  factory OverlayConfig.fromJson(Map<String, dynamic> json) => OverlayConfig(
        presetName: json['presetName'] ?? 'افتراضي',
        fontSize: (json['fontSize'] as num?)?.toDouble() ?? 18.0,
        textColorHex: json['textColorHex'] ?? 0xFFFFFFFF,
        backgroundColorHex: json['backgroundColorHex'] ?? 0xFF000000,
        backgroundOpacity: (json['backgroundOpacity'] as num?)?.toDouble() ?? 0.6,
        isRtl: json['isRtl'] ?? true,
        sourceLang: json['sourceLang'] ?? 'en',
        targetLang: 'ar', // دائماً العربية
        verticalPosition: (json['verticalPosition'] as num?)?.toDouble() ?? 0.85,
        showBilingual: json['showBilingual'] ?? true,
        translationModelId: json['translationModelId'] ?? 'fast_neural',
      );

  factory OverlayConfig.defaultConfig() => OverlayConfig(
        presetName: 'الوضع السينمائي القياسي',
        fontSize: 20.0,
        textColorHex: 0xFFFFFFFF,
        backgroundColorHex: 0xFF000000,
        backgroundOpacity: 0.65,
        isRtl: true,
        sourceLang: 'en',
        targetLang: 'ar',
        verticalPosition: 0.85,
        showBilingual: true,
        translationModelId: 'fast_neural',
      );

  OverlayConfig copyWith({
    String? presetName,
    double? fontSize,
    int? textColorHex,
    int? backgroundColorHex,
    double? backgroundOpacity,
    bool? isRtl,
    String? sourceLang,
    String? targetLang,
    double? verticalPosition,
    bool? showBilingual,
    String? translationModelId,
  }) {
    return OverlayConfig(
      presetName: presetName ?? this.presetName,
      fontSize: fontSize ?? this.fontSize,
      textColorHex: textColorHex ?? this.textColorHex,
      backgroundColorHex: backgroundColorHex ?? this.backgroundColorHex,
      backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
      isRtl: isRtl ?? this.isRtl,
      sourceLang: sourceLang ?? this.sourceLang,
      targetLang: 'ar', // دائماً العربية حصرياً للترجمة الفورية
      verticalPosition: verticalPosition ?? this.verticalPosition,
      showBilingual: showBilingual ?? this.showBilingual,
      translationModelId: translationModelId ?? this.translationModelId,
    );
  }
}
