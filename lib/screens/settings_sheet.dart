import 'package:flutter/material.dart';

import '../data/history_store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'qr_info_screen.dart';

/// نافذة الإعدادات (تفتح من زر الترس في شاشة المسح).
Future<void> showSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (context) => ListenableBuilder(
      listenable: HistoryStore.instance,
      builder: (context, _) {
        final store = HistoryStore.instance;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الإعدادات',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: store.vibrate,
                  onChanged: store.setVibrate,
                  activeThumbColor: AppColors.onLime,
                  activeTrackColor: AppColors.lime,
                  title: const Text('اهتزاز عند المسح'),
                  subtitle: const Text('يهتز الجوال لما يلاقي رمز',
                      style: TextStyle(color: AppColors.mut)),
                ),
                const Divider(color: AppColors.line),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.delete_outline_rounded,
                      color: AppColors.danger),
                  title: const Text('مسح السجل كله',
                      style: TextStyle(color: AppColors.danger)),
                  subtitle: Text(
                    store.items.isEmpty
                        ? 'السجل فاضي'
                        : 'فيه ${arDigits(store.items.length)} عنصر',
                    style: const TextStyle(color: AppColors.mut),
                  ),
                  onTap: store.items.isEmpty
                      ? null
                      : () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(
                              title: const Text('مسح السجل؟'),
                              content: const Text(
                                  'رح تنحذف كل الرموز المحفوظة، وما بنقدر نرجعها.'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(c, false),
                                  child: const Text('إلغاء',
                                      style: TextStyle(color: AppColors.tx2)),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(c, true),
                                  child: const Text('امسح',
                                      style:
                                          TextStyle(color: AppColors.danger)),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            await store.clear();
                            if (context.mounted) {
                              showToast(context, 'انمسح السجل');
                            }
                          }
                        },
                ),
                const Divider(color: AppColors.line),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.lightbulb_outline_rounded,
                      color: AppColors.lime),
                  title: const Text('كيف بيشتغل رمز QR؟'),
                  subtitle: const Text('كيف بينعمل وكيف الكاميرا بتفهمه',
                      style: TextStyle(color: AppColors.mut)),
                  onTap: () {
                    final nav = Navigator.of(context);
                    nav.pop();
                    nav.push(MaterialPageRoute<void>(
                        builder: (_) => const QrInfoScreen()));
                  },
                ),
                const Divider(color: AppColors.line),
                const SizedBox(height: 8),
                const Row(
                  children: [
                    RamzLogo(size: 28),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('رَمز · الإصدار ١٫٠',
                              style: TextStyle(color: AppColors.mut)),
                          SizedBox(height: 2),
                          Text('المطوّر: Alhasan Farag',
                              style: TextStyle(
                                  color: AppColors.mut, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
