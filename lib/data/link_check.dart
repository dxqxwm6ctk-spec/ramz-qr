import '../l10n.dart';
import 'official_sites.dart';

export 'official_sites.dart' show OfficialSite, officialSites;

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

  /// الجهة الرسمية إذا الرابط على موقعها الحقيقي.
  final OfficialSite? official;

  /// الجهة اللي الرابط شكله بقلّدها (إن وُجدت).
  final OfficialSite? imitates;

  /// موقع حكومي رسمي (gov.jo…).
  final bool government;

  const LinkReport({
    required this.uri,
    required this.site,
    required this.host,
    required this.https,
    required this.findings,
    this.official,
    this.imitates,
    this.government = false,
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

/// ملفات تطبيقات (البنوك ما بتبعثها بروابط).
const _appFiles = ['.apk', '.xapk', '.apks', '.apkm', '.ipa', '.exe', '.msi'];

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
  'gov.kw', 'edu.kw', 'org.kw', 'net.kw', 'gov.qa', 'edu.qa', 'org.qa',
  'net.qa', 'gov.bh', 'edu.bh', 'org.bh', 'net.bh', 'gov.om', 'edu.om',
  'org.om', 'net.om', 'co.om', 'med.sa', 'sch.sa', 'mil.jo', 'sch.jo',
  'name.jo', 'mil.ae', 'sch.ae',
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
  // Uri بيحوّل الحروف غير الإنجليزية لـ %XX، فبنرجّعها حتى نفحصها.
  var host = uri.host.toLowerCase();
  if (host.contains('%')) {
    try {
      host = Uri.decodeComponent(host).toLowerCase();
    } catch (_) {}
  }
  final site = registrableDomain(host);
  final https = uri.scheme == 'https';
  final out = <LinkFinding>[];
  void add(LinkRisk l, String ar, String en) => out.add(LinkFinding(l, tr(ar, en)));

  // ---- درع الاحتيال: المواقع الرسمية والتقليد ----
  final official = officialSiteFor(site);
  final gov = govSuffixOf(host);
  final shield = fraudShield(host, site);
  final imitates = official == null && gov == null ? shield.imitates : null;
  if (official != null) {
    add(LinkRisk.safe, 'الموقع الرسمي لـ ${official.ar}',
        'The official site of ${official.en}');
  } else if (gov != null) {
    final g = govSuffixes[gov]!;
    add(LinkRisk.safe, 'موقع حكومي رسمي (.$gov) تابع لـ${g.$1}',
        'An official government site (.$gov) of ${g.$2}');
  } else {
    out.addAll(shield.findings);
  }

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
  final query = uri.query.toLowerCase();
  final appExt = _appFiles.where((e) =>
      path.endsWith(e) ||
      RegExp('${RegExp.escape(e)}(?:\$|[&#])').hasMatch(query));
  if (appExt.isNotEmpty) {
    add(LinkRisk.danger, 'رابط بنزّل تطبيق (${appExt.first})، والبنوك ما بتبعث تطبيقات بروابط. نزّل التطبيقات من المتجر بس.',
        'This link downloads an app (${appExt.first}). Banks don\'t send apps through links; only install apps from the store.');
  } else {
    for (final ext in _riskyFiles) {
      if (path.endsWith(ext)) {
        add(LinkRisk.danger, 'الرابط بينزّل ملف ($ext) ممكن يثبّت برنامج على جهازك.',
            'The link downloads a file ($ext) that can install software on your device.');
        break;
      }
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
  if (lures.isNotEmpty && official == null && gov == null) {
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
    uri: uri,
    site: site,
    host: host,
    https: https,
    findings: out,
    official: official,
    imitates: imitates,
    government: gov != null,
  );
}

// ---------------------------------------------------------------------------
// درع الاحتيال: بيكشف المواقع اللي بتقلّد بنوك وجهات رسمية (كله على الجهاز).

class ShieldResult {
  final List<LinkFinding> findings;
  final OfficialSite? imitates;
  const ShieldResult(this.findings, this.imitates);
}

/// يفحص [host] (اسم المضيف كامل) و[site] (الموقع الحقيقي) ضد قائمة
/// المواقع الرسمية. ما بيرجّع شي للمواقع الرسمية نفسها.
ShieldResult fraudShield(String host, String site) {
  final out = <LinkFinding>[];
  OfficialSite? imitates;
  void add(String ar, String en) =>
      out.add(LinkFinding(LinkRisk.danger, tr(ar, en)));
  void imitation(OfficialSite o, String ar, String en) {
    if (imitates != null) return;
    imitates = o;
    add(ar, en);
  }

  if (officialSiteFor(site) != null || govSuffixOf(host) != null) {
    return const ShieldResult([], null);
  }

  // (ج) حروف مموّهة: punycode أو حروف من لغة ثانية بتشبه الإنجليزي.
  final labels = host.split('.');
  final decoded = [
    for (final l in labels)
      l.startsWith('xn--') ? (punycodeDecode(l.substring(4)) ?? l) : l
  ];
  final hasPuny = labels.any((l) => l.startsWith('xn--'));
  final hasLookalikeScript = decoded.any(_hasConfusableScript);
  final mixed = decoded.any(_mixesScripts);
  final siteLabel = site.split('.').first;
  final decodedSiteLabel = siteLabel.startsWith('xn--')
      ? (punycodeDecode(siteLabel.substring(4)) ?? siteLabel)
      : siteLabel;

  // (أ) اسم جهة رسمية مكتوب جوّا موقع ثاني.
  final flatHost = decoded.join('.');
  final words = flatHost.split(RegExp(r'[.\-_]+')).toSet();
  final squashed = flatHost.replaceAll(RegExp(r'[\-_]'), '');
  for (final o in officialSites) {
    for (final t in o.tokens) {
      final hit = t.length >= 7 ? squashed.contains(t) : words.contains(t);
      if (hit) {
        imitation(
            o,
            'شكله بقلّد موقع ${o.ar} بس مش موقعه الحقيقي. الموقع الرسمي ${o.domain}',
            'It looks like ${o.en}\'s site, but it isn\'t their real site. The official site is ${o.domain}');
        break;
      }
    }
    if (imitates != null) break;
  }

  // (ب) و(ج) اسم الموقع قريب كثير من اسم رسمي (حرف ناقص، 0 بدل o…).
  if (imitates == null) {
    final cand = decodedSiteLabel;
    final skeletons = _skeletons(cand);
    for (final o in officialSites) {
      final label = o.label;
      if (cand == label) continue;
      final sameShape = skeletons.contains(label.replaceAll('-', ''));
      var near = false;
      if (!sameShape && o.lookalike && label.length >= 5) {
        final limit = label.length >= 8 ? 2 : 1;
        final flat = cand.replaceAll('-', '');
        near = (flat.length - label.length).abs() <= limit &&
            editDistance(flat, label.replaceAll('-', '')) <= limit;
      }
      if (sameShape || near) {
        imitation(
            o,
            'اسم الموقع قريب كثير من ${o.domain} (${o.ar}) بس مش هو. شكله بقلّد موقع ${o.ar}.',
            'The name is very close to ${o.domain} (${o.en}) but isn\'t it. It looks like an imitation of ${o.en}.');
        break;
      }
    }
  }

  if (hasLookalikeScript || mixed) {
    add('اسم الموقع فيه حروف من لغة ثانية بتشبه الحروف الإنجليزية، وهاي حيلة معروفة لتقليد المواقع.',
        'The site name mixes in letters from another alphabet that look like English ones, a known trick to imitate sites.');
  } else if (hasPuny) {
    add('اسم الموقع فيه حروف مموّهة ممكن تقلّد موقع ثاني.',
        'The site name uses look-alike characters that can imitate another site.');
  }

  // (د) تقليد المواقع الحكومية (gov-jo.com، govjo.net، gov.jo.example.com…).
  const cc = 'jo|sa|ae|kw|qa|bh|om';
  final govLike = RegExp('gov[-_.]?($cc)(?=[.\\-_0-9]|\$)').firstMatch(flatHost) ??
      RegExp('(?:^|[.\\-_])($cc)[-_]?gov(?=[.\\-_0-9]|\$)').firstMatch(flatHost);
  if (govLike != null) {
    final code = govLike[1]!;
    final g = govSuffixes['gov.$code']!;
    add('شكله بقلّد موقع حكومي (gov.$code) بس مش موقع حكومي حقيقي. مواقع ${g.$1} الحقيقية بتنتهي بـ .gov.$code',
        'It looks like a government site (gov.$code) but isn\'t one. Real sites of ${g.$2} end with .gov.$code');
  }

  return ShieldResult(out, imitates);
}

/// مسافة التعديل (مع تبديل حرفين متجاورين كخطوة وحدة).
int editDistance(String a, String b) {
  final n = a.length, m = b.length;
  if (n == 0) return m;
  if (m == 0) return n;
  final d = List.generate(n + 1, (i) => List<int>.filled(m + 1, 0));
  for (var i = 0; i <= n; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= m; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var v = d[i - 1][j] + 1;
      if (d[i][j - 1] + 1 < v) v = d[i][j - 1] + 1;
      if (d[i - 1][j - 1] + cost < v) v = d[i - 1][j - 1] + cost;
      if (i > 1 &&
          j > 1 &&
          a[i - 1] == b[j - 2] &&
          a[i - 2] == b[j - 1] &&
          d[i - 2][j - 2] + 1 < v) {
        v = d[i - 2][j - 2] + 1;
      }
      d[i][j] = v;
    }
  }
  return d[n][m];
}

/// حروف كيريلية ويونانية بتشبه حروف إنجليزية.
const _confusables = {
  'а': 'a', 'в': 'b', 'е': 'e', 'ё': 'e', 'к': 'k', 'м': 'm', 'н': 'h',
  'о': 'o', 'р': 'p', 'с': 'c', 'т': 't', 'у': 'y', 'х': 'x', 'ѕ': 's',
  'і': 'i', 'ї': 'i', 'ј': 'j', 'ԁ': 'd', 'ԛ': 'q', 'ԝ': 'w', 'ɡ': 'g',
  'ո': 'n', 'ս': 'u', 'ⅼ': 'l', 'ӏ': 'l', 'α': 'a', 'β': 'b', 'ε': 'e',
  'ι': 'i', 'κ': 'k', 'ν': 'v', 'ο': 'o', 'ρ': 'p', 'τ': 't', 'υ': 'u',
  'χ': 'x', 'ω': 'w', 'ı': 'i',
};

bool _hasConfusableScript(String s) =>
    s.runes.any((r) => (r >= 0x0370 && r <= 0x03FF) || (r >= 0x0400 && r <= 0x052F)) ||
    s.split('').any(_confusables.containsKey);

/// هل الجزء فيه حروف إنجليزية مع حروف من لغة ثانية بنفس الوقت؟
bool _mixesScripts(String label) {
  final latin = RegExp(r'[a-z]').hasMatch(label);
  final other = label.runes.any((r) => r > 0x7F && String.fromCharCode(r).toLowerCase() != String.fromCharCode(r).toUpperCase() ||
      (r >= 0x0600 && r <= 0x06FF));
  return latin && other;
}

/// أشكال الاسم بعد تحويل الحروف المموّهة (0→o، 1→l، rn→m…).
Set<String> _skeletons(String label) {
  var s = label.toLowerCase().replaceAll(RegExp(r'[\-_]'), '');
  s = s.split('').map((c) => _confusables[c] ?? c).join();
  s = s
      .replaceAll('0', 'o')
      .replaceAll('3', 'e')
      .replaceAll('5', 's')
      .replaceAll('rn', 'm')
      .replaceAll('vv', 'w');
  return {s.replaceAll('1', 'l'), s.replaceAll('1', 'i')};
}

/// يفك ترميز punycode (RFC 3492) لجزء واحد بدون "xn--". يرجّع null إذا غلط.
String? punycodeDecode(String input) {
  const base = 36, tMin = 1, tMax = 26, skew = 38, damp = 700;
  int adapt(int delta, int numPoints, bool first) {
    delta = first ? delta ~/ damp : delta ~/ 2;
    delta += delta ~/ numPoints;
    var k = 0;
    while (delta > ((base - tMin) * tMax) ~/ 2) {
      delta ~/= base - tMin;
      k += base;
    }
    return k + (base - tMin + 1) * delta ~/ (delta + skew);
  }

  int digit(int c) {
    if (c >= 0x30 && c <= 0x39) return c - 22; // 0-9 → 26-35
    if (c >= 0x41 && c <= 0x5A) return c - 0x41;
    if (c >= 0x61 && c <= 0x7A) return c - 0x61;
    return -1;
  }

  final out = <int>[];
  final dash = input.lastIndexOf('-');
  if (dash > 0) {
    for (final c in input.substring(0, dash).codeUnits) {
      if (c >= 0x80) return null;
      out.add(c);
    }
  }
  var n = 128, i = 0, bias = 72;
  var pos = dash > 0 ? dash + 1 : 0;
  try {
    while (pos < input.length) {
      final oldi = i;
      var w = 1;
      for (var k = base;; k += base) {
        if (pos >= input.length) return null;
        final d = digit(input.codeUnitAt(pos++));
        if (d < 0) return null;
        i += d * w;
        final t = k <= bias ? tMin : (k >= bias + tMax ? tMax : k - bias);
        if (d < t) break;
        w *= base - t;
        if (i > 0x10FFFF * 64) return null;
      }
      bias = adapt(i - oldi, out.length + 1, oldi == 0);
      n += i ~/ (out.length + 1);
      i %= out.length + 1;
      if (n > 0x10FFFF) return null;
      out.insert(i, n);
      i++;
    }
    return String.fromCharCodes(out);
  } catch (_) {
    return null;
  }
}
