/// قائمة المواقع الرسمية (بنوك، جهات حكومية، اتصالات) على الجهاز.
///
/// كل نطاق هون تأكدنا منه (كانون الأول ٢٠٢٦). أي نطاق مش متأكدين منه
/// ما بنضيفه، لأن الغلط هون بيطلّع تحذير على موقع حقيقي أو العكس.
class OfficialSite {
  /// النطاق الرسمي (اسم الموقع الحقيقي، مثل arabbank.jo).
  final String domain;
  final String ar;
  final String en;

  /// كلمات مميزة للجهة: إذا ظهرت برابط على موقع ثاني بنحذّر.
  /// الكلمات الطويلة (٧ حروف أو أكثر) بندوّر عليها جوّا اسم الموقع،
  /// والقصيرة لازم تكون كلمة لحالها (مفصولة بنقطة أو شرطة).
  final List<String> tokens;

  /// نفحص إذا اسم موقع ثاني قريب كثير منه (حرف ناقص أو مبدّل).
  /// بنطفيه للأسماء العامة (orange، ahli…) حتى ما نزعج على مواقع عادية.
  final bool lookalike;

  const OfficialSite(this.domain, this.ar, this.en,
      {this.tokens = const [], this.lookalike = true});

  /// الجزء الأول من النطاق (arabbank من arabbank.jo).
  String get label => domain.split('.').first;
}

