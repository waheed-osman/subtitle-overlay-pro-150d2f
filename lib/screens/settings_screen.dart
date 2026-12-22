import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/languages.dart';
import '../providers/app_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final config = provider.config;
    final busy = provider.isRunning || provider.isPreparing;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإعدادات واللغات ونماذج الذكاء الاصطناعي'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'إعدادات لغات ونماذج الترجمة الفورية',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.indigoAccent),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              title: const Text('لغة الفيلم الأصلية'),
              subtitle: Text(langName(sourceLangs, config.sourceLang)),
              trailing: DropdownButton<String>(
                value: safeLang(sourceLangs, config.sourceLang, 'en'),
                underline: const SizedBox(),
                items: [
                  for (final l in sourceLangs)
                    DropdownMenuItem(value: l.code, child: Text(l.name)),
                ],
                onChanged: busy
                    ? null
                    : (val) {
                        if (val != null) {
                          provider.updateConfig(config.copyWith(sourceLang: val));
                        }
                      },
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('نموذج الترجمة الفورية المفضل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 8),
                  DropdownButton<String>(
                    value: config.translationModelId,
                    isExpanded: true,
                    underline: const SizedBox(),
                    items: [
                      for (final m in translationModels)
                        DropdownMenuItem(
                          value: m.id,
                          child: Text(m.name),
                        ),
                    ],
                    onChanged: busy
                        ? null
                        : (val) {
                            if (val != null) {
                              provider.updateConfig(config.copyWith(translationModelId: val));
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              title: const Text('لغة الترجمة العائمة'),
              subtitle: const Text('العربية حصرياً (أفضل دقة سينمائية)'),
              trailing: Chip(
                label: const Text('العربية'),
                backgroundColor: Colors.indigo.withValues(alpha: 0.3),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'يتيح لك التطبيق اختيار أكثر من نموذج للترجمة الفورية (مثل نموذج الشبكات العصبية الفائق أو نموذج السينما المتقدم) '
              'لتحسين دقة الصياغة والسرعة حسب نوع الفيلم. يتم الترجمة والتحويل إلى العربية حصرياً.',
              style: TextStyle(color: Colors.grey, fontSize: 12, height: 1.5),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'عن التطبيق',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.indigoAccent),
          ),
          const SizedBox(height: 12),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'مترجم الأفلام الفوري الاحترافي',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'بيسمع صوت الفيلم من الموبايل، ويترجمه لحظيًا بأكثر من خيار لنموذج الذكاء الاصطناعي باللغة العربية على شاشتك بأيقونة عائمة، '
                    'ويحفظ الترجمة في ملف SRT باسم الفيلم. كل المعالجة على الجهاز ومجانية.',
                    style: TextStyle(color: Colors.grey, fontSize: 13, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
