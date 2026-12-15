import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';

/// معلومة: كيف بينعمل رمز QR وكيف الكاميرا بتفهمه.
class QrInfoScreen extends StatelessWidget {
  const QrInfoScreen({super.key});

  static const _sections = <(IconData, String, String)>[
    (
      Icons.qr_code_2_rounded,
      'شو هو رمز QR؟',
      'مربع مليان مربعات صغيرة سودا وبيضا. كل مربع صغير بيمثّل رقم ثنائي: '
          'الأسود ١ والأبيض ٠. اخترعته شركة Denso Wave اليابانية سنة ١٩٩٤ '
          'عشان تتبّع قطع السيارات، واليوم صار بكل مكان.',
    ),
    (
      Icons.build_outlined,
      'كيف بينعمل؟',
      'النص أو الرابط بيتحوّل لسلسلة من ١ و٠، وبينضاف عليها معلومات احتياطية '
          'لتصحيح الأخطاء. بعدين بتترتّب جوّا المربع، وبينحط عليها "قناع" '
          'بيوزّع الأسود والأبيض بشكل متوازن عشان يسهل على الكاميرا تقراه.',
    ),
    (
      Icons.crop_free_rounded,
      'المربعات الثلاث الكبيرة',
      'اللي بالزوايا الثلاث هي علامات تحديد. بتحكي للكاميرا وين الرمز، '
          'وقدّيش حجمه، وكيف مايل، حتى لو صوّرته مقلوب أو من زاوية.',
    ),
    (
      Icons.center_focus_strong_outlined,
      'كيف الكاميرا بتفهمه؟',
      'بتلاقي المربعات الثلاث أول، بتعدّل الميلان، بتقسم الرمز لشبكة، '
          'وبتقرا كل مربع صغير إذا أسود أو أبيض. بعدين بتشيل القناع، '
          'بتصلّح أي غلط، وبترجّع النص الأصلي. كل هاد بأقل من ثانية.',
    ),
    (
      Icons.healing_outlined,
      'ليش بينقرا حتى لو انخدش؟',
      'بسبب تصحيح الأخطاء. الرمز ممكن ينقرا حتى لو راح منه لحد ٣٠٪ '
          'بأعلى مستوى، وعشان هيك في رموز عليها لوجو بالنص وبتضل شغّالة.',
    ),
    (
      Icons.inventory_2_outlined,
      'شو بيقدر يحمل؟',
      'روابط، نصوص، شبكات واي فاي، أرقام تلفون، إيميلات ومواقع. '
          'الرمز الواحد بيقدر يحمل لحد ٧٠٨٩ رقم، أو حوالي ٣ آلاف حرف.',
    ),
    (
      Icons.shield_outlined,
      'نصيحة أمان',
      'أي حدا بيقدر يعمل رمز لأي رابط. قبل ما تفتح رابط من رمز، اقرا '
          'الرابط وتأكد إنه للمكان الصح. رَمز بيوريك المحتوى قبل ما يفتحه.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
              child: Row(
                children: [
                  IconBtn(
                    icon: Icons.arrow_back_rounded,
                    label: 'رجوع',
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'كيف بيشتغل رمز QR؟',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                itemCount: _sections.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final (icon, title, body) = _sections[i];
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.s1,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.limeSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(icon, size: 22, color: AppColors.lime),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              Text(body,
                                  style: const TextStyle(
                                      color: AppColors.tx2,
                                      fontSize: 14,
                                      height: 1.6)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
