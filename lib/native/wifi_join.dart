import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// شو صار لما حاولنا نوصل على الشبكة.
enum WifiJoinStatus {
  /// انضمّينا أو كنا متصلين أصلًا (iOS).
  joined,

  /// انضافت الشبكة للجهاز (أندرويد ١٠ وأحدث): النظام بيتصل عليها لحاله.
  saved,

  /// المستخدم رفض أو سكّر نافذة النظام.
  cancelled,

  /// بيانات الشبكة غلط (اسم فاضي، كلمة سر قصيرة…).
  invalid,

  /// ما قدرنا نضيفها تلقائيًا: انسخ كلمة السر وافتح إعدادات الواي فاي.
  fallback,
}

class WifiJoinResult {
  final WifiJoinStatus status;

  /// تفاصيل تقنية للسجلات بس (مش للمستخدم).
  final String? detail;

  const WifiJoinResult(this.status, [this.detail]);

  bool get ok =>
      status == WifiJoinStatus.joined || status == WifiJoinStatus.saved;

  @override
  String toString() => 'WifiJoinResult(${status.name}, $detail)';
}

/// انضمام للواي فاي بضغطة، على القناة "ramz/wifi".
///
/// iOS: NEHotspotConfiguration (نافذة النظام "Join").
/// أندرويد ١١+: نافذة النظام "إضافة شبكة" (ACTION_WIFI_ADD_NETWORKS).
/// أندرويد ١٠: اقتراح شبكة (WifiNetworkSuggestion).
/// أندرويد ٩ وأقدم: WifiManager.addNetwork.
/// إذا ما زبط أي شي (أو ما في قناة، مثل الاختبارات) النتيجة [WifiJoinStatus.fallback].
class WifiJoin {
  WifiJoin._();

  static const MethodChannel _channel = MethodChannel('ramz/wifi');

  /// [security] من رمز الواي فاي: WPA (يشمل WPA2/WPA3) أو WEP أو nopass.
  static Future<WifiJoinResult> join({
    required String ssid,
    String? password,
    String security = 'WPA',
    bool hidden = false,
  }) async {
    final sec = normalizeSecurity(security, password);
    final pass = password ?? '';
    if (ssid.trim().isEmpty) {
      return const WifiJoinResult(WifiJoinStatus.invalid, 'empty ssid');
    }
    if (sec != 'nopass' && pass.isEmpty) {
      return const WifiJoinResult(WifiJoinStatus.invalid, 'missing password');
    }
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return const WifiJoinResult(WifiJoinStatus.fallback, 'platform');
    }
    try {
      final res = await _channel.invokeMethod<Object?>('join', <String, Object>{
        'ssid': ssid,
        'password': pass,
        'security': sec,
        'hidden': hidden,
      });
      return parseResult(res);
    } on MissingPluginException {
      return const WifiJoinResult(WifiJoinStatus.fallback, 'no channel');
    } on PlatformException catch (e) {
      return WifiJoinResult(WifiJoinStatus.fallback, '${e.code}: ${e.message}');
    }
  }

  /// يفتح إعدادات الواي فاي (أندرويد بس؛ Apple ما بتسمح نفتح صفحة الواي فاي
  /// مباشرة). يرجّع false إذا ما زبط أو على iOS.
  static Future<bool> openWifiSettings() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('openSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// WPA/WPA2/WPA3/SAE → WPA، WEP → WEP، وبدون كلمة سر → nopass.
  @visibleForTesting
  static String normalizeSecurity(String security, String? password) {
    final s = security.trim().toUpperCase();
    if (s == 'WEP') return 'WEP';
    if (s == 'NOPASS' || s == 'NONE' || s == 'OPEN') return 'nopass';
    if (s.isEmpty && (password ?? '').isEmpty) return 'nopass';
    return 'WPA';
  }

  /// النتيجة من الجانب الأصلي: {'status': 'joined'|'saved'|…, 'detail': …}
  @visibleForTesting
  static WifiJoinResult parseResult(Object? res) {
    if (res is! Map) return const WifiJoinResult(WifiJoinStatus.fallback);
    final status = WifiJoinStatus.values.asNameMap()[res['status']] ??
        WifiJoinStatus.fallback;
    final detail = res['detail'];
    return WifiJoinResult(status, detail is String ? detail : null);
  }
}

/// بيانات شبكة من نص رمز الواي فاي: WIFI:T:WPA;S:اسم;P:كلمة السر;H:true;;
class WifiCredentials {
  final String ssid;
  final String password;

  /// WPA أو WEP أو nopass.
  final String security;
  final bool hidden;

  const WifiCredentials({
    required this.ssid,
    this.password = '',
    this.security = 'WPA',
    this.hidden = false,
  });

  /// null إذا النص مش رمز واي فاي أو ما فيه اسم شبكة.
  static WifiCredentials? parse(String raw) {
    final t = raw.trim();
    if (t.length < 5 || t.substring(0, 5).toUpperCase() != 'WIFI:') return null;
    final fields = <String, String>{};
    final body = t.substring(5);
    var key = StringBuffer();
    var value = StringBuffer();
    var inValue = false;
    for (var i = 0; i < body.length; i++) {
      final c = body[i];
      if (c == r'\' && i + 1 < body.length) {
        (inValue ? value : key).write(body[++i]);
      } else if (!inValue && c == ':') {
        inValue = true;
      } else if (c == ';') {
        final k = key.toString().trim().toUpperCase();
        if (k.isNotEmpty && inValue) {
          fields.putIfAbsent(k, () => value.toString());
        }
        key = StringBuffer();
        value = StringBuffer();
        inValue = false;
      } else {
        (inValue ? value : key).write(c);
      }
    }
    final k = key.toString().trim().toUpperCase();
    if (k.isNotEmpty && inValue) fields.putIfAbsent(k, () => value.toString());

    final ssid = fields['S'] ?? '';
    if (ssid.isEmpty) return null;
    final pass = fields['P'] ?? '';
    return WifiCredentials(
      ssid: ssid,
      password: pass,
      security: WifiJoin.normalizeSecurity(fields['T'] ?? '', pass),
      hidden: (fields['H'] ?? '').toLowerCase() == 'true',
    );
  }
}
