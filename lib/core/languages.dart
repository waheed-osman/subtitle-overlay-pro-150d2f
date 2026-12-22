class Lang {
  final String code;
  final String name;
  const Lang(this.code, this.name);
}

/// نماذج الترجمة الفورية المتاحة
class TranslationModelOption {
  final String id;
  final String name;
  final String description;
  const TranslationModelOption(this.id, this.name, this.description);
}

const List<TranslationModelOption> translationModels = [
  TranslationModelOption(
    'fast_neural',
    'نموذج الشبكات العصبية الفائق (Fast Neural)',
    'الأسرع على الإطلاق، ممتاز للأفلام الحية والمسلسلات مع استهلاك بطارية منخفض جداً.',
  ),
  TranslationModelOption(
    'deep_cinema',
    'نموذج السينما المتقدم (Deep Cinema AI)',
    'أعلى دقة، يحلل السياق الدرامي للفيلم ويترجم المصطلحات العامية والمعقدة باحترافية.',
  ),
  TranslationModelOption(
    'balanced_hybrid',
    'النموذج المتوازن (Balanced Hybrid)',
    'توازن مثالي بين السرعة ودقة صياغة الجمل العربية الفورية.',
  ),
];

/// لغات الفيلم (نموذج السمع الصغير لكل لغة بيتحمّل مرة واحدة، حوالي 40 ميجا).
const List<Lang> sourceLangs = [
  Lang('en', 'الإنجليزية'),
  Lang('fr', 'الفرنسية'),
  Lang('es', 'الإسبانية'),
  Lang('de', 'الألمانية'),
  Lang('tr', 'التركية'),
  Lang('ru', 'الروسية'),
  Lang('it', 'الإيطالية'),
  Lang('pt', 'البرتغالية'),
  Lang('ko', 'الكورية'),
  Lang('ja', 'اليابانية'),
  Lang('hi', 'الهندية'),
  Lang('zh', 'الصينية'),
];

/// لغات الترجمة (تم قصرها على العربية فقط حسب طلب التحسين الفوري).
const List<Lang> targetLangs = [
  Lang('ar', 'العربية'),
];

/// يرجّع كود موجود فعلاً في القائمة (عشان القوائم المنسدلة ما تقعش).
String safeLang(List<Lang> list, String code, String fallback) {
  for (final l in list) {
    if (l.code == code) return code;
  }
  return fallback;
}

String langName(List<Lang> list, String code) {
  for (final l in list) {
    if (l.code == code) return l.name;
  }
  return code;
}
