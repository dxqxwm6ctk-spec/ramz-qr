import '../l10n.dart';

/// مستوى خطورة الرابط.
enum LinkRisk { safe, caution, danger }

class LinkFinding {
  final LinkRisk level;
  final String text;
  const LinkFinding(this.level, this.text);
}

/// نتيجة فحص الرابط (كلها على الجهاز، بدون إنترنت).
class LinkReport {
  final Uri uri;

  /// اسم الموقع الحقيقي (مثلاً example.com).
  final String site;

  /// الجزء الكامل من اسم المضيف (مثلاً menu.shop.example.com).
  final String host;
  final bool https;
  final List<LinkFinding> findings;

  const LinkReport({
    required this.uri,
    required this.site,
    required this.host,
    required this.https,
    required this.findings,
  });

  LinkRisk get level {
    var l = LinkRisk.safe;
    for (final f in findings) {
      if (f.level.index > l.index) l = f.level;
    }
    return l;
  }

  String get summary => switch (level) {
        LinkRisk.safe => tr('ما لقينا شي مقلق بالرابط',
            'Nothing worrying found in this link'),
        LinkRisk.caution => tr('انتبه قبل ما تفتحه', 'Be careful before opening'),
        LinkRisk.danger => tr('الرابط مشبوه', 'This link looks suspicious'),
      };
}

/// خدمات تقصير الروابط: ما بتبيّن وين الرابط رايح فعلًا.
const _shorteners = {
  'bit.ly', 'bitly.com', 'tinyurl.com', 't.co', 'goo.gl', 'ow.ly', 'is.gd',
  'buff.ly', 'cutt.ly', 'rebrand.ly', 'shorturl.at', 'rb.gy', 't.ly', 's.id',
  'tiny.cc', 'bl.ink', 'lnkd.in', 'qrco.de', 'v.gd', 'shorte.st', 'adf.ly',
  'tr.im', 'x.co', 'soo.gd', 'clck.ru', 'surl.li', 'urlz.fr', 'u.to',
  'qr.net', 'linktr.ee', 'shor.by', 'bit.do', 'mcaf.ee', 'tiny.one',
  'short.io', 'shorturl.com', 'gg.gg', 'trib.al', 'db.tt', 'go2l.ink',
};

/// امتدادات عناوين كثير بتنستخدم بالاحتيال، أو بتشبه أسماء ملفات.
const _riskyTlds = {
  'zip', 'mov', 'tk', 'ml', 'ga', 'cf', 'gq', 'xyz', 'top', 'click', 'link',
  'country', 'kim', 'work', 'rest', 'loan', 'download', 'review', 'support',
  'icu', 'cam', 'quest', 'buzz', 'monster',
};

/// ملفات ممكن تثبّت برامج على الجهاز.
const _riskyFiles = [
  '.apk', '.exe', '.msi', '.bat', '.scr', '.dmg', '.pkg', '.ipa',
  '.mobileconfig', '.jar', '.vbs', '.cmd', '.ps1',
];

/// كلمات بتنستخدم بروابط سرقة الحسابات لما تكون بغير موقعها.
const _lureWords = [
  'login', 'signin', 'verify', 'account', 'secure', 'update', 'wallet',
  'bank', 'password', 'confirm', 'unlock', 'billing',
];

/// مواقع معروفة بتنقلد كثير (نحذّر إذا اسمها مكتوب بمكان غلط).
const _brands = [
  'paypal', 'apple', 'icloud', 'google', 'microsoft', 'facebook', 'instagram',
  'whatsapp', 'amazon', 'netflix', 'binance', 'aramex', 'dhl', 'fedex',
];

/// نهايات من مقطعين (co.uk، com.jo…) حتى نعرف اسم الموقع الحقيقي.
const _twoPartSuffixes = {
  'co.uk', 'org.uk', 'ac.uk', 'gov.uk', 'com.au', 'net.au', 'org.au',
  'co.jp', 'co.kr', 'co.in', 'co.nz', 'co.za', 'com.br', 'com.mx', 'com.tr',
  'com.cn', 'com.hk', 'com.sg', 'com.my', 'com.eg', 'com.sa', 'net.sa',
  'gov.sa', 'edu.sa', 'org.sa', 'com.jo', 'gov.jo', 'edu.jo', 'org.jo',
  'net.jo', 'com.kw', 'com.qa', 'com.bh', 'com.om', 'com.lb', 'com.iq',
  'com.ps', 'com.sy', 'com.ly', 'com.tn', 'co.ma', 'com.ae', 'gov.ae',
  'ac.ae', 'co.ae', 'net.ae', 'org.ae', 'edu.eg', 'gov.eg', 'org.eg',
  'com.pk', 'com.ng', 'com.ar', 'com.co', 'co.id', 'co.il', 'com.ua',
};

