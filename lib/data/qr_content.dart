import '../l10n.dart';
import 'emv_qr.dart';
import 'invoice_qr.dart';
import 'qr_item.dart';
import 'secret_message.dart';

/// نتيجة تحليل نص الرمز.
class ParsedQr {
  final QrType type;
  final String title;
  final String display;

  /// رابط يمكن فتحه (إن وُجد).
  final Uri? openUri;

  /// نص مفيد للنسخ (الرابط، كلمة سر الواي فاي، الرقم…).
  final String copyText;

  /// تفاصيل رمز الدفع (لما النوع payment).
  final EmvPayment? payment;

  /// تفاصيل الفاتورة (لما النوع invoice).
  final InvoiceQr? invoice;

  const ParsedQr({
    required this.type,
    required this.title,
    required this.display,
    required this.copyText,
    this.openUri,
    this.payment,
    this.invoice,
  });
}

/// منصات السوشال ميديا (أسماء فقط، بدون شعارات).
class SocialNet {
  final String id;
  final String name;
  final String host;
  final String Function(String user) url;
  const SocialNet(this.id, this.name, this.host, this.url);

  static final all = [
    SocialNet('instagram', 'Instagram', 'instagram.com',
        (u) => 'https://instagram.com/$u'),
    SocialNet('x', 'X', 'x.com', (u) => 'https://x.com/$u'),
    SocialNet('tiktok', 'TikTok', 'tiktok.com',
        (u) => 'https://www.tiktok.com/@$u'),
    SocialNet('facebook', 'Facebook', 'facebook.com',
        (u) => 'https://facebook.com/$u'),
    SocialNet('snapchat', 'Snapchat', 'snapchat.com',
        (u) => 'https://www.snapchat.com/add/$u'),
    SocialNet('youtube', 'YouTube', 'youtube.com',
        (u) => 'https://youtube.com/@$u'),
    SocialNet('linkedin', 'LinkedIn', 'linkedin.com',
        (u) => 'https://linkedin.com/in/$u'),
    SocialNet('telegram', 'Telegram', 't.me', (u) => 'https://t.me/$u'),
    SocialNet('threads', 'Threads', 'threads.net',
        (u) => 'https://www.threads.net/@$u'),
    SocialNet('github', 'GitHub', 'github.com',
        (u) => 'https://github.com/$u'),
  ];

  static SocialNet byId(String id) =>
      all.firstWhere((s) => s.id == id, orElse: () => all.first);

  static SocialNet? byHost(String host) {
    final h = host.toLowerCase().replaceFirst(RegExp(r'^(www\.|m\.)'), '');
    for (final s in all) {
      if (h == s.host || (s.id == 'x' && h == 'twitter.com')) return s;
    }
    return null;
  }
}

/// تحويل الحقول التي يكتبها المستخدم إلى نص الرمز.
class QrContent {
  /// يرجّع نص الرمز، أو null إذا كان الحقل الرئيسي فاضي.
  ///
  /// الرسالة السرية بتنشفّر بشكل غير متزامن (SecretMessage.encrypt)، فهون
  /// بترجع null، وكمان الدفع والفاتورة لأنهم للمسح بس.
  static String? build(QrType type, Map<String, String> f) {
    String v(String k) => (f[k] ?? '').trim();
    final main = v('main');
    if (main.isEmpty) return null;
    switch (type) {
      case QrType.url:
        return main.contains('://') ? main : 'https://$main';
      case QrType.text:
      case QrType.product:
        return main;
      case QrType.secret:
      case QrType.payment:
      case QrType.invoice:
        return null;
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
      case QrType.sms:
        final msg = v('message');
        return msg.isEmpty ? 'SMSTO:$main' : 'SMSTO:$main:$msg';
      case QrType.whatsapp:
        final digits = main.replaceAll(RegExp(r'[^\d]'), '');
        final msg = v('message');
        return msg.isEmpty
            ? 'https://wa.me/$digits'
            : 'https://wa.me/$digits?text=${Uri.encodeComponent(msg)}';
      case QrType.social:
        final user = main
            .replaceFirst(RegExp(r'^@'), '')
            .replaceAll(RegExp(r'\s'), '');
        if (user.contains('://')) return user;
        return SocialNet.byId(v('network')).url(user);
      case QrType.event:
        final start = DateTime.tryParse(v('start'));
        final end = DateTime.tryParse(v('end'));
        final loc = v('location');
        return [
          'BEGIN:VEVENT',
          'SUMMARY:${_ics(main)}',
          if (start != null) 'DTSTART:${_icsDate(start)}',
          if (end != null) 'DTEND:${_icsDate(end)}',
          if (loc.isNotEmpty) 'LOCATION:${_ics(loc)}',
          'END:VEVENT',
        ].join('\n');
    }
  }

