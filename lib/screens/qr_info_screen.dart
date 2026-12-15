import 'package:flutter/material.dart';

import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// معلومة: كيف بينعمل رمز QR وكيف الكاميرا بتفهمه.
class QrInfoScreen extends StatelessWidget {
  const QrInfoScreen({super.key});

  static List<(IconData, String, String)> get _sections => [
        (
          Icons.qr_code_2_rounded,
          tr('شو هو رمز QR؟', 'What is a QR code?'),
          tr(
              'مربع مليان مربعات صغيرة سودا وبيضا. كل مربع صغير بيمثّل رقم ثنائي: '
                  'الأسود ١ والأبيض ٠. اخترعته شركة Denso Wave اليابانية سنة ١٩٩٤ '
                  'عشان تتبّع قطع السيارات، واليوم صار بكل مكان.',
              'A square full of tiny black and white squares. Each small square is '
                  'a binary digit: black is 1 and white is 0. The Japanese company '
                  'Denso Wave invented it in 1994 to track car parts, and today it is everywhere.'),
        ),
        (
          Icons.build_outlined,
          tr('كيف بينعمل؟', 'How is it made?'),
          tr(
              'النص أو الرابط بيتحوّل لسلسلة من ١ و٠، وبينضاف عليها معلومات احتياطية '
                  'لتصحيح الأخطاء. بعدين بتترتّب جوّا المربع، وبينحط عليها "قناع" '
                  'بيوزّع الأسود والأبيض بشكل متوازن عشان يسهل على الكاميرا تقراه.',
              'The text or link becomes a string of 1s and 0s, plus backup data for '
                  'fixing errors. It is then laid out inside the square, and a "mask" '
                  'spreads black and white evenly so the camera can read it easily.'),
        ),
        (
          Icons.crop_free_rounded,
          tr('المربعات الثلاث الكبيرة', 'The three big squares'),
          tr(
              'اللي بالزوايا الثلاث هي علامات تحديد. بتحكي للكاميرا وين الرمز، '
                  'وقدّيش حجمه، وكيف مايل، حتى لو صوّرته مقلوب أو من زاوية.',
              'The ones in three corners are position markers. They tell the camera '
                  'where the code is, how big it is and how it is tilted, even upside down or at an angle.'),
        ),
        (
          Icons.center_focus_strong_outlined,
          tr('كيف الكاميرا بتفهمه؟', 'How does the camera read it?'),
          tr(
              'بتلاقي المربعات الثلاث أول، بتعدّل الميلان، بتقسم الرمز لشبكة، '
                  'وبتقرا كل مربع صغير إذا أسود أو أبيض. بعدين بتشيل القناع، '
                  'بتصلّح أي غلط، وبترجّع النص الأصلي. كل هاد بأقل من ثانية.',
              'It finds the three squares first, straightens the tilt, splits the code '
                  'into a grid and reads each small square as black or white. Then it removes '
                  'the mask, fixes any errors and gets the original text back, all in under a second.'),
        ),
        (
          Icons.healing_outlined,
          tr('ليش بينقرا حتى لو انخدش؟', 'Why does it work even when scratched?'),
          tr(
              'بسبب تصحيح الأخطاء. الرمز ممكن ينقرا حتى لو راح منه لحد ٣٠٪ '
                  'بأعلى مستوى، وعشان هيك في رموز عليها لوجو بالنص وبتضل شغّالة.',
              'Because of error correction. At the highest level a code can still be read '
                  'with up to 30% missing, which is why codes with a logo in the middle still work.'),
        ),
        (
          Icons.inventory_2_outlined,
          tr('شو بيقدر يحمل؟', 'What can it hold?'),
          tr(
              'روابط، نصوص، شبكات واي فاي، أرقام تلفون، إيميلات ومواقع. '
                  'الرمز الواحد بيقدر يحمل لحد ٧٠٨٩ رقم، أو حوالي ٣ آلاف حرف.',
              'Links, text, Wi-Fi networks, phone numbers, emails and locations. '
                  'One code can hold up to 7,089 digits, or about 3,000 letters.'),
        ),
        (
          Icons.shield_outlined,
          tr('نصيحة أمان', 'Safety tip'),
          tr(
              'أي حدا بيقدر يعمل رمز لأي رابط. قبل ما تفتح رابط من رمز، اقرا '
                  'الرابط وتأكد إنه للمكان الصح. رَمز بيوريك المحتوى قبل ما يفتحه.',
              'Anyone can make a code for any link. Before opening a link from a code, '
                  'read it and make sure it goes to the right place. Ramz shows you the content before opening it.'),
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
              padding: EdgeInsets.fromLTRB(20, 24, 20, 10),
              child: Row(
                children: [
                  IconBtn(
                    icon: Icons.arrow_back_rounded,
                    label: tr('رجوع', 'Back'),
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      tr('كيف بيشتغل رمز QR؟', 'How QR codes work'),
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
                padding: EdgeInsets.fromLTRB(20, 8, 20, 28),
                itemCount: _sections.length,
                separatorBuilder: (_, __) => SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final (icon, title, body) = _sections[i];
                  return Container(
                    padding: EdgeInsets.all(16),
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
                          child: Icon(icon, size: 22, color: AppColors.accent),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title,
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600)),
                              SizedBox(height: 6),
                              Text(body,
                                  style: TextStyle(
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