/// يرجّع اسم الموقع الحقيقي من اسم المضيف.
String registrableDomain(String host) {
  final h = host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
  if (_isIp(h)) return h;
  final parts = h.split('.');
  if (parts.length <= 2) return h;
  final last2 = parts.sublist(parts.length - 2).join('.');
  if (_twoPartSuffixes.contains(last2) && parts.length >= 3) {
    return parts.sublist(parts.length - 3).join('.');
  }
  return last2;
}

bool _isIp(String h) =>
    RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(h) ||
    h.startsWith('[') ||
    (h.contains(':') && RegExp(r'^[0-9a-f:]+$').hasMatch(h));

/// فحص رابط بدون ما نفتحه أو نتصل بأي خدمة.
LinkReport? checkLink(String raw) {
  final s = raw.trim();
  final uri = Uri.tryParse(s.contains('://') ? s : 'https://$s');
  if (uri == null || uri.host.isEmpty) return null;
  final host = uri.host.toLowerCase();
  final site = registrableDomain(host);
  final https = uri.scheme == 'https';
  final out = <LinkFinding>[];
  void add(LinkRisk l, String ar, String en) => out.add(LinkFinding(l, tr(ar, en)));

  if (uri.scheme == 'http') {
    add(LinkRisk.caution, 'الاتصال مش مشفّر (http): لا تكتب كلمات سر أو بيانات بطاقة.',
        'The connection is not encrypted (http): don\'t enter passwords or card details.');
  } else if (uri.scheme != 'https') {
    add(LinkRisk.caution, 'نوع الرابط غير معتاد (${uri.scheme}).',
        'Unusual link type (${uri.scheme}).');
  }
  if (_shorteners.contains(host) || _shorteners.contains(site)) {
    add(LinkRisk.caution, 'رابط مختصر: ما بيبيّن وين رايح فعلًا قبل ما ينفتح.',
        'Shortened link: it hides where it really goes until it opens.');
  }
  if (_isIp(host)) {
    add(LinkRisk.danger, 'الرابط رقم IP بدل اسم موقع، وهاد نادر بالمواقع الموثوقة.',
        'The link uses a raw IP address instead of a site name, which trusted sites rarely do.');
  }
  if (host.split('.').any((p) => p.startsWith('xn--'))) {
    add(LinkRisk.danger, 'اسم الموقع فيه حروف مموّهة ممكن تقلّد موقع ثاني.',
        'The site name uses look-alike characters that can imitate another site.');
  }
  if (uri.userInfo.isNotEmpty) {
    add(LinkRisk.danger, 'في جزء قبل علامة @ بيحاول يخبّي الموقع الحقيقي.',
        'There is a part before an @ sign that hides the real site.');
  }
  if (uri.hasPort && uri.port != 80 && uri.port != 443) {
    add(LinkRisk.caution, 'الرابط بيستخدم منفذ غير معتاد (${uri.port}).',
        'The link uses an unusual port (${uri.port}).');
  }
  final tld = host.split('.').last;
  if (_riskyTlds.contains(tld)) {
    add(LinkRisk.caution, 'نهاية الموقع (.$tld) كثير بتنستخدم بروابط مزعجة أو مزيّفة.',
        'This ending (.$tld) is often used by spammy or fake sites.');
  }
  final path = uri.path.toLowerCase();
  for (final ext in _riskyFiles) {
    if (path.endsWith(ext)) {
      add(LinkRisk.danger, 'الرابط بينزّل ملف ($ext) ممكن يثبّت برنامج على جهازك.',
          'The link downloads a file ($ext) that can install software on your device.');
      break;
    }
  }
  final sub = host.length > site.length
      ? host.substring(0, host.length - site.length)
      : '';
  for (final b in _brands) {
    if (sub.contains(b) || (path.contains(b) && !site.contains(b))) {
      if (!site.startsWith('$b.')) {
        add(LinkRisk.danger,
            'كلمة "$b" موجودة بالرابط بس الموقع الحقيقي $site، ممكن يكون تقليد.',
            '"$b" appears in the link but the real site is $site; it may be an imitation.');
        break;
      }
    }
  }
  final lures = _lureWords.where((w) => sub.contains(w)).toList();
  if (lures.isNotEmpty) {
    add(LinkRisk.caution, 'اسم الموقع فيه كلمات مثل "${lures.first}" بتنستخدم لسرقة الحسابات.',
        'The site name contains words like "${lures.first}" used in account-stealing links.');
  }
  if (host.split('.').length > 5 || host.length > 60) {
    add(LinkRisk.caution, 'اسم الموقع طويل ومعقّد بشكل غريب.',
        'The site name is unusually long and complex.');
  }
  if (RegExp(r'-{2,}|\d{5,}').hasMatch(site)) {
    add(LinkRisk.caution, 'اسم الموقع فيه أرقام أو شرطات كثير.',
        'The site name has many digits or dashes.');
  }
  return LinkReport(
      uri: uri, site: site, host: host, https: https, findings: out);
}
