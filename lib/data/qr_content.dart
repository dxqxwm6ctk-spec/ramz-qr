import 'qr_item.dart';

/// نتيجة تحليل نص الرمز.
class ParsedQr {
  final QrType type;
  final String title;
  final String display;

  /// رابط يمكن فتحه (إن وُجد).
  final Uri? openUri;

  /// نص مفيد للنسخ (الرابط، كلمة سر الواي فاي، الرقم…).
  final String copyText;

  const ParsedQr({
    required this.type,
    required this.title,
    required this.display,
    required this.copyText,
    this.openUri,
  });
}

/// تحويل الحقول التي يكتبها المستخدم إلى نص الرمز.
class QrContent {
  /// يرجّع نص الرمز، أو null إذا كان الحقل الرئيسي فاضي.
  static String? build(QrType type, Map<String, String> f) {
    String v(String k) => (f[k] ?? '').trim();
    final main = v('main');
    if (main.isEmpty) return null;
    switch (type) {
      case QrType.url:
        return main.contains('://') ? main : 'https://$main';
      case QrType.text:
        return main;
      case QrType.wifi:
        final sec = v('security').isEmpty ? 'WPA' : v('security');
        final pass = v('password');
        final b = StringBuffer('WIFI:T:$sec;S:${_esc(main)};');
        if (sec != 'nopass' && pass.isNotEmpty) b.write('P:${_esc(pass)};');
        b.write(';');
        return b.toString();
      case QrType.contact:
        final name = v('name');
        return [
          'BEGIN:VCARD',
          'VERSION:3.0',
          if (name.isNotEmpty) 'FN:$name',
          if (name.isNotEmpty) 'N:$name;;;;',
          'TEL:$main',
          'END:VCARD',
        ].join('\n');
      case QrType.email:
        return 'mailto:$main';
      case QrType.place:
        final geo =
            RegExp(r'^\s*(-?\d+(?:\.\d+)?)\s*[,،]\s*(-?\d+(?:\.\d+)?)\s*$')
                .firstMatch(main);
        if (geo != null) return 'geo:${geo[1]},${geo[2]}';
        return 'https://maps.google.com/?q=${Uri.encodeComponent(main)}';
    }
  }

  /// أمثلة تظهر في المعاينة قبل الكتابة.
  static String sample(QrType type) => switch (type) {
        QrType.url => 'https://example.com',
        QrType.text => 'مرحبا من رَمز',
        QrType.wifi => 'WIFI:T:WPA;S:Home;P:12345678;;',
        QrType.contact => 'BEGIN:VCARD\nVERSION:3.0\nTEL:+962\nEND:VCARD',
        QrType.email => 'mailto:name@example.com',
        QrType.place => 'geo:31.9539,35.9106',
      };

  static String _esc(String s) =>
      s.replaceAllMapped(RegExp(r'([\;,:"])'), (m) => '\\${m[1]}');

  /// تحليل نص ممسوح أو منشأ لمعرفة نوعه وكيف نعرضه.
  static ParsedQr parse(String raw) {
    final s = raw.trim();
    final lower = s.toLowerCase();

    if (lower.startsWith('wifi:')) {
      final ssid = _field(s, 'S') ?? '';
      final pass = _field(s, 'P') ?? '';
      final sec = _field(s, 'T') ?? '';
      final secLabel = sec.isEmpty || sec.toLowerCase() == 'nopass'
          ? 'بدون كلمة سر'
          : sec.toUpperCase();
      return ParsedQr(
        type: QrType.wifi,
        title: ssid.isEmpty ? 'شبكة واي فاي' : ssid,
        display: 'واي فاي · $secLabel',
        copyText: pass.isNotEmpty ? pass : ssid,
      );
    }

    if (lower.startsWith('begin:vcard') || lower.startsWith('mecard:')) {
      String? name;
      String? tel;
      for (final line in s.split(RegExp(r'[\r\n]+'))) {
        final l = line.toUpperCase();
        if (l.startsWith('FN:') || l.startsWith('FN;')) {
          name = line.substring(line.indexOf(':') + 1).trim();
        } else if (l.startsWith('TEL')) {
          tel = line.substring(line.indexOf(':') + 1).trim();
        }
      }
      if (lower.startsWith('mecard:')) {
        name = _field(s.substring(7), 'N')?.replaceAll(',', ' ');
        tel = _field(s.substring(7), 'TEL');
      }
      return ParsedQr(
        type: QrType.contact,
        title: (name?.isNotEmpty ?? false) ? name! : 'جهة اتصال',
        display: tel ?? 'جهة اتصال',
        copyText: tel ?? s,
        openUri: tel == null ? null : Uri(scheme: 'tel', path: tel),
      );
    }

    if (lower.startsWith('tel:')) {
      final tel = s.substring(4);
      return ParsedQr(
        type: QrType.contact,
        title: 'رقم هاتف',
        display: tel,
        copyText: tel,
        openUri: Uri(scheme: 'tel', path: tel),
      );
    }

    if (lower.startsWith('mailto:') || lower.startsWith('matmsg:')) {
      final addr = lower.startsWith('mailto:')
          ? s.substring(7).split('?').first
          : (_field(s.substring(7), 'TO') ?? '');
      return ParsedQr(
        type: QrType.email,
        title: 'بريد إلكتروني',
        display: addr,
        copyText: addr,
        openUri: Uri(scheme: 'mailto', path: addr),
      );
    }

    if (lower.startsWith('geo:')) {
      final coords = s.substring(4).split('?').first;
      return ParsedQr(
        type: QrType.place,
        title: 'موقع على الخريطة',
        display: coords,
        copyText: coords,
        openUri: Uri.tryParse(s),
      );
    }

    final uri = Uri.tryParse(s);
    final isWeb = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    if (isWeb) {
      final isMap =
          (uri.host.contains('google.') && uri.path.contains('map')) ||
              uri.host.startsWith('maps.') ||
              uri.host == 'goo.gl' && uri.path.startsWith('/maps');
      final short = shortUrl(s);
      if (isMap) {
        final q = uri.queryParameters['q'];
        return ParsedQr(
          type: QrType.place,
          title: (q?.isNotEmpty ?? false) ? q! : 'موقع على الخريطة',
          display: 'موقع على الخريطة',
          copyText: s,
          openUri: uri,
        );
      }
      return ParsedQr(
        type: QrType.url,
        title: uri.host.replaceFirst(RegExp(r'^www\.'), ''),
        display: short,
        copyText: s,
        openUri: uri,
      );
    }

    final firstLine = s.split('\n').first;
    return ParsedQr(
      type: QrType.text,
      title:
          firstLine.length > 32 ? '${firstLine.substring(0, 32)}…' : firstLine,
      display: s.length > 60 ? '${s.substring(0, 60)}…' : s,
      copyText: s,
    );
  }

  /// example.com/menu بدل https://www.example.com/menu/
  static String shortUrl(String url) {
    var s = url.replaceFirst(RegExp(r'^[a-zA-Z]+://'), '');
    s = s.replaceFirst(RegExp(r'^www\.'), '');
    if (s.endsWith('/')) s = s.substring(0, s.length - 1);
    return s;
  }

  /// قراءة حقل من صيغة WIFI:/MECARD: مع مراعاة الهروب بـ \
  static String? _field(String s, String key) {
    final re = RegExp('(?:^|[:;])$key:((?:\\\\.|[^;])*)', caseSensitive: false);
    final m = re.firstMatch(s);
    if (m == null) return null;
    return m[1]!.replaceAllMapped(RegExp(r'\\(.)'), (x) => x[1]!);
  }
}