const officialSites = <OfficialSite>[
  // ---------------- بنوك الأردن ----------------
  OfficialSite('arabbank.jo', 'البنك العربي', 'Arab Bank',
      tokens: ['arabbank']),
  OfficialSite('arabbank.com', 'البنك العربي', 'Arab Bank',
      tokens: ['arabbank']),
  OfficialSite('hbtf.com', 'بنك الإسكان', 'Housing Bank', tokens: ['hbtf']),
  OfficialSite('bankofjordan.com', 'بنك الأردن', 'Bank of Jordan',
      tokens: ['bankofjordan']),
  OfficialSite('cab.jo', 'بنك القاهرة عمّان', 'Cairo Amman Bank',
      tokens: ['cairoamman'], lookalike: false),
  OfficialSite('capitalbank.jo', 'كابيتال بنك', 'Capital Bank'),
  OfficialSite('jkb.com', 'البنك الأردني الكويتي', 'Jordan Kuwait Bank',
      tokens: ['jkb'], lookalike: false),
  OfficialSite('ahli.com', 'البنك الأهلي الأردني', 'Jordan Ahli Bank',
      lookalike: false),
  OfficialSite('jordanislamicbank.com', 'البنك الإسلامي الأردني',
      'Jordan Islamic Bank',
      tokens: ['jordanislamic']),
  OfficialSite('safwabank.com', 'بنك صفوة الإسلامي', 'Safwa Islamic Bank',
      tokens: ['safwabank']),
  OfficialSite('iiabank.com.jo', 'البنك العربي الإسلامي الدولي',
      'Islamic International Arab Bank',
      tokens: ['iiabank']),
  OfficialSite('bankaletihad.com', 'بنك الاتحاد', 'Bank al Etihad',
      tokens: ['bankaletihad']),
  OfficialSite('ajib.com', 'بنك الاستثمار العربي الأردني',
      'Arab Jordan Investment Bank',
      tokens: ['ajib'], lookalike: false),
  OfficialSite('investbank.jo', 'البنك الاستثماري', 'INVESTBANK'),
  OfficialSite('jcbank.com.jo', 'البنك التجاري الأردني',
      'Jordan Commercial Bank',
      tokens: ['jcbank']),
  OfficialSite('bank-abc.com', 'بنك ABC', 'Bank ABC', lookalike: false),

  // ---------------- الدفع والفواتير بالأردن ----------------
  OfficialSite('jopacc.com', 'جوباك (كليك CliQ)', 'JoPACC (CliQ)',
      tokens: ['jopacc']),
  OfficialSite('efawateercom.jo', 'إي فواتيركم', 'eFAWATEERcom',
      tokens: ['fawateer']),

  // ---------------- الاتصالات بالأردن ----------------
  OfficialSite('zain.com', 'زين', 'Zain', lookalike: false),
  OfficialSite('orange.jo', 'أورنج الأردن', 'Orange Jordan',
      lookalike: false),
  OfficialSite('umniah.com', 'أمنية', 'Umniah', tokens: ['umniah']),

  // ---------------- السعودية ----------------
  OfficialSite('alrajhibank.com.sa', 'مصرف الراجحي', 'Al Rajhi Bank',
      tokens: ['alrajhi']),
  OfficialSite('alahli.com', 'البنك الأهلي السعودي', 'Saudi National Bank',
      tokens: ['alahli']),
  OfficialSite('riyadbank.com', 'بنك الرياض', 'Riyad Bank',
      tokens: ['riyadbank']),
  OfficialSite('alinma.com', 'مصرف الإنماء', 'Alinma Bank',
      tokens: ['alinma']),
  OfficialSite('sab.com', 'البنك السعودي الأول', 'Saudi Awwal Bank',
      lookalike: false),

  // ---------------- الإمارات ----------------
  OfficialSite('emiratesnbd.com', 'بنك الإمارات دبي الوطني', 'Emirates NBD',
      tokens: ['emiratesnbd']),
  OfficialSite('bankfab.com', 'بنك أبوظبي الأول', 'First Abu Dhabi Bank',
      tokens: ['bankfab']),
  OfficialSite('adcb.com', 'بنك أبوظبي التجاري', 'ADCB', tokens: ['adcb'],
      lookalike: false),
  OfficialSite('dib.ae', 'بنك دبي الإسلامي', 'Dubai Islamic Bank',
      lookalike: false),
  OfficialSite('mashreq.com', 'بنك المشرق', 'Mashreq',
      tokens: ['mashreqbank']),

  // ---------------- الكويت ----------------
  OfficialSite('nbk.com', 'بنك الكويت الوطني', 'National Bank of Kuwait',
      tokens: ['nbk'], lookalike: false),
  OfficialSite('kfh.com', 'بيت التمويل الكويتي', 'Kuwait Finance House',
      tokens: ['kfh'], lookalike: false),
  OfficialSite('bankboubyan.com', 'بنك بوبيان', 'Boubyan Bank',
      tokens: ['boubyan']),
  OfficialSite('e-gulfbank.com', 'بنك الخليج', 'Gulf Bank', lookalike: false),

  // ---------------- قطر ----------------
  OfficialSite('qnb.com', 'بنك قطر الوطني', 'QNB', tokens: ['qnb'],
      lookalike: false),
  OfficialSite('qib.com.qa', 'مصرف قطر الإسلامي', 'Qatar Islamic Bank',
      tokens: ['qib'], lookalike: false),
  OfficialSite('cbq.qa', 'البنك التجاري', 'Commercial Bank of Qatar',
      tokens: ['cbq'], lookalike: false),

  // ---------------- البحرين ----------------
  OfficialSite('nbbonline.com', 'بنك البحرين الوطني', 'National Bank of Bahrain',
      tokens: ['nbbonline']),
  OfficialSite('bbkonline.com', 'بنك البحرين والكويت', 'BBK',
      tokens: ['bbkonline']),

  // ---------------- عُمان ----------------
  OfficialSite('bankmuscat.com', 'بنك مسقط', 'Bank Muscat',
      tokens: ['bankmuscat']),
  OfficialSite('bankmuscat.om', 'بنك مسقط', 'Bank Muscat',
      tokens: ['bankmuscat']),
  OfficialSite('nbo.om', 'البنك الوطني العُماني', 'National Bank of Oman',
      lookalike: false),
  OfficialSite('bankdhofar.com', 'بنك ظفار', 'Bank Dhofar',
      tokens: ['bankdhofar']),
];

/// نهايات المواقع الحكومية الرسمية (التسجيل فيها محصور بالحكومات).
const govSuffixes = <String, (String, String)>{
  'gov.jo': ('الحكومة الأردنية', 'the Jordanian government'),
  'gov.sa': ('الحكومة السعودية', 'the Saudi government'),
  'gov.ae': ('حكومة الإمارات', 'the UAE government'),
  'gov.kw': ('الحكومة الكويتية', 'the Kuwaiti government'),
  'gov.qa': ('الحكومة القطرية', 'the Qatari government'),
  'gov.bh': ('حكومة البحرين', 'the Bahraini government'),
  'gov.om': ('الحكومة العُمانية', 'the Omani government'),
};

/// يرجّع الجهة الرسمية إذا [site] (اسم الموقع الحقيقي) واحد من القائمة.
OfficialSite? officialSiteFor(String site) {
  for (final o in officialSites) {
    if (o.domain == site) return o;
  }
  return null;
}

/// يرجّع نهاية الموقع الحكومي (gov.jo…) إذا [host] موقع حكومي رسمي.
String? govSuffixOf(String host) {
  for (final s in govSuffixes.keys) {
    if (host == s || host.endsWith('.$s')) return s;
  }
  return null;
}
