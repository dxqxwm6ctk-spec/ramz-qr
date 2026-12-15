import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/link_check.dart';
import '../data/settings.dart';
import '../l10n.dart';
import '../theme.dart';

Color linkRiskColor(LinkRisk l) => switch (l) {
      LinkRisk.safe => AppColors.ok,
      LinkRisk.caution => AppColors.warn,
      LinkRisk.danger => AppColors.danger,
    };

IconData linkRiskIcon(LinkRisk l) => switch (l) {
      LinkRisk.safe => Icons.verified_user_rounded,
      LinkRisk.caution => Icons.warning_amber_rounded,
      LinkRisk.danger => Icons.gpp_bad_rounded,
    };

/// بطاقة معاينة الرابط: اسم الموقع الحقيقي، القفل، وملاحظات الفحص.
class LinkReportCard extends StatelessWidget {
  final LinkReport report;
  final bool compact;
  const LinkReportCard({super.key, required this.report, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final c = linkRiskColor(report.level);
    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: c.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(linkRiskIcon(report.level), color: c, size: 22),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('الموقع الحقيقي', 'Real website'),
                      style: TextStyle(fontSize: 12, color: AppColors.mut)),
                  SizedBox(height: 2),
                  Row(children: [
                    Icon(
                        report.https
                            ? Icons.lock_rounded
                            : Icons.lock_open_rounded,
                        size: 15,
                        color: report.https ? AppColors.ok : AppColors.warn),
                    SizedBox(width: 5),
                    Flexible(
                      child: Text(report.site,
                          textDirection: TextDirection.ltr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.tx)),
                    ),
                  ]),
                ],
              ),
            ),
          ]),
          if (report.host != report.site && !compact) ...[
            SizedBox(height: 8),
            Text(report.host,
                textDirection: TextDirection.ltr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: AppColors.dim)),
          ],
          SizedBox(height: 10),
          Text(report.summary,
              style: TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w600, color: c)),
          for (final f in report.findings) ...[
            SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: EdgeInsets.only(top: 6),
                child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                        color: linkRiskColor(f.level), shape: BoxShape.circle)),
              ),
              SizedBox(width: 8),
              Expanded(
                  child: Text(f.text,
                      style: TextStyle(
                          fontSize: 13, height: 1.5, color: AppColors.tx2))),
            ]),
          ],
        ],
      ),
    );
  }
}

/// يفتح الرابط، وإذا فيه خطر وفحص الروابط شغّال بيسأل أول.
/// يرجّع true إذا انفتح.
Future<bool> openLinkSafely(BuildContext context, Uri uri) async {
  final isWeb = uri.scheme == 'http' || uri.scheme == 'https';
  if (isWeb && AppSettings.instance.linkCheck) {
    final report = checkLink(uri.toString());
    if (report != null && report.level != LinkRisk.safe) {
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(report.level == LinkRisk.danger
              ? tr('انتبه، الرابط مشبوه', 'Careful, this link looks unsafe')
              : tr('تأكد قبل ما تفتح', 'Check before opening')),
          content: SingleChildScrollView(
              child: LinkReportCard(report: report, compact: true)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(tr('لا تفتحه', "Don't open"))),
            TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(tr('افتحه على مسؤوليتي', 'Open anyway'),
                    style: TextStyle(color: AppColors.danger))),
          ],
        ),
      );
      if (go != true) return false;
    }
  }
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