  static String _ics(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll(';', r'\;').replaceAll(',', r'\,');

  static String _icsDate(DateTime d) {
    String two(int x) => x.toString().padLeft(2, '0');
    return '${d.year}${two(d.month)}${two(d.day)}T${two(d.hour)}${two(d.minute)}00';
  }

  static DateTime? parseIcsDate(String s) {
    final m = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?')
        .firstMatch(s.trim());
    if (m == null) return null;
    int g(int i) => int.tryParse(m[i] ?? '') ?? 0;
    if (m[7] == 'Z') {
      return DateTime.utc(g(1), g(2), g(3), g(4), g(5), g(6)).toLocal();
    }
    return DateTime(g(1), g(2), g(3), g(4), g(5), g(6));
  }

  /// أمثلة تظهر في المعاينة قبل الكتابة.
  static String sample(QrType type) => switch (type) {
        QrType.url => 'https://example.com',
        QrType.text => tr('مرحبا من رَمز', 'Hello from Ramz'),
        QrType.wifi => 'WIFI:T:WPA;S:Home;P:12345678;;',
        QrType.contact => 'BEGIN:VCARD\nVERSION:3.0\nTEL:+962\nEND:VCARD',
        QrType.email => 'mailto:name@example.com',
        QrType.place => 'geo:31.9539,35.9106',
        QrType.sms => 'SMSTO:+962790000000',
        QrType.whatsapp => 'https://wa.me/962790000000',
        QrType.social => 'https://instagram.com/ramz',
        QrType.event => 'BEGIN:VEVENT\nSUMMARY:Ramz\nEND:VEVENT',
        QrType.product => '6291041500213',
        QrType.secret => SecretMessage.placeholder(''),
        QrType.payment => buildEmvPayload(const [
            ('00', '01'),
            ('01', '11'),
            ('52', '5812'),
            ('53', '400'),
            ('58', 'JO'),
            ('59', 'RAMZ CAFE'),
            ('60', 'AMMAN'),
          ]),
        QrType.invoice => buildZatcaQr(
            seller: 'Ramz',
            taxNumber: '300000000000003',
            timestamp: '2026-01-01T12:00:00Z',
            total: '115.00',
            tax: '15.00'),
      };

  static String _esc(String s) =>
      s.replaceAllMapped(RegExp(r'([\;,:"])'), (m) => '\\${m[1]}');

  /// تحليل نص ممسوح أو منشأ لمعرفة نوعه وكيف نعرضه.
  /// [format]: صيغة الرمز (للباركود الخطي).
  static ParsedQr parse(String raw, {String format = 'qrCode'}) {
    final s = raw.trim();
    final lower = s.toLowerCase();

    if (linearFormats.contains(format)) {
      final isProduct = RegExp(r'^\d{8,14}$').hasMatch(s) &&
          {'ean13', 'ean8', 'upcA', 'upcE'}.contains(format);
      return ParsedQr(
        type: QrType.product,
        title: isProduct
            ? tr('باركود منتج', 'Product barcode')
            : tr('باركود', 'Barcode'),
        display: '${formatLabel(format)} · $s',
        copyText: s,
        openUri: isProduct
            ? Uri.https('www.google.com', '/search', {'q': s})
            : null,
      );
    }

    // رسالة سرية من رَمز.
    if (s.startsWith(SecretMessage.prefix) && SecretMessage.looksLike(s)) {
      return ParsedQr(
        type: QrType.secret,
        title: tr('رسالة سرية', 'Secret message'),
        display: tr('مقفلة بكلمة سر', 'Locked with a password'),
        copyText: s,
      );
    }

    // رمز دفع EMVCo (Jo-QR / CliQ…): بنعرضه بس.
    if (s.startsWith('000201')) {
      final pay = EmvPayment.parse(s);
      if (pay != null) {
        final name = pay.displayName;
        return ParsedQr(
          type: QrType.payment,
          title: name.isEmpty ? tr('رمز دفع', 'Payment code') : name,
          display: pay.amountLabel ??
              tr('المبلغ بتدخله أنت', 'You enter the amount'),
          copyText: s,
          payment: pay,
        );
      }
    }

    if (lower.startsWith('wifi:')) {
      final ssid = _field(s, 'S') ?? '';
      final pass = _field(s, 'P') ?? '';
      final sec = _field(s, 'T') ?? '';
      final secLabel = sec.isEmpty || sec.toLowerCase() == 'nopass'
          ? tr('بدون كلمة سر', 'No password')
          : sec.toUpperCase();
      return ParsedQr(
        type: QrType.wifi,
        title: ssid.isEmpty ? tr('شبكة واي فاي', 'Wi-Fi network') : ssid,
        display: '${tr('واي فاي', 'Wi-Fi')} · $secLabel',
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
        title: (name?.isNotEmpty ?? false)
            ? name!
            : tr('جهة اتصال', 'Contact'),
        display: tel ?? tr('جهة اتصال', 'Contact'),
        copyText: tel ?? s,
        openUri: tel == null ? null : Uri(scheme: 'tel', path: tel),
      );
    }

    if (lower.startsWith('begin:vevent') || lower.startsWith('begin:vcalendar')) {
      String field(String k) {
        final m = RegExp('^$k(?:;[^:]*)?:(.*)\$',
                multiLine: true, caseSensitive: false)
            .firstMatch(s);
        return (m?[1] ?? '')
            .trim()
            .replaceAll(r'\,', ',')
            .replaceAll(r'\;', ';')
            .replaceAll(r'\\', r'\');
      }

      final title = field('SUMMARY');
      final start = parseIcsDate(field('DTSTART'));
      final loc = field('LOCATION');
      final when = start == null ? '' : eventDateLabel(start);
      return ParsedQr(
        type: QrType.event,
        title: title.isEmpty ? tr('حدث', 'Event') : title,
        display: [when, loc].where((e) => e.isNotEmpty).join(' · ').isEmpty
            ? tr('حدث بالتقويم', 'Calendar event')
            : [when, loc].where((e) => e.isNotEmpty).join(' · '),
        copyText: [title, when, loc].where((e) => e.isNotEmpty).join('\n'),
      );
    }

    if (lower.startsWith('tel:')) {
      final tel = s.substring(4);
      return ParsedQr(
        type: QrType.contact,
        title: tr('رقم هاتف', 'Phone number'),
        display: tel,
        copyText: tel,
        openUri: Uri(scheme: 'tel', path: tel),
      );
    }

    if (lower.startsWith('smsto:') || lower.startsWith('sms:')) {
      final body = s.substring(s.indexOf(':') + 1);
      final i = body.indexOf(RegExp(r'[:?]'));
      final number = i < 0 ? body : body.substring(0, i);
      var msg = i < 0 ? '' : body.substring(i + 1);
      if (msg.startsWith('body=')) msg = Uri.decodeComponent(msg.substring(5));
      return ParsedQr(
        type: QrType.sms,
        title: tr('رسالة إلى $number', 'Message to $number'),
        display: msg.isEmpty ? number : msg,
        copyText: msg.isEmpty ? number : msg,
        openUri: Uri(
            scheme: 'sms',
            path: number,
            query: msg.isEmpty ? null : 'body=${Uri.encodeComponent(msg)}'),
      );
    }

    if (lower.startsWith('mailto:') || lower.startsWith('matmsg:')) {
      final addr = lower.startsWith('mailto:')
          ? s.substring(7).split('?').first
          : (_field(s.substring(7), 'TO') ?? '');
      return ParsedQr(
        type: QrType.email,
        title: tr('بريد إلكتروني', 'Email'),
        display: addr,
        copyText: addr,
        openUri: Uri(scheme: 'mailto', path: addr),
      );
    }

    if (lower.startsWith('geo:')) {
      final coords = s.substring(4).split('?').first;
      return ParsedQr(
        type: QrType.place,
        title: tr('موقع على الخريطة', 'Map location'),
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
      final host = uri.host.toLowerCase();
      final isMap = (host.contains('google.') && uri.path.contains('map')) ||
          host.startsWith('maps.') ||
          host == 'goo.gl' && uri.path.startsWith('/maps');
      final short = shortUrl(s);
      if (isMap) {
        final q = uri.queryParameters['q'];
        return ParsedQr(
          type: QrType.place,
          title: (q?.isNotEmpty ?? false) ? q! : tr('موقع على الخريطة', 'Map location'),
          display: tr('موقع على الخريطة', 'Map location'),
          copyText: s,
          openUri: uri,
        );
      }
      if (host == 'wa.me' || host == 'api.whatsapp.com') {
        final number = host == 'wa.me'
            ? uri.pathSegments.firstOrNull ?? ''
            : uri.queryParameters['phone'] ?? '';
        final msg = uri.queryParameters['text'] ?? '';
        return ParsedQr(
          type: QrType.whatsapp,
          title: number.isEmpty
              ? tr('واتساب', 'WhatsApp')
              : tr('واتساب +$number', 'WhatsApp +$number'),
          display: msg.isEmpty ? short : msg,
          copyText: s,
          openUri: uri,
        );
      }
      final net = SocialNet.byHost(host);
      final segs = uri.pathSegments.where((p) => p.isNotEmpty).toList();
      if (net != null && segs.isNotEmpty && segs.length <= 2) {
        final user = segs.last.replaceFirst('@', '');
        return ParsedQr(
          type: QrType.social,
          title: '${net.name} · @$user',
          display: short,
          copyText: s,
          openUri: uri,
        );
      }
      return ParsedQr(
        type: QrType.url,
        title: host.replaceFirst(RegExp(r'^www\.'), ''),
        display: short,
        copyText: s,
        openUri: uri,
      );
    }

    // فاتورة إلكترونية (قراءة تجريبية).
    final inv = InvoiceQr.parse(s);
    if (inv != null) {
      return ParsedQr(
        type: QrType.invoice,
        title: inv.title,
        display: [
          tr('فاتورة إلكترونية', 'E-invoice'),
          if (inv.total != null) inv.total!,
        ].join(' · '),
        copyText: inv.summary(),
        invoice: inv,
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

/// تاريخ الحدث: ١٥/١٢/٢٠٢٦ · ٦:٠٠ م
String eventDateLabel(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  final ampm = d.hour < 12 ? tr('ص', 'AM') : tr('م', 'PM');
  final s = '${d.day}/${d.month}/${d.year} · $h:$m $ampm';
  if (isEn) return s;
  const ar = '٠١٢٣٤٥٦٧٨٩';
  return s.replaceAllMapped(RegExp(r'[0-9]'), (x) => ar[int.parse(x[0]!)]);
}
