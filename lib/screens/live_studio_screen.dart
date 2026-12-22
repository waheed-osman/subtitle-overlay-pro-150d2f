import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/overlay_config.dart';
import '../widgets/subtitle_overlay_preview.dart';

class LiveStudioScreen extends StatefulWidget {
  const LiveStudioScreen({super.key});

  @override
  State<LiveStudioScreen> createState() => _LiveStudioScreenState();
}

class _LiveStudioScreenState extends State<LiveStudioScreen> {
  final List<int> _colorPresets = [
    0xFFFFFFFF, // White
    0xFFFEF08A, // Yellow
    0xFF67E8F9, // Cyan
    0xFF86EFAC, // Light Green
    0xFFF472B6, // Pink
    0xFFFDBA74, // Orange
  ];

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final config = provider.config;

    return Scaffold(
      appBar: AppBar(
        title: const Text('استوديو الترجمة الفورية'),
        actions: [
          IconButton(
            icon: const Icon(Icons.bookmark_add),
            tooltip: 'حفظ الإعدادات كقالب',
            onPressed: () {
              _showSavePresetDialog(context, provider);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Simulated Video Player Backdrop
          Expanded(
            flex: 4,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E1B4B)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Positioned(
                    top: 20,
                    child: Text(
                      '▶ محاكي شاشة الفيديو النشط',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  ),
                  AnimatedAlign(
                    duration: const Duration(milliseconds: 100),
                    alignment: Alignment(0, -0.75 + 1.5 * config.verticalPosition.clamp(0.0, 1.0)),
                    child: SubtitleOverlayPreview(
                      config: config,
                      sampleText: 'Welcome to Subtitle Overlay Pro\nمرحباً بك في الترجمة الفورية',
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Customization Controls Panel
          Expanded(
            flex: 6,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Color(0xFF0F172A),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, -5)),
                ],
              ),
              child: ListView(
                children: [
                  const Text(
                    'تخصيص مظهر الترجمة الفورية',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),

                  // Font Size Slider
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('حجم الخط'),
                      Text('${config.fontSize.toInt()} sp', style: const TextStyle(color: Colors.indigoAccent)),
                    ],
                  ),
                  Slider(
                    value: config.fontSize.clamp(12.0, 60.0).toDouble(),
                    min: 12,
                    max: 60,
                    divisions: 48,
                    label: '${config.fontSize.toInt()} sp',
                    onChanged: (val) {
                      provider.updateConfig(config.copyWith(fontSize: val));
                    },
                  ),
                  const SizedBox(height: 8),

                  // Background Opacity Slider
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('شفافية صندوق الخلفية'),
                      Text('${(config.backgroundOpacity * 100).toInt()}%', style: const TextStyle(color: Colors.indigoAccent)),
                    ],
                  ),
                  Slider(
                    value: config.backgroundOpacity,
                    min: 0.0,
                    max: 1.0,
                    divisions: 20,
                    onChanged: (val) {
                      provider.updateConfig(config.copyWith(backgroundOpacity: val));
                    },
                  ),
                  const SizedBox(height: 12),

                  // Vertical position (مكان الترجمة على الشاشة)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('مكان الترجمة على الشاشة'),
                      Text(
                        config.verticalPosition < 0.25
                            ? 'أعلى'
                            : (config.verticalPosition > 0.7 ? 'أسفل' : 'وسط'),
                        style: const TextStyle(color: Colors.indigoAccent),
                      ),
                    ],
                  ),
                  Slider(
                    value: config.verticalPosition.clamp(0.0, 1.0).toDouble(),
                    min: 0.0,
                    max: 1.0,
                    onChanged: (val) {
                      provider.updateConfig(config.copyWith(verticalPosition: val));
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      OutlinedButton(
                        onPressed: () => provider.updateConfig(config.copyWith(verticalPosition: 0.08)),
                        child: const Text('أعلى'),
                      ),
                      OutlinedButton(
                        onPressed: () => provider.updateConfig(config.copyWith(verticalPosition: 0.5)),
                        child: const Text('وسط'),
                      ),
                      OutlinedButton(
                        onPressed: () => provider.updateConfig(config.copyWith(verticalPosition: 0.85)),
                        child: const Text('أسفل'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Text Color Selection
                  const Text('ألوان النص', style: TextStyle(fontSize: 13, color: Colors.grey)),
                  const SizedBox(height: 8),
                  Wrap(
                    children: _colorPresets.map((colorHex) {
                      final isSelected = config.textColorHex == colorHex;
                      return GestureDetector(
                        onTap: () => provider.updateConfig(config.copyWith(textColorHex: colorHex)),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Color(colorHex),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected ? Colors.white : Colors.transparent,
                              width: 3,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Alignment Toggle (RTL / LTR)
                  SwitchListTile(
                    title: const Text('محاذاة النص من اليمين لليسار (RTL)'),
                    subtitle: const Text('موصى بها للغة العربية'),
                    value: config.isRtl,
                    onChanged: (val) {
                      provider.updateConfig(config.copyWith(isRtl: val));
                    },
                  ),

                  // Bilingual Subtitles Toggle
                  SwitchListTile(
                    title: const Text('عرض الترجمة المزدوجة (أصلية + مترجمة)'),
                    value: config.showBilingual,
                    onChanged: (val) {
                      provider.updateConfig(config.copyWith(showBilingual: val));
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSavePresetDialog(BuildContext context, AppProvider provider) {
    final controller = TextEditingController(text: provider.config.presetName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حفظ قالب التنسيق'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'اسم القالب'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              provider.updateConfig(provider.config.copyWith(presetName: controller.text));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم حفظ القالب بنجاح')),
              );
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}
