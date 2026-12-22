import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/languages.dart';
import '../providers/app_provider.dart';

/// شاشة الترجمة اللحظية: اسم الفيلم + لغة الفيلم + حالة النموذج + ابدأ/إيقاف.
class TranslateScreen extends StatefulWidget {
  const TranslateScreen({super.key});

  @override
  State<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends State<TranslateScreen>
    with WidgetsBindingObserver {
  final TextEditingController _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final p = context.read<AppProvider>();
        p.refreshPermissions();
        p.checkModelStatus();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _name.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final p = context.read<AppProvider>();
      p.refreshPermissions();
      p.checkModelStatus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final config = provider.config;
    final busy = provider.isRunning || provider.isPreparing;

    return Scaffold(
      appBar: AppBar(
        title: Text(provider.isTv
            ? 'الترجمة الفورية (وضع التلفاز)'
            : 'الترجمة الفورية للغة العربية'),
      ),
      body: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: provider.isTv ? 32 : 16,
          vertical: 16,
        ),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _name,
                    enabled: !busy,
                    decoration: const InputDecoration(
                      labelText: 'اسم الفيلم (لاسم ملف الترجمة)',
                      prefixIcon: Icon(Icons.movie),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _langBox(
                    label: 'لغة الفيلم الأصلية (السمع)',
                    value: safeLang(sourceLangs, config.sourceLang, 'en'),
                    items: sourceLangs,
                    enabled: !busy,
                    onChanged: (v) =>
                        provider.updateConfig(config.copyWith(sourceLang: v)),
                  ),
                  const SizedBox(height: 14),
                  _modelSelectionBox(context, provider, busy),
                  const SizedBox(height: 12),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'لغة الترجمة العائمة',
                      border: OutlineInputBorder(),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'اللغة العربية (حصرياً)',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.cyanAccent),
                        ),
                        Icon(Icons.lock, size: 16, color: Colors.grey),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(
                provider.modelReady
                    ? Icons.check_circle
                    : Icons.cloud_download,
                color: provider.modelReady
                    ? Colors.greenAccent
                    : Colors.orangeAccent,
              ),
              title: Text(provider.modelReady
                  ? 'نموذج ${langName(sourceLangs, config.sourceLang)} جاهز أوفلاين'
                  : 'نموذج ${langName(sourceLangs, config.sourceLang)} غير محمّل'),
              subtitle: Text(provider.modelReady
                  ? 'الحجم: ${provider.modelSizeMb.toStringAsFixed(1)} ميجا • مساحة حرة: ${provider.freeSpaceMb} ميجا'
                  : 'سيتم تحميله مرة واحدة عند البدء • مساحة حرة: ${provider.freeSpaceMb} ميجا'),
              trailing: provider.modelReady && !busy
                  ? TextButton.icon(
                      onPressed: () => provider.deleteCurrentModel(),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('إعادة تحميل'),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 16),
          if (provider.isPreparing)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    LinearProgressIndicator(
                      value: provider.progressPercent > 0
                          ? provider.progressPercent / 100.0
                          : null,
                    ),
                    const SizedBox(height: 8),
                    Text(
                        '${provider.progressLabel}  ${provider.progressPercent}%'),
                  ],
                ),
              ),
            ),
          if (provider.isRunning && provider.silenceWarning)
            const Card(
              child: ListTile(
                leading: Icon(Icons.volume_off, color: Colors.orangeAccent),
                title: Text('لم يصل صوت من مشغل الفيديو'),
                subtitle: Text(
                    'بعض تطبيقات البث (مثل Netflix/Prime) تمنع التقاط الصوت بسبب حماية DRM. جرّب مشغلاً محلياً أو يوتيوب.'),
              ),
            ),
          SizedBox(
            height: 54,
            child: provider.isRunning
                ? FilledButton.icon(
                    onPressed: provider.stopTranslation,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.red.shade700,
                    ),
                    icon: const Icon(Icons.stop),
                    label: const Text('إيقاف وحفظ الترجمة العربية'),
                  )
                : FilledButton.icon(
                    onPressed: provider.isPreparing
                        ? null
                        : () => provider.startTranslation(_name.text),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('ابدأ الترجمة الفورية بالعربية'),
                  ),
          ),
          const SizedBox(height: 12),
          if (provider.message.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(provider.message),
              ),
            ),
          if (provider.isRunning && provider.liveText.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'آخر ترجمة عربية: ${provider.liveText}',
                  style: const TextStyle(color: Colors.cyanAccent),
                ),
              ),
            ),
          if (provider.savedPath.isNotEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.save_alt, color: Colors.greenAccent),
                title: const Text('ملف الترجمة العربي (SRT)'),
                subtitle: Text(provider.savedPath),
              ),
            ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                provider.isTv
                    ? 'طريقة الاستخدام على التلفاز:\n'
                        '1) تأكد إن نموذج اللغة «جاهز أوفلاين» والمساحة الحرة فوق 120 ميجا.\n'
                        '2) اضغط ابدأ الترجمة واختر «ابدأ الآن» بالريموت.\n'
                        '3) افتح الفيلم وشغّله (ملف محلي أو يوتيوب أو مشغل بدون DRM).\n'
                        '4) يتم حفظ ملف SRT تلقائياً في الخلفية بدون تجميد الشاشة.'
                    : 'طريقة الاستخدام:\n'
                        '1) حدد لغة الفيلم الأصلية ونموذج الترجمة المفضل.\n'
                        '2) اضغط ابدأ الترجمة وافتح الفيلم بأي مشغل وسيعرض الترجمة العربية حصرياً.\n'
                        '3) الأيقونة العائمة: ضغطة لإيقاف مؤقت، ضغطة طويلة للإنهاء.\n'
                        '4) يتم حفظ ملف الترجمة SRT بالعربية في Download/MovieTranslator.',
                style: const TextStyle(color: Colors.grey, height: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modelSelectionBox(
      BuildContext context, AppProvider provider, bool enabled) {
    final currentModel = translationModels.firstWhere(
      (m) => m.id == provider.config.translationModelId,
      orElse: () => translationModels.first,
    );

    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'نموذج الترجمة الفورية',
        border: OutlineInputBorder(),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: currentModel.id,
          isExpanded: true,
          itemHeight: null,
          selectedItemBuilder: (context) => [
            for (final m in translationModels)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  m.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
          ],
          items: [
            for (final m in translationModels)
              DropdownMenuItem<String>(
                value: m.id,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        m.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        m.description,
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
          ],
          onChanged: enabled
              ? (v) {
                  if (v != null) {
                    provider.updateConfig(
                        provider.config.copyWith(translationModelId: v));
                  }
                }
              : null,
        ),
      ),
    );
  }

  Widget _langBox({
    required String label,
    required String value,
    required List<Lang> items,
    required bool enabled,
    required void Function(String) onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          items: [
            for (final l in items)
              DropdownMenuItem<String>(value: l.code, child: Text(l.name)),
          ],
          onChanged: enabled
              ? (v) {
                  if (v != null) onChanged(v);
                }
              : null,
        ),
      ),
    );
  }
}
