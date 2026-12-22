import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppProvider>().refreshPermissions();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<AppProvider>().refreshPermissions();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('الصلاحيات وإعداد التراكب'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'التطبيق محتاج صلاحيتين عشان يشتغل: العرض فوق التطبيقات الأخرى (للأيقونة والترجمة)، والتقاط صوت الفيلم.',
            style: TextStyle(color: Colors.grey, height: 1.4),
          ),
          const SizedBox(height: 20),
          if (!provider.nativeSupported)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'تنبيه: التقاط صوت الفيلم بيحتاج أندرويد 10 أو أحدث.',
                  style: TextStyle(color: Colors.orangeAccent),
                ),
              ),
            ),
          _permCard(
            icon: Icons.layers,
            title: 'الظهور فوق التطبيقات الأخرى',
            granted: provider.hasOverlayPermission,
            okText: 'مفعّلة وجاهزة',
            noText: 'مطلوبة لعرض الأيقونة والترجمة',
            onGrant: provider.openOverlaySettings,
          ),
          const SizedBox(height: 12),
          _permCard(
            icon: Icons.mic,
            title: 'التقاط الصوت والإشعارات',
            granted: provider.hasAudioPermission,
            okText: 'مفعّلة للترجمة الحية',
            noText: 'مطلوبة لسماع صوت الفيلم',
            onGrant: provider.requestAudio,
          ),
          const SizedBox(height: 30),
          FilledButton.icon(
            onPressed: () async {
              await provider.refreshPermissions();
              if (!context.mounted) return;
              final ok = provider.hasOverlayPermission && provider.hasAudioPermission;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(ok
                      ? 'كل الصلاحيات جاهزة'
                      : 'لسه فيه صلاحية ناقصة، اضغط «منح» جنب اللي باللون البرتقالي'),
                ),
              );
            },
            icon: const Icon(Icons.check_circle),
            label: const Text('التحقق من جاهزية النظام'),
          ),
        ],
      ),
    );
  }

  Widget _permCard({
    required IconData icon,
    required String title,
    required bool granted,
    required String okText,
    required String noText,
    required VoidCallback onGrant,
  }) {
    final color = granted ? Colors.greenAccent : Colors.orangeAccent;
    return Card(
      child: ListTile(
        leading: Icon(icon, color: color, size: 32),
        title: Text(title),
        subtitle: Text(granted ? okText : noText, style: TextStyle(color: color)),
        trailing: granted
            ? const Icon(Icons.check_circle, color: Colors.greenAccent)
            : FilledButton(onPressed: onGrant, child: const Text('منح')),
      ),
    );
  }
}
