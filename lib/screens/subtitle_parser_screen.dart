import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import '../providers/app_provider.dart';

class SubtitleParserScreen extends StatefulWidget {
  const SubtitleParserScreen({super.key});

  @override
  State<SubtitleParserScreen> createState() => _SubtitleParserScreenState();
}

class _SubtitleParserScreenState extends State<SubtitleParserScreen> {
  bool _isLoading = false;

  Future<void> _pickAndParseFile(BuildContext context) async {
    try {
      setState(() => _isLoading = true);
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['srt', 'vtt', 'txt'],
        withData: true,
      );

      if (result != null && result.files.single.bytes != null) {
        final fileBytes = result.files.single.bytes!;
        final fileName = result.files.single.name;
        final content = utf8.decode(fileBytes);

        if (!mounted) return;
        context.read<AppProvider>().loadSubtitleContent(content, fileName);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تحميل الملف بنجاح: $fileName')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ في قراءة الملف: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final cues = provider.currentCues;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مستعرض ملفات الترجمة'),
      ),
      body: Column(
        children: [
          // File Picker Header Card
          Container(
            padding: const EdgeInsets.all(16),
            color: const Color(0xFF1E293B),
            child: Row(
              children: [
                const Icon(Icons.insert_drive_file, color: Colors.cyan, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('الملف الحالي:', style: TextStyle(color: Colors.grey, fontSize: 12)),
                      Text(
                        provider.currentFileName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text('${cues.length} مقطع', style: const TextStyle(fontSize: 12, color: Colors.greenAccent)),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : () => _pickAndParseFile(context),
                  icon: _isLoading
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.upload_file),
                  label: const Text('استيراد ملف'),
                ),
              ],
            ),
          ),

          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                'قائمة المقاطع المزامنة:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ),

          // Cues List
          Expanded(
            child: cues.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'استورد ملف ترجمة (SRT أو VTT) لتشوف مقاطعه هنا.\nالترجمة اللحظية بتتحفظ في Download/MovieTranslator.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey, height: 1.5),
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: cues.length,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemBuilder: (context, index) {
                      final cue = cues[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Chip(
                                    label: Text('#${cue.index}', style: const TextStyle(fontSize: 11)),
                                    backgroundColor: Colors.indigo.withValues(alpha: 0.3),
                                    padding: EdgeInsets.zero,
                                  ),
                                  Text(
                                    '${cue.startTime.inMinutes}:${(cue.startTime.inSeconds % 60).toString().padLeft(2, '0')} ➔ ${cue.endTime.inMinutes}:${(cue.endTime.inSeconds % 60).toString().padLeft(2, '0')}',
                                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                cue.text,
                                style: const TextStyle(fontSize: 14, color: Colors.white70),
                              ),
                              if (cue.translatedText != null) ...[
                                const Divider(height: 12),
                                Text(
                                  cue.translatedText!,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.cyanAccent,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
