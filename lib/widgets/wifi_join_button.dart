import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import '../native/wifi_join.dart';
import '../theme.dart';
import 'common.dart';

/// زر "اتصل بالشبكة" لبطاقة نتيجة الواي فاي.
///
/// بيطلب من النظام يضيف الشبكة (نافذة النظام بتطلع للمستخدم). إذا ما زبط
/// بينسخ كلمة السر وبيفتح إعدادات الواي فاي (على أندرويد).
class WifiJoinButton extends StatefulWidget {
  final String ssid;
  final String? password;

  /// WPA أو WEP أو nopass (زي حقل T في رمز الواي فاي).
  final String security;
  final bool hidden;

  const WifiJoinButton({
    super.key,
    required this.ssid,
    this.password,
    this.security = 'WPA',
    this.hidden = false,
  });

  /// من نص الرمز نفسه (WIFI:T:WPA;S:…;P:…;;). null إذا مش رمز واي فاي.
  static WifiJoinButton? fromQrData(String raw, {Key? key}) {
    final c = WifiCredentials.parse(raw);
    if (c == null) return null;
    return WifiJoinButton(
      key: key,
      ssid: c.ssid,
      password: c.password,
      security: c.security,
      hidden: c.hidden,
    );
  }

  @override
  State<WifiJoinButton> createState() => _WifiJoinButtonState();
}

class _WifiJoinButtonState extends State<WifiJoinButton> {
  bool _busy = false;

  Future<void> _join() async {
    if (_busy) return;
    setState(() => _busy = true);
    HapticFeedback.selectionClick();
    try {
      final r = await WifiJoin.join(
        ssid: widget.ssid,
        password: widget.password,
        security: widget.security,
        hidden: widget.hidden,
      );
      if (!mounted) return;
      switch (r.status) {
        case WifiJoinStatus.joined:
          showToast(context,
              tr('اتصلت بـ ${widget.ssid}', 'Connected to ${widget.ssid}'));
        case WifiJoinStatus.saved:
          showToast(
              context,
              tr('انضافت الشبكة، وجوالك رح يتصل عليها',
                  'Network added. Your phone will connect to it'));
        case WifiJoinStatus.cancelled:
          break;
        case WifiJoinStatus.invalid:
          showToast(
              context,
              tr('بيانات الشبكة بالرمز ناقصة أو غلط',
                  'The network details in this code are missing or wrong'));
        case WifiJoinStatus.fallback:
          await _fallback();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// ما قدرنا نضيفها تلقائيًا: ننسخ كلمة السر ونفتح إعدادات الواي فاي.
  Future<void> _fallback() async {
    final pass = widget.password ?? '';
    if (pass.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: pass));
    }
    final opened = await WifiJoin.openWifiSettings();
    if (!mounted) return;
    final copied = pass.isNotEmpty;
    final String msg;
    if (opened) {
      msg = copied
          ? tr('نسخنا كلمة السر. اختار ${widget.ssid} والصقها',
              'Password copied. Pick ${widget.ssid} and paste it')
          : tr('اختار ${widget.ssid} من القائمة',
              'Pick ${widget.ssid} from the list');
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      msg = copied
          ? tr('نسخنا كلمة السر. افتح الإعدادات ← Wi-Fi واختار ${widget.ssid}',
              'Password copied. Open Settings › Wi-Fi and pick ${widget.ssid}')
          : tr('افتح الإعدادات ← Wi-Fi واختار ${widget.ssid}',
              'Open Settings › Wi-Fi and pick ${widget.ssid}');
    } else {
      msg = copied
          ? tr('نسخنا كلمة السر. افتح إعدادات الواي فاي واختار ${widget.ssid}',
              'Password copied. Open your Wi-Fi settings and pick ${widget.ssid}')
          : tr('افتح إعدادات الواي فاي واختار ${widget.ssid}',
              'Open your Wi-Fi settings and pick ${widget.ssid}');
    }
    showToast(context, msg);
  }

  @override
  Widget build(BuildContext context) {
    final label = tr('اتصل بالشبكة', 'Join network');
    return Tap(
      onTap: _busy ? null : _join,
      semanticLabel: label,
      child: Container(
        height: 52,
        padding: EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: AppColors.limeSoft,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.limeLine),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: _busy
                  ? CircularProgressIndicator(
                      strokeWidth: 2, color: AppColors.accent)
                  : Icon(Icons.wifi_rounded, size: 20, color: AppColors.accent),
            ),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.tx,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
