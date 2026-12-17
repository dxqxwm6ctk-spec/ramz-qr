import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/history_store.dart';
import '../data/pro.dart';
import '../data/qr_content.dart';
import '../data/qr_item.dart';
import '../data/secret_message.dart';
import '../l10n.dart';
import '../native/capture_guard.dart';
import '../theme.dart';
import '../widgets/color_picker.dart';
import '../widgets/common.dart';
import '../widgets/design_gallery.dart';
import '../widgets/qr_view.dart';
import '../widgets/social_badge.dart';
import 'paywall_screen.dart';
import 'result_screen.dart';

/// معلومات الحقل الرئيسي لكل نوع.
class _TypeField {
  final String label;
  final String hint;
  final TextInputType keyboard;
  final TextDirection? dir;
  const _TypeField(this.label, this.hint, this.keyboard, this.dir);
}

_TypeField _fieldFor(QrType t) => switch (t) {
      QrType.url => _TypeField(tr('الرابط', 'Link'), 'https://',
          TextInputType.url, TextDirection.ltr),
      QrType.text => _TypeField(
          tr('النص', 'Text'),
          tr('اكتب رسالتك هنا', 'Type your message'),
          TextInputType.multiline,
          null),
      QrType.wifi => _TypeField(
          tr('اسم الشبكة', 'Network name'),
          tr('اسم الشبكة (SSID)', 'Network name (SSID)'),
          TextInputType.text,
          null),
      QrType.contact => _TypeField(tr('رقم الهاتف', 'Phone number'), '+962',
          TextInputType.phone, TextDirection.ltr),
      QrType.email => _TypeField(tr('البريد الإلكتروني', 'Email address'),
          'name@example.com', TextInputType.emailAddress, TextDirection.ltr),
      QrType.place => _TypeField(
          tr('العنوان أو الإحداثيات', 'Address or coordinates'),
          tr('عمّان، الأردن', 'Amman, Jordan'),
          TextInputType.text,
          null),
      QrType.sms => _TypeField(tr('رقم الهاتف', 'Phone number'),
          '+962 7X XXX XXXX', TextInputType.phone, TextDirection.ltr),
      QrType.whatsapp => _TypeField(
          tr('رقم واتساب مع رمز الدولة', 'WhatsApp number with country code'),
          '+962 7X XXX XXXX',
          TextInputType.phone,
          TextDirection.ltr),
      QrType.event => _TypeField(
          tr('اسم الحدث', 'Event title'),
          tr('مثلًا: حفلة تخرّج', 'e.g. Graduation party'),
          TextInputType.text,
          null),
      QrType.social => _TypeField(
          tr('اسم المستخدم أو الرابط', 'Username or link'),
          '@username',
          TextInputType.url,
          TextDirection.ltr),
      QrType.links => _TypeField(
          tr('اسمك أو اسم مشروعك', 'Your name or business'),
          tr('مثلًا: مقهى رَمز', 'e.g. Ramz Café'),
          TextInputType.text,
          null),
      QrType.product => _TypeField(tr('الرقم', 'Number'), '6291041500213',
          TextInputType.number, TextDirection.ltr),
      QrType.secret => _TypeField(
          tr('الرسالة السرية', 'Secret message'),
          tr('اكتب رسالتك، ما حدا بيقرأها بدون كلمة السر',
              'Type your message; nobody reads it without the password'),
          TextInputType.multiline,
          null),
      // الدفع والفاتورة للمسح بس، ما بيظهروا بشاشة الإنشاء.
      QrType.payment ||
      QrType.invoice =>
        _TypeField(tr('النص', 'Text'), '', TextInputType.text, null),
    };

/// الأنواع اللي بنقدر ننشئها (الباركود الخطي للمسح فقط).
final _types = [
  for (final t in QrType.values)
    if (t.canCreate) t
];

/// تبويبات قسم التصميم.
enum _DesignTab { templates, colors, shapes, logo, frame }

extension on _DesignTab {
  String get label => switch (this) {
        _DesignTab.templates => tr('قوالب', 'Templates'),
        _DesignTab.colors => tr('الألوان', 'Colours'),
        _DesignTab.shapes => tr('الأشكال', 'Shapes'),
        _DesignTab.logo => tr('الشعار', 'Logo'),
        _DesignTab.frame => tr('الإطار والنص', 'Frame & text'),
      };

  IconData get icon => switch (this) {
        _DesignTab.templates => Icons.auto_awesome_mosaic_rounded,
        _DesignTab.colors => Icons.palette_outlined,
        _DesignTab.shapes => Icons.category_outlined,
        _DesignTab.logo => Icons.image_outlined,
        _DesignTab.frame => Icons.crop_free_rounded,
      };
}

/// نصوص جاهزة للإطار.
List<String> _captionPresets() => isEn
    ? const [
        'Scan me',
        'Scan to pay',
        'Menu',
        'Wi-Fi',
        'Follow us',
        "Bet you can't resist scanning this",
        'امسحني',
      ]
    : const [
        'امسحني',
        'امسح للدفع',
        'المنيو',
        'الواي فاي',
        'تابعنا',
        'بعرف فضولك ما بيسمح لك ما تمسحه',
        'Scan me',
      ];

/// يصلّح ألوان التصميم حتى يصير سهل المسح: نقاط غامقة على خلفية فاتحة.
QrStyle fixScanContrast(QrStyle s) {
  final inverted = s.fg.computeLuminance() > s.bg.computeLuminance();
  var bg = inverted ? s.fg : s.bg;
  if (bg.computeLuminance() < 0.55) {
    final h = HSLColor.fromColor(bg);
    bg = h
        .withLightness(0.96)
        .withSaturation(math.min(h.saturation, 0.6))
        .toColor();
  }
  Color dark(Color c) {
    var h = HSLColor.fromColor(c);
    var out = c;
    while (contrastRatio(out, bg) < 4.5 && h.lightness > 0.02) {
      h = h.withLightness(math.max(0, h.lightness - 0.05));
      out = h.toColor();
    }
    return contrastRatio(out, bg) < 4.5 ? const Color(0xFF0D1014) : out;
  }

  var r = s.copyWith(
    fg: dark(inverted ? s.bg : s.fg),
    bg: bg,
    fg2: () => s.fg2 == null ? null : dark(s.fg2!),
    eye: () => s.eye == null ? null : dark(s.eye!),
  );
  if (scanWarning(r) != null) {
    r = r.copyWith(
      fg: const Color(0xFF0D1014),
      bg: const Color(0xFFFFFFFF),
      fg2: () => null,
      eye: () => null,
    );
  }
  return r;
}

/// شاشة إنشاء رمز جديد (أو تعديل رمز موجود).
///
/// داخل تبويب الشاشة الرئيسية نمرّر [onBack]. بدونه الشاشة صفحة مستقلة
/// (Scaffold خاص فيها وزر الرجوع يسكّرها).
class CreateScreen extends StatefulWidget {
  /// زر الرجوع (في التبويب يرجع لشاشة المسح).
  final VoidCallback? onBack;

  /// للتعديل: نبدأ من رمز موجود.
  final QrItem? initial;

  /// نوع المحتوى اللي نبدأ فيه (من شاشة الأدوات مثلًا).
  final QrType? startType;

  /// نفتح معرض القوالب أول ما تفتح الشاشة.
  final bool openTemplates;

  const CreateScreen({
    super.key,
    this.onBack,
    this.initial,
    this.startType,
    this.openTemplates = false,
  });

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends State<CreateScreen> {
  QrType _type = QrType.url;
  QrStyle _style = const QrStyle();

  /// القالب المختار (null إذا عدّل المستخدم بعده أو ما اختار).
  String? _designId = 'classic';
  _DesignTab _tab = _DesignTab.templates;

  String _security = 'WPA';
  String _network = SocialNet.all.first.id;

  /// روابط بطاقة "روابطي": المنصة وحقل الكتابة.
  final List<(String, TextEditingController)> _links = [];
  DateTime? _start;
  DateTime? _end;
  String? _error;

  /// إذا رجع المستخدم من "رمزك جاهز" للتعديل، نعدّل نفس العنصر بدل ما نضيف جديد.
  String? _editingId;

  final _main = TextEditingController();
  final _title = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _message = TextEditingController();
  final _location = TextEditingController();
  final _caption = TextEditingController();
  final _confirm = TextEditingController();

  /// شغّالين على تشفير الرسالة السرية.
  bool _busy = false;

  bool get _standalone => widget.onBack == null;
  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final it = widget.initial;
    if (it != null) {
      _type = it.type;
      _style = it.style;
      _designId = null;
      final f = it.fields;
      _main.text = f['main'] ?? '';
      _title.text = it.title;
      _password.text = f['password'] ?? '';
      _name.text = f['name'] ?? '';
      _message.text = f['message'] ?? '';
      _location.text = f['location'] ?? '';
      _security = f['security'] ?? 'WPA';
      _network = SocialNet.byId(f['network'] ?? '').id;
      for (final l in LinkEntry.decode(f['links'])) {
        _links.add((l.network, _linkCtl(l.value)));
      }
      _start = DateTime.tryParse(f['start'] ?? '');
      _end = DateTime.tryParse(f['end'] ?? '');
    } else if (widget.startType != null && widget.startType != QrType.product) {
      _type = widget.startType!;
    }
    if (_links.isEmpty) {
      _links.add(('instagram', _linkCtl('')));
      _links.add(('whatsapp', _linkCtl('')));
    }
    _caption.text = _style.caption;
    for (final c in [_main, _password, _name, _message, _location, _confirm]) {
      c.addListener(_changed);
    }
    _caption.addListener(_captionChanged);
    if (widget.openTemplates) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openGallery();
      });
    }
  }

  @override
  void didUpdateWidget(CreateScreen old) {
    super.didUpdateWidget(old);
    final t = widget.startType;
    if (t != null && t != old.startType && t != QrType.product) {
      _setType(t);
    }
    if (widget.openTemplates && !old.openTemplates) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openGallery();
      });
    }
  }

  void _changed() => setState(() => _error = null);

  TextEditingController _linkCtl(String text) =>
      TextEditingController(text: text)..addListener(_changed);

  static const _maxLinks = 8;

  void _captionChanged() {
    final text = _caption.text;
    if (text == _style.caption) return;
    setState(() {
      var s = _style.copyWith(caption: text);
      // بدون إطار النص ما بيبين، فنختار "نص تحت" تلقائيًا.
      if (text.trim().isNotEmpty && s.frame == FrameStyle.none) {
        s = s.copyWith(frame: FrameStyle.label);
      }
      _style = s;
      _designId = null;
    });
  }

  @override
  void dispose() {
    for (final c in [
      _main,
      _title,
      _password,
      _name,
      _message,
      _location,
      _caption,
      _confirm
    ]) {
      c.dispose();
    }
    for (final l in _links) {
      l.$2.dispose();
    }
    super.dispose();
  }

  void _setType(QrType t) {
    setState(() {
      if (_type != t) {
        _main.clear();
        if (_type == QrType.secret || t == QrType.secret) {
          _password.clear();
          _confirm.clear();
        }
      }
      _type = t;
      _error = null;
    });
  }

  /// يغيّر التصميم ويلغي اختيار القالب.
  void _restyle(QrStyle s) => setState(() {
        _style = s;
        _designId = null;
      });

  void _applyDesign(QrDesign d) {
    setState(() {
      _style = _style.applyTemplate(d.style);
      _designId = d.id;
    });
    if (_caption.text != _style.caption) _caption.text = _style.caption;
  }

  Future<void> _openGallery() async {
    final d = await showDesignGallerySheet(context, selected: _designId);
    if (d != null && mounted) {
      _applyDesign(d);
      setState(() => _tab = _DesignTab.templates);
    }
  }

  /// الحقول اللي بتنحفظ بالسجل. الرسالة السرية ما بنحفظ نصها ولا كلمة سرها.
  Map<String, String> get _values => {
        if (_type != QrType.secret) 'main': _main.text,
        if (_type == QrType.wifi) 'password': _password.text,
        if (_type == QrType.wifi) 'security': _security,
        if (_type == QrType.contact) 'name': _name.text,
        if (_type == QrType.sms || _type == QrType.whatsapp)
          'message': _message.text,
        if (_type == QrType.event && _start != null)
          'start': _start!.toIso8601String(),
        if (_type == QrType.event && _end != null)
          'end': _end!.toIso8601String(),
        if (_type == QrType.event) 'location': _location.text,
        if (_type == QrType.social) 'network': _network,
        if (_type == QrType.links)
          'links': LinkEntry.encode([
            for (final l in _links)
              if (l.$2.text.trim().isNotEmpty) LinkEntry(l.$1, l.$2.text.trim())
          ]),
      };

  String? _validate() {
    final v = _main.text.trim();
    final f = _fieldFor(_type);
    if (v.isEmpty) {
      return tr(
          'اكتب ${f.label} أول', 'Enter the ${f.label.toLowerCase()} first');
    }
    final phoneOk = RegExp(r'^[+\d][\d\s()-]{5,}$').hasMatch(v);
    switch (_type) {
      case QrType.url:
        final u = Uri.tryParse(v.contains('://') ? v : 'https://$v');
        if (u == null || !u.host.contains('.')) {
          return tr('الرابط مش واضح، جرّب مثل example.com',
              'That link looks off, try something like example.com');
        }
      case QrType.email:
        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) {
          return tr('البريد مش صحيح', "That email address isn't valid");
        }
      case QrType.contact:
      case QrType.sms:
        if (!phoneOk) {
          return tr('رقم الهاتف مش صحيح', "That phone number isn't valid");
        }
      case QrType.whatsapp:
        final digits = v.replaceAll(RegExp(r'\D'), '');
        if (!phoneOk || digits.length < 8 || digits.length > 15) {
          return tr('اكتب الرقم مع رمز الدولة، مثل 962790000000',
              'Enter the number with the country code, like 962790000000');
        }
      case QrType.wifi:
        if (_security != 'nopass' && _password.text.isEmpty) {
          return tr('اكتب كلمة سر الشبكة', 'Enter the network password');
        }
      case QrType.event:
        if (_start == null) {
          return tr('اختر وقت بداية الحدث', 'Pick when the event starts');
        }
        if (_end != null && !_end!.isAfter(_start!)) {
          return tr('وقت النهاية لازم يكون بعد البداية',
              'The end has to be after the start');
        }
      case QrType.secret:
        if (v.length > SecretMessage.maxChars) {
          return tr('الرسالة طويلة، خليها أقل من ${SecretMessage.maxChars} حرف',
              'Keep the message under ${SecretMessage.maxChars} characters');
        }
        if (_password.text.length < 4) {
          return tr('كلمة السر لازم تكون ٤ أحرف أو أكثر',
              'The password needs at least 4 characters');
        }
        if (_password.text != _confirm.text) {
          return tr('كلمتين السر مش متطابقات', "The passwords don't match");
        }
      case QrType.links:
        if (!_links.any((l) => l.$2.text.trim().isNotEmpty)) {
          return tr('أضف رابط واحد على الأقل', 'Add at least one link');
        }
      case QrType.social:
        if (v.contains('://')) {
          final u = Uri.tryParse(v);
          if (u == null || !u.host.contains('.')) {
            return tr('الرابط مش واضح', 'That link looks off');
          }
        } else if (!RegExp(r'^@?[\w.\-]{1,60}$').hasMatch(v)) {
          return tr('اسم المستخدم فيه رموز مش مسموحة',
              "That username has characters that aren't allowed");
        }
      default:
        break;
    }
    return null;
  }

  /// التصميم فيه ميزات برو: يا بيشترك، يا بنحفظه بالتصميم المجاني.
  /// بترجع true إذا نكمّل الحفظ.
  Future<bool> _proStyleGate() async {
    final parts = _style.proParts;
    final choice = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.s1,
        title: Row(children: [
          ProBadge(),
          SizedBox(width: 10),
          Expanded(
            child: Text(tr('هذا التصميم فيه ميزات برو', 'This design uses Pro'),
                style: TextStyle(fontSize: 18, color: AppColors.tx)),
          ),
        ]),
        content: Text(
          '${parts.join(tr('، ', ', '))}.\n\n${tr('اشترك برَمز برو وخلّيه زي ما هو، أو احفظه بالتصميم المجاني.', 'Get Ramz Pro to keep it as it is, or save it with the free design.')}',
          style: TextStyle(color: AppColors.tx2, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, 'free'),
            child: Text(tr('احفظه مجانًا', 'Save free version'),
                style: TextStyle(color: AppColors.tx2)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, 'pro'),
            child: Text(tr('شوف برو', 'See Pro'),
                style: TextStyle(
                    color: AppColors.accent, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return false;
    if (choice == 'pro') return requirePro(context, ProFeature.styling);
    final free = _style.withoutPro();
    setState(() {
      _style = free;
      _designId = null;
    });
    if (_caption.text != free.caption) _caption.text = free.caption;
    return true;
  }

  Future<void> _create() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final err = _validate();
    String? data;
    if (_type == QrType.secret && err == null) {
      setState(() => _busy = true);
      try {
        data = await SecretMessage.encrypt(_main.text.trim(), _password.text);
      } catch (_) {
        data = null;
      }
      if (!mounted) return;
      setState(() => _busy = false);
    } else {
      data = QrContent.build(_type, _values);
    }
    if (err != null || data == null) {
      setState(() =>
          _error = err ?? tr('اكتب المحتوى أول', 'Enter the content first'));
      return;
    }
    if (QrMatrix.forStyle(data, _style) == null) {
      setState(() => _error = _style.hasLogo
          ? tr('النص طويل على رمز فيه شعار، شيل الشعار أو قصّر النص',
              'Too long for a code with a logo; remove the logo or shorten it')
          : tr('النص طويل جدًا على رمز واحد', 'Too long for one code'));
      return;
    }
    final existing = widget.initial ??
        (_editingId == null ? null : HistoryStore.instance.byId(_editingId!));
    // تصميم فيه ميزات برو (إلا إذا كان محفوظ هيك من قبل وما تغيّر).
    if (!Pro.instance.isPro && _style.usesPro && _style != existing?.style) {
      if (!await _proStyleGate()) return;
      if (!mounted) return;
    }
    final parsed = QrContent.parse(data);
    final title = _title.text.trim().isNotEmpty
        ? _title.text.trim()
        : switch (_type) {
            QrType.contact when _name.text.trim().isNotEmpty =>
              _name.text.trim(),
            QrType.place || QrType.event => _main.text.trim(),
            _ => parsed.title,
          };
    final display = switch (_type) {
      QrType.place => _main.text.trim(),
      QrType.contact => _main.text.trim(),
      _ => parsed.display,
    };
    final item = QrItem(
      id: existing?.id ?? HistoryStore.newId(),
      kind: QrKind.create,
      type: _type,
      title: title,
      data: data,
      display: display,
      createdAt: existing?.createdAt ?? DateTime.now(),
      favorite: existing?.favorite ?? false,
      style: _style,
      fields: _values,
      note: existing?.note ?? '',
      folderId: existing?.folderId ?? '',
    );
    if (existing != null) {
      await HistoryStore.instance.update(item);
    } else {
      await HistoryStore.instance.add(item);
    }
    if (!mounted) return;
    final nav = Navigator.of(context);
    if (widget.initial != null) {
      // جئنا من شاشة "رمزك جاهز" للتعديل: نرجع لها وهي بتتحدث لحالها.
      nav.pop();
      return;
    }
    final again = await nav.push<bool>(MaterialPageRoute(
      builder: (_) =>
          ResultScreen(itemId: item.id, justSaved: true, fromCreate: true),
    ));
    // بعد الرجوع نفضي الحقول، إلا إذا ضغط "تعديل التصميم".
    if (!mounted) return;
    if (again == true) {
      _editingId = item.id;
    } else {
      _editingId = null;
      for (final c in [
        _main,
        _title,
        _password,
        _name,
        _message,
        _location,
        _confirm,
        for (final l in _links) l.$2,
      ]) {
        c.clear();
      }
      setState(() {
        _start = null;
        _end = null;
        _error = null;
      });
    }
  }

  // ---------------- البناء ----------------

  @override
  Widget build(BuildContext context) {
    final data = _type == QrType.secret
        ? SecretMessage.placeholder(_main.text.trim())
        : QrContent.build(_type, _values) ?? QrContent.sample(_type);
    final bottomPad =
        _standalone ? 20.0 : MediaQuery.paddingOf(context).bottom + 96;
    final createLabel = _editing
        ? tr('احفظ التعديل', 'Save changes')
        : tr('أنشئ الرمز', 'Create code');
    final forwardIcon =
        isEn ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        Expanded(
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _PreviewHeader(
                  data: data,
                  style: _style,
                  typeLabel: _type.label,
                  designName: _designName,
                  severe: _severeWarning,
                  actionLabel:
                      _editing ? tr('احفظ', 'Save') : tr('أنشئ', 'Create'),
                  onAction: _create,
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad),
                sliver: SliverList.list(
                  children: [
                    _warningBanner(),
                    SizedBox(height: 14),
                    SectionLabel(tr('نوع المحتوى', 'Content type')),
                    SizedBox(height: 10),
                    _typesGrid(),
                    SizedBox(height: 20),
                    ..._contentFields(),
                    SizedBox(height: 18),
                    SectionLabel(tr('اسم للرمز (اختياري)', 'Name (optional)')),
                    SizedBox(height: 10),
                    TextField(
                      controller: _title,
                      style: TextStyle(fontSize: 15.5),
                      decoration: fieldDecoration(
                          hint: tr('مثلًا: قائمة المقهى', 'e.g. Café menu')),
                    ),
                    _errorText(),
                    SizedBox(height: 26),
                    _designSection(),
                    _proTryBanner(),
                    if (!_standalone) ...[
                      SizedBox(height: 24),
                      PrimaryButton(
                        label: _busy
                            ? tr('عم بشفّر…', 'Encrypting…')
                            : createLabel,
                        icon: forwardIcon,
                        onTap: _create,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_standalone)
          Container(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  AppColors.bg,
                  AppColors.bg,
                  AppColors.bg.withValues(alpha: 0)
                ],
                stops: [0, .7, 1],
              ),
            ),
            child: PrimaryButton(
              label: _busy ? tr('عم بشفّر…', 'Encrypting…') : createLabel,
              icon: forwardIcon,
              onTap: _create,
            ),
          ),
      ],
    );

    if (!_standalone) return body;
    return Scaffold(body: SafeArea(child: body));
  }

  String? get _designName {
    if (_designId == null) return null;
    for (final d in QrDesign.all) {
      if (d.id == _designId) return d.name;
    }
    return null;
  }

  /// التباين ضعيف فعلًا (مش بس ألوان معكوسة).
  bool get _severeWarning => scanWarning(_style) != null && !_onlyInverted;

  /// التحذير الوحيد إن النقاط فاتحة على خلفية غامقة (والتباين كويس).
  bool get _onlyInverted {
    final s = _style;
    final fgs = [s.fg, if (s.fg2 != null) s.fg2!, s.eyeColor];
    final worst = fgs.map((c) => contrastRatio(c, s.bg)).reduce(math.min);
    return worst >= 3.5;
  }

  Widget _header() {
    final canBack = _standalone ? Navigator.of(context).canPop() : true;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 10),
      child: Row(
        children: [
          if (canBack) ...[
            IconBtn(
              icon:
                  isEn ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
              label: tr('رجوع', 'Back'),
              onTap: _standalone
                  ? () => Navigator.of(context).maybePop()
                  : widget.onBack,
            ),
            SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              _editing
                  ? tr('تعديل الرمز', 'Edit code')
                  : tr('إنشاء رمز جديد', 'Create a new code'),
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w600, height: 1.35),
            ),
          ),
          IconBtn(
            icon: Icons.auto_awesome_mosaic_rounded,
            label: tr('القوالب الجاهزة', 'Templates'),
            onTap: _openGallery,
          ),
        ],
      ),
    );
  }

  Widget _errorText() {
    return AnimatedSize(
      duration: Duration(milliseconds: 180),
      alignment: AlignmentDirectional.topStart,
      child: _error == null
          ? SizedBox(width: double.infinity)
          : Padding(
              padding: EdgeInsets.only(top: 10),
              child: Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.error_outline_rounded,
                        size: 18, color: AppColors.danger),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(_error!,
                          style: TextStyle(
                              color: AppColors.danger,
                              fontSize: 13.5,
                              height: 1.4)),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  /// عم بيجرّب ميزات برو على رمزه: بنحكيله بلطف إنها معاينة.
  Widget _proTryBanner() {
    if (Pro.instance.isPro || !_style.usesPro) return SizedBox.shrink();
    final parts = _style.proParts;
    return Padding(
      padding: EdgeInsets.only(top: 18),
      child: Tap(
        onTap: () => showPaywall(context, feature: ProFeature.styling),
        semanticLabel: tr('رَمز برو', 'Ramz Pro'),
        child: Container(
          padding: EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            color: AppColors.lime.withValues(alpha: .10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.lime.withValues(alpha: .55)),
          ),
          child: Row(children: [
            ProBadge(small: true),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('عم تجرّب تصميم برو على رمزك',
                        "You're trying a Pro design on your code"),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.tx),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '${parts.join(tr('، ', ', '))}. ${tr('اشترك وخلّيه زي ما هو.', 'Subscribe to keep it.')}',
                    style: TextStyle(fontSize: 12.5, color: AppColors.tx2, height: 1.4),
                  ),
                ],
              ),
            ),
            Icon(isEn ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
                color: AppColors.mut),
          ]),
        ),
      ),
    );
  }

  Widget _warningBanner() {
    final w = scanWarning(_style);
    final soft = w != null && _onlyInverted;
    final tone = soft ? AppColors.mut : AppColors.warn;
    return AnimatedSize(
      duration: Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: w == null
          ? SizedBox(width: double.infinity)
          : Semantics(
              liveRegion: true,
              child: Container(
                margin: EdgeInsets.only(top: 4),
                padding: EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
                decoration: BoxDecoration(
                  color: soft
                      ? AppColors.s1
                      : AppColors.warn.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                      color: soft
                          ? AppColors.line
                          : AppColors.warn.withValues(alpha: .45)),
                ),
                child: Row(
                  children: [
                    Icon(
                        soft
                            ? Icons.info_outline_rounded
                            : Icons.warning_amber_rounded,
                        size: 20,
                        color: tone),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(w,
                          style: TextStyle(
                              fontSize: 12.5,
                              height: 1.45,
                              color: soft ? AppColors.mut : AppColors.tx2)),
                    ),
                    SizedBox(width: 6),
                    Tap(
                      onTap: () => _restyle(fixScanContrast(_style)),
                      semanticLabel: tr('صلّح الألوان', 'Fix the colours'),
                      child: Container(
                        height: 44,
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: soft ? AppColors.s3 : AppColors.warn,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.auto_fix_high_rounded,
                                size: 16,
                                color: soft ? AppColors.tx : AppColors.bg),
                            SizedBox(width: 6),
                            Text(tr('صلّحها', 'Fix it'),
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: soft ? AppColors.tx : AppColors.bg)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  // ---------------- نوع المحتوى ----------------

  /// الأنواع بصفّين بيتمرّروا بالعرض، وبيبيّن جزء من العمود اللي بعده
  /// عشان يعرف إنه في أنواع كمان.
  Widget _typesGrid() {
    return SizedBox(
      height: 84 * 2 + 8,
      child: GridView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        clipBehavior: Clip.none,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          mainAxisExtent: 58,
        ),
        itemCount: _types.length,
        itemBuilder: (_, i) => _typeTile(_types[i]),
      ),
    );
  }

  Widget _typeTile(QrType t) {
    final on = t == _type;
    return Tap(
      onTap: () => _setType(t),
      semanticLabel: t.label,
      selected: on,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 180),
        padding: EdgeInsets.fromLTRB(4, 8, 4, 6),
        decoration: BoxDecoration(
          color: on ? AppColors.limeSoft : AppColors.s1,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: on ? AppColors.limeLine : AppColors.line,
              width: on ? 1.6 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: Duration(milliseconds: 180),
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: on ? t.tileBg : AppColors.s3,
                borderRadius: BorderRadius.circular(12),
              ),
              child:
                  Icon(t.icon, size: 19, color: on ? t.tileFg : AppColors.tx2),
            ),
            SizedBox(height: 6),
            SizedBox(
              height: 16,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  t.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                    color: on ? AppColors.tx : AppColors.tx2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- الحقول ----------------

  Widget _field(
    TextEditingController c, {
    String? hint,
    TextInputType? keyboard,
    TextDirection? dir,
    int maxLines = 1,
    bool secret = false,
    Key? key,
  }) {
    return TextField(
      key: key,
      controller: c,
      keyboardType: keyboard,
      textDirection: dir,
      minLines: 1,
      maxLines: maxLines,
      autocorrect: !secret && keyboard == TextInputType.multiline,
      enableSuggestions: !secret,
      style: TextStyle(fontSize: 15.5),
      decoration: fieldDecoration(hint: hint, hintDir: dir),
    );
  }

  List<Widget> _labeled(String label, Widget child) => [
        SizedBox(height: 18),
        SectionLabel(label),
        SizedBox(height: 10),
        child,
      ];

  List<Widget> _contentFields() {
    final f = _fieldFor(_type);
    return [
      if (_type == QrType.social) ...[
        SectionLabel(tr('المنصة', 'Platform')),
        SizedBox(height: 10),
        _networkChips(),
        SizedBox(height: 18),
      ],
      SectionLabel(f.label),
      SizedBox(height: 10),
      _field(
        _main,
        key: ValueKey(_type),
        hint: f.hint,
        keyboard: f.keyboard,
        dir: f.dir,
        maxLines: _type == QrType.text || _type == QrType.secret ? 5 : 1,
      ),
      if (_type == QrType.links) ..._linksEditor(),
      ..._extraFields(),
    ];
  }

  List<Widget> _extraFields() {
    switch (_type) {
      case QrType.secret:
        return [
          ..._labeled(
            tr('كلمة السر', 'Password'),
            _field(_password,
                hint: '••••••••', dir: TextDirection.ltr, secret: true),
          ),
          ..._labeled(
            tr('أكّد كلمة السر', 'Confirm password'),
            _field(_confirm,
                hint: '••••••••', dir: TextDirection.ltr, secret: true),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 16, color: AppColors.mut),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tr('الرسالة بتتشفّر على جوالك، وبتنفتح بس من رَمز بكلمة السر. إذا نسيت كلمة السر ما في طريقة ترجعها.',
                        'The message is encrypted on your phone and opens only in Ramz with the password. If the password is lost, the message is gone.'),
                    style: TextStyle(
                        fontSize: 12, height: 1.5, color: AppColors.mut),
                  ),
                ),
              ],
            ),
          ),
        ];
      case QrType.wifi:
        return [
          ..._labeled(
            tr('نوع الحماية', 'Security'),
            _segmented<String>(
              [
                ('WPA', 'WPA/WPA2'),
                ('WEP', 'WEP'),
                ('nopass', tr('بدون', 'None'))
              ],
              _security,
              (v) => setState(() {
                _security = v;
                _error = null;
              }),
            ),
          ),
          if (_security != 'nopass')
            ..._labeled(
              tr('كلمة السر', 'Password'),
              _field(_password,
                  hint: '••••••••', dir: TextDirection.ltr, secret: true),
            ),
        ];
      case QrType.contact:
        return _labeled(
          tr('الاسم', 'Name'),
          _field(_name,
              hint: tr('الاسم الكامل', 'Full name'),
              keyboard: TextInputType.name),
        );
      case QrType.sms:
      case QrType.whatsapp:
        return _labeled(
          _type == QrType.sms
              ? tr('نص الرسالة (اختياري)', 'Message (optional)')
              : tr('رسالة جاهزة (اختياري)', 'Ready message (optional)'),
          _field(_message,
              hint: tr('مرحبا، بدي أستفسر عن…', "Hi, I'd like to ask about…"),
              keyboard: TextInputType.multiline,
              maxLines: 4),
        );
      case QrType.event:
        return [
          ..._labeled(
            tr('الموعد', 'When'),
            Container(
              decoration: BoxDecoration(
                color: AppColors.s1,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.line2),
              ),
              child: Column(
                children: [
                  _dateRow(
                    icon: Icons.play_circle_outline_rounded,
                    label: tr('البداية', 'Starts'),
                    value: _start,
                    onTap: () async {
                      final d = await _pickDateTime(_start);
                      if (d == null || !mounted) return;
                      setState(() {
                        _start = d;
                        if (_end == null || !_end!.isAfter(d)) {
                          _end = d.add(Duration(hours: 1));
                        }
                        _error = null;
                      });
                    },
                  ),
                  Divider(height: 1, color: AppColors.line),
                  _dateRow(
                    icon: Icons.stop_circle_outlined,
                    label: tr('النهاية', 'Ends'),
                    value: _end,
                    onTap: () async {
                      final d = await _pickDateTime(_end ?? _start);
                      if (d == null || !mounted) return;
                      setState(() {
                        _end = d;
                        _error = null;
                      });
                    },
                    onClear:
                        _end == null ? null : () => setState(() => _end = null),
                  ),
                ],
              ),
            ),
          ),
          ..._labeled(
            tr('المكان (اختياري)', 'Location (optional)'),
            _field(_location,
                hint: tr('مثلًا: قاعة الجامعة', 'e.g. University hall')),
          ),
        ];
      default:
        return [];
    }
  }

  Future<DateTime?> _pickDateTime(DateTime? current) async {
    final now = DateTime.now();
    final first = DateTime(now.year - 1);
    final last = DateTime(now.year + 10);
    var init = current ?? DateTime(now.year, now.month, now.day, now.hour + 1);
    if (init.isBefore(first)) init = first;
    if (init.isAfter(last)) init = last;
    final d = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: first,
      lastDate: last,
    );
    if (d == null || !mounted) return null;
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(init));
    if (t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  Widget _dateRow({
    required IconData icon,
    required String label,
    required DateTime? value,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    return Tap(
      onTap: onTap,
      semanticLabel: value == null ? label : '$label ${eventDateLabel(value)}',
      child: Container(
        constraints: BoxConstraints(minHeight: 58),
        padding: EdgeInsetsDirectional.fromSTEB(14, 6, 4, 6),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.mut),
            SizedBox(width: 10),
            Text(label,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500)),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                value == null
                    ? tr('اختر التاريخ والوقت', 'Pick date & time')
                    : eventDateLabel(value),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: value == null ? AppColors.dim : AppColors.accent,
                  fontWeight: value == null ? FontWeight.w400 : FontWeight.w600,
                ),
              ),
            ),
            if (onClear != null)
              IconButton(
                onPressed: onClear,
                tooltip: tr('امسح', 'Clear'),
                icon: Icon(Icons.close_rounded, size: 18, color: AppColors.mut),
              )
            else
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 14),
                child: Icon(Icons.edit_calendar_rounded,
                    size: 18, color: AppColors.mut),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _linksEditor() => [
        SizedBox(height: 18),
        SectionLabel(tr('حساباتك وروابطك', 'Your accounts and links')),
        SizedBox(height: 10),
        for (final (i, l) in _links.indexed) ...[
          _linkRow(i, l.$1, l.$2),
          SizedBox(height: 8),
        ],
        if (_links.length < _maxLinks)
          Tap(
            onTap: () async {
              final id = await _pickNet(context, null);
              if (id == null || !mounted) return;
              setState(() => _links.add((id, _linkCtl(''))));
            },
            semanticLabel: tr('أضف رابط', 'Add a link'),
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.limeSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.limeLine),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add_rounded, size: 18, color: AppColors.accent),
                SizedBox(width: 6),
                Text(tr('أضف رابط', 'Add a link'),
                    style: TextStyle(
                        fontWeight: FontWeight.w600, color: AppColors.accent)),
              ]),
            ),
          ),
        SizedBox(height: 10),
        _note(
          Icons.contact_page_outlined,
          tr('اللي بيمسح الرمز بيطلعله كرت فيه كل روابطك، وبيقدر يحفظه بجهاته بضغطة.',
              'Whoever scans it gets a card with all your links and can save it to contacts in one tap.'),
        ),
      ];

  Widget _linkRow(int i, String netId, TextEditingController c) {
    final net = SocialNet.byId(netId);
    final hint = switch (netId) {
      'website' => 'example.com',
      'email' => 'name@example.com',
      'whatsapp' => '+962 7X XXX XXXX',
      _ => '@username',
    };
    return Row(
      children: [
        Tap(
          onTap: () async {
            final id = await _pickNet(context, netId);
            if (id == null || !mounted) return;
            setState(() => _links[i] = (id, c));
          },
          semanticLabel: net.name,
          child: Container(
            height: 52,
            padding: EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AppColors.s1,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.line2),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              SocialBadge(net, size: 26),
              SizedBox(width: 4),
              Icon(Icons.expand_more_rounded, size: 18, color: AppColors.mut),
            ]),
          ),
        ),
        SizedBox(width: 8),
        Expanded(
          child: _field(c,
              hint: hint,
              keyboard: switch (netId) {
                'email' => TextInputType.emailAddress,
                'whatsapp' => TextInputType.phone,
                _ => TextInputType.url,
              },
              dir: TextDirection.ltr),
        ),
        if (_links.length > 1)
          IconButton(
            tooltip: tr('احذف', 'Remove'),
            onPressed: () => setState(() {
              _links.removeAt(i).$2.dispose();
            }),
            icon: Icon(Icons.close_rounded, size: 20, color: AppColors.mut),
          ),
      ],
    );
  }

  Future<String?> _pickNet(BuildContext context, String? current) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.s1,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final n in SocialNet.forLinks)
                _pill(
                  label: n.id == 'website'
                      ? tr('موقع', 'Website')
                      : n.id == 'email'
                          ? tr('بريد', 'Email')
                          : n.name,
                  selected: n.id == current,
                  leading: SocialBadge(n, size: 22),
                  onTap: () => Navigator.pop(c, n.id),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _networkChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final n in SocialNet.all)
          _pill(
            label: n.name,
            selected: n.id == _network,
            ltr: true,
            leading: SocialBadge(n, size: 22),
            onTap: () => setState(() {
              // إذا الشعار شعار المنصة القديمة، بنبدّله مع المنصة.
              if (_style.logoSocial == _network) {
                _style = _style.copyWith(logo: 'social:${n.id}');
              }
              _network = n.id;
              _error = null;
            }),
          ),
      ],
    );
  }

  Widget _pill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    bool ltr = false,
    IconData? icon,
    Widget? leading,
  }) {
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 160),
        height: 44,
        padding: EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? AppColors.lime : AppColors.s1,
          borderRadius: BorderRadius.circular(999),
          border:
              Border.all(color: selected ? AppColors.lime : AppColors.line2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[
              leading,
              SizedBox(width: 7),
            ] else if (icon != null) ...[
              Icon(icon,
                  size: 17, color: selected ? AppColors.onLime : AppColors.tx2),
              SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: ltr ? TextDirection.ltr : null,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: selected ? AppColors.onLime : AppColors.tx2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segmented<T>(
    List<(T, String)> options,
    T value,
    ValueChanged<T> onPick,
  ) {
    return Container(
      padding: EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          for (final o in options)
            Expanded(
              child: Tap(
                onTap: () => onPick(o.$1),
                semanticLabel: o.$2,
                selected: o.$1 == value,
                child: AnimatedContainer(
                  duration: Duration(milliseconds: 180),
                  height: 44,
                  margin: EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: o.$1 == value ? AppColors.chip : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    o.$2,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: o.$1 == value ? AppColors.tx : AppColors.mut,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------- التصميم ----------------

  Widget _designSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.brush_rounded, size: 18, color: AppColors.accent),
            SizedBox(width: 8),
            Text(tr('التصميم', 'Design'),
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          ],
        ),
        SizedBox(height: 12),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: _DesignTab.values.length,
            separatorBuilder: (_, __) => SizedBox(width: 8),
            itemBuilder: (_, i) {
              final t = _DesignTab.values[i];
              return _pill(
                label: t.label,
                icon: t.icon,
                selected: t == _tab,
                onTap: () => setState(() => _tab = t),
              );
            },
          ),
        ),
        SizedBox(height: 14),
        AnimatedSize(
          duration: Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: Duration(milliseconds: 200),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [
                ...previous,
                if (current != null) current,
              ],
            ),
            child: KeyedSubtree(
              key: ValueKey(_tab),
              child: switch (_tab) {
                _DesignTab.templates =>
                  DesignGallery(selected: _designId, onPick: _applyDesign),
                _DesignTab.colors => _colorsTab(),
                _DesignTab.shapes => _shapesTab(),
                _DesignTab.logo => _logoTab(),
                _DesignTab.frame => _frameTab(),
              },
            ),
          ),
        ),
      ],
    );
  }

  /// بطاقة فيها صفوف مفصولة بخطوط.
  Widget _card(List<Widget> rows) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                  height: 1, color: AppColors.line, indent: 14, endIndent: 14),
            rows[i],
          ],
        ],
      ),
    );
  }

  Widget _colorRow(String label, Color color, ValueChanged<Color> onPicked) {
    return Tap(
      onTap: () async {
        final c = await pickColor(context, initial: color, title: label);
        if (c != null && mounted) onPicked(c);
      },
      semanticLabel: '$label ${colorHex(color)}',
      child: Container(
        constraints: BoxConstraints(minHeight: 56),
        padding: EdgeInsetsDirectional.fromSTEB(14, 8, 12, 8),
        child: Row(
          children: [
            AnimatedContainer(
              duration: Duration(milliseconds: 200),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.line2),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style:
                      TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500)),
            ),
            Text(colorHex(color),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    fontSize: 12.5, color: AppColors.mut, letterSpacing: .5)),
            SizedBox(width: 6),
            Icon(
                isEn ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
                size: 20,
                color: AppColors.dim),
          ],
        ),
      ),
    );
  }

  Widget _switchRow(String label, bool value, ValueChanged<bool> onChanged,
      {String? sub}) {
    return MergeSemantics(
      child: Container(
        constraints: BoxConstraints(minHeight: 56),
        padding: EdgeInsetsDirectional.fromSTEB(14, 6, 8, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w500)),
                  if (sub != null)
                    Text(sub,
                        style: TextStyle(fontSize: 12, color: AppColors.mut)),
                ],
              ),
            ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }

  Color _autoSecond(Color c) {
    final h = HSVColor.fromColor(c);
    return h
        .withHue((h.hue + 45) % 360)
        .withSaturation(math.max(h.saturation, 0.55))
        .toColor();
  }

  Widget _colorsTab() {
    final s = _style;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(tr('ألوان سريعة', 'Quick palettes')),
        SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final p in QrPalette.all) _paletteSwatch(p),
          ],
        ),
        SizedBox(height: 18),
        Row(children: [
          Flexible(child: SectionLabel(tr('ألوان مخصّصة', 'Custom colours'))),
          if (!Pro.instance.isPro) ...[
            SizedBox(width: 8),
            ProBadge(small: true)
          ],
        ]),
        SizedBox(height: 10),
        _card([
          _colorRow(tr('لون النقاط', 'Dots'), s.fg,
              (c) => _restyle(_style.copyWith(fg: c))),
          _switchRow(
              tr('تدرّج لوني', 'Gradient'),
              s.fg2 != null,
              (on) => _restyle(_style.copyWith(
                  fg2: () => on ? _autoSecond(_style.fg) : null))),
          if (s.fg2 != null)
            _colorRow(tr('اللون الثاني', 'Second colour'), s.fg2!,
                (c) => _restyle(_style.copyWith(fg2: () => c))),
          _colorRow(tr('الخلفية', 'Background'), s.bg,
              (c) => _restyle(_style.copyWith(bg: c))),
          _switchRow(
              tr('العيون بنفس لون النقاط', 'Eyes match the dots'),
              s.eye == null,
              (same) => _restyle(_style.copyWith(
                  eye: () => same ? null : (_style.fg2 ?? _style.fg))),
              sub: tr('المربعات الثلاث بالزوايا', 'The three corner squares')),
          if (s.eye != null)
            _colorRow(tr('لون العيون', 'Eye colour'), s.eye!,
                (c) => _restyle(_style.copyWith(eye: () => c))),
        ]),
        SizedBox(height: 12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _pill(
            label: tr('بدّل النقاط والخلفية', 'Swap dots and background'),
            icon: Icons.swap_horiz_rounded,
            selected: false,
            onTap: () => _restyle(
                _style.copyWith(fg: _style.bg, bg: _style.fg, fg2: () => null)),
          ),
        ),
      ],
    );
  }

  Widget _paletteSwatch(QrPalette p) {
    final on = _style.fg.toARGB32() == p.fg.toARGB32() &&
        _style.bg.toARGB32() == p.bg.toARGB32() &&
        _style.fg2 == null &&
        _style.eye == null;
    return Tap(
      onTap: () => _restyle(_style.copyWith(
          fg: p.fg, bg: p.bg, fg2: () => null, eye: () => null)),
      semanticLabel: p.name,
      selected: on,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 180),
        width: 56,
        height: 56,
        padding: EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: on ? AppColors.accent : AppColors.line, width: 2),
        ),
        child: Container(
          decoration: BoxDecoration(
              color: p.bg, borderRadius: BorderRadius.circular(13)),
          alignment: Alignment.center,
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
                color: p.fg, borderRadius: BorderRadius.circular(5)),
          ),
        ),
      ),
    );
  }

  /// خيار بصري (معاينة صغيرة + اسم).
  Widget _visualChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required Widget preview,
    double previewSize = 34,
  }) {
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 180),
        padding: EdgeInsets.fromLTRB(4, 10, 4, 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.limeSoft : AppColors.s1,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: selected ? AppColors.limeLine : AppColors.line,
              width: selected ? 1.6 : 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: previewSize, height: previewSize, child: preview),
            SizedBox(height: 8),
            SizedBox(
              height: 18,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? AppColors.tx : AppColors.tx2,
                    )),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipRow(List<Widget> chips) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < chips.length; i++) ...[
          if (i > 0) SizedBox(width: 8),
          Expanded(child: chips[i]),
        ],
      ],
    );
  }

  Widget _shapesTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(tr('شكل النقاط', 'Dot shape'), bold: _style.shape.label),
        SizedBox(height: 10),
        _chipRow([
          for (final s in QrShape.values)
            _visualChip(
              label: s.label,
              selected: s == _style.shape,
              onTap: () => _restyle(_style.copyWith(shape: s)),
              preview: CustomPaint(
                painter: _DotsPreview(
                    s, s == _style.shape ? AppColors.tx : AppColors.mut),
              ),
            ),
        ]),
        SizedBox(height: 18),
        Wrap(
            spacing: 0,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SectionLabel(tr('شكل العيون', 'Eye shape'),
                  bold: _style.eyeShape.label),
              if (!Pro.instance.isPro) ...[
                SizedBox(width: 8),
                Text(tr('الدائري والورقة', 'Circle and leaf'),
                    style: TextStyle(fontSize: 12, color: AppColors.mut)),
                SizedBox(width: 6),
                ProBadge(small: true),
              ],
            ]),
        SizedBox(height: 10),
        _chipRow([
          for (final e in EyeShape.values)
            _visualChip(
              label: e.label,
              selected: e == _style.eyeShape,
              onTap: () => _restyle(_style.copyWith(eyeShape: e)),
              preview: CustomPaint(
                painter: _EyePreview(
                    e, e == _style.eyeShape ? AppColors.tx : AppColors.mut),
              ),
            ),
        ]),
      ],
    );
  }

  Future<void> _pickLogoImage() async {
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      final name = await LogoStore.instance.save(bytes);
      await LogoStore.instance.load(name);
      if (!mounted) return;
      _restyle(_style.copyWith(logo: 'file:$name'));
    } catch (_) {
      if (mounted) {
        showToast(
            context, tr('ما قدرنا نفتح الصور', "Couldn't open your photos"));
      }
    }
  }

  Widget _logoTile({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 160),
        width: 56,
        height: 56,
        alignment: Alignment.center,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: selected ? AppColors.limeSoft : AppColors.s1,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: selected ? AppColors.limeLine : AppColors.line,
              width: selected ? 1.8 : 1),
        ),
        child: child,
      ),
    );
  }

  /// شعارات المنصات بالترتيب: المنصة المختارة أول.
  List<SocialNet> get _logoNets {
    final first = switch (_type) {
      QrType.social => SocialNet.byId(_network),
      QrType.whatsapp => SocialNet.whatsapp,
      _ => null,
    };
    return [
      if (first != null) first,
      for (final n in [...SocialNet.all, SocialNet.whatsapp])
        if (n.id != first?.id) n,
    ];
  }

  Widget _logoTab() {
    final s = _style;
    final file = s.logoFile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Flexible(
              child: SectionLabel(tr('شعار بنص الرمز', 'Logo in the middle'))),
          if (!Pro.instance.isPro) ...[
            SizedBox(width: 8),
            ProBadge(small: true)
          ],
        ]),
        SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _logoTile(
              label: tr('بدون شعار', 'No logo'),
              selected: !s.hasLogo,
              onTap: () => _restyle(_style.copyWith(logo: '')),
              child: Icon(Icons.block_rounded, size: 22, color: AppColors.mut),
            ),
            _logoTile(
              label: tr('صورة من الجهاز', 'Image from your phone'),
              selected: file != null,
              onTap: _pickLogoImage,
              child: file == null
                  ? Icon(Icons.add_photo_alternate_outlined,
                      size: 24, color: AppColors.accent)
                  : ListenableBuilder(
                      listenable: LogoStore.instance,
                      builder: (_, __) {
                        final img = LogoStore.instance.image(file);
                        return img == null
                            ? Icon(Icons.image_outlined,
                                size: 22, color: AppColors.tx)
                            : RawImage(
                                image: img,
                                fit: BoxFit.cover,
                                width: 56,
                                height: 56);
                      },
                    ),
            ),
            for (final n in _logoNets)
              _logoTile(
                label: n.name,
                selected: s.logoSocial == n.id,
                onTap: () => _restyle(_style.copyWith(logo: 'social:${n.id}')),
                child: SocialBadge(n, size: 30, rounded: true),
              ),
            for (final i in logoIcons)
              _logoTile(
                label: tr('أيقونة', 'Icon'),
                selected: s.logoIcon == i,
                onTap: () =>
                    _restyle(_style.copyWith(logo: 'icon:${i.codePoint}')),
                child: Icon(i,
                    size: 22,
                    color: s.logoIcon == i ? AppColors.tx : AppColors.tx2),
              ),
          ],
        ),
        if (s.hasLogo) ...[
          SizedBox(height: 18),
          SectionLabel(tr('حجم الشعار', 'Logo size')),
          SizedBox(height: 10),
          _segmented<LogoSize>(
            [for (final z in LogoSize.values) (z, z.label)],
            s.logoSize,
            (z) => _restyle(_style.copyWith(logoSize: z)),
          ),
        ],
        SizedBox(height: 14),
        _note(
          Icons.verified_user_outlined,
          tr('مع الشعار بنرفع تصحيح الأخطاء تلقائيًا حتى يضل الرمز ينقرا.',
              'With a logo we raise error correction automatically so the code still scans.'),
        ),
      ],
    );
  }

  Widget _note(IconData icon, String text) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.accent),
          SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: 12.5, color: AppColors.mut, height: 1.5)),
          ),
        ],
      ),
    );
  }

  void _pickFrame(FrameStyle f) {
    var n = _style.copyWith(frame: f);
    if (f == FrameStyle.label && n.caption.trim().isEmpty) {
      n = n.copyWith(caption: QrDesign.scanMe());
    }
    _restyle(n);
    if (_caption.text != n.caption) _caption.text = n.caption;
  }

  Widget _frameTab() {
    final s = _style;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(tr('الإطار', 'Frame'), bold: s.frame.label),
        SizedBox(height: 10),
        _chipRow([
          for (final f in FrameStyle.values)
            _visualChip(
              label: f.label,
              selected: f == s.frame,
              previewSize: 52,
              onTap: () => _pickFrame(f),
              preview: ExcludeSemantics(
                child: Center(
                  child: QrDesignView(
                    data: 'ramz',
                    style: s.copyWith(
                        frame: f,
                        logo: '',
                        caption: f == FrameStyle.none
                            ? ''
                            : (s.caption.trim().isEmpty
                                ? QrDesign.scanMe()
                                : s.caption)),
                  ),
                ),
              ),
            ),
        ]),
        SizedBox(height: 18),
        SectionLabel(tr('النص', 'Caption')),
        SizedBox(height: 10),
        TextField(
          controller: _caption,
          inputFormatters: [LengthLimitingTextInputFormatter(40)],
          style: TextStyle(fontSize: 15.5),
          decoration: fieldDecoration(
              hint: tr('اكتب نص يظهر مع الرمز', 'Text shown with the code')),
        ),
        SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in _captionPresets())
              _pill(
                label: p,
                selected: s.caption.trim() == p,
                onTap: () => _caption.text = p,
              ),
          ],
        ),
        SizedBox(height: 18),
        SectionLabel(tr('لون الإطار', 'Frame colour')),
        SizedBox(height: 10),
        _card([
          _switchRow(
              tr('نفس لون النقاط', 'Same as the dots'),
              s.frameColor == null,
              (same) => _restyle(_style.copyWith(
                  frameColor: () => same ? null : (_style.eye ?? _style.fg)))),
          if (s.frameColor != null)
            _colorRow(tr('لون الإطار', 'Frame colour'), s.frameColor!,
                (c) => _restyle(_style.copyWith(frameColor: () => c))),
        ]),
      ],
    );
  }
}

// ---------------- المعاينة المثبتة فوق ----------------

/// المعاينة الحيّة: كبيرة بالأعلى، وتصغر وتضل ظاهرة لما ننزل بالصفحة.
class _PreviewHeader extends SliverPersistentHeaderDelegate {
  final String data;
  final QrStyle style;
  final String typeLabel;
  final String? designName;
  final bool severe;
  final String actionLabel;
  final VoidCallback onAction;

  _PreviewHeader({
    required this.data,
    required this.style,
    required this.typeLabel,
    required this.designName,
    required this.severe,
    required this.actionLabel,
    required this.onAction,
  });

  static const _max = 214.0;
  static const _min = 90.0;

  @override
  double get maxExtent => _max;

  @override
  double get minExtent => _min;

  @override
  bool shouldRebuild(_PreviewHeader old) => true;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final t = (shrinkOffset / (_max - _min)).clamp(0.0, 1.0);
    final extent = (_max - shrinkOffset).clamp(_min, _max);
    final cardH = extent - 12;
    final qrH = cardH - 22;
    final qrW = qrH / style.aspect;
    final expandedO = (1 - t * 1.8).clamp(0.0, 1.0);
    final collapsedO = ((t - 0.45) / 0.55).clamp(0.0, 1.0);

    return Container(
      color: AppColors.bg,
      padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Container(
        height: cardH,
        padding: EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(26 - 6 * t),
          border: Border.all(color: AppColors.line),
          boxShadow: t > 0.05
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .18 * t),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                    spreadRadius: -10,
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            SizedBox(
              width: qrW,
              height: qrH,
              child: _AnimatedQr(data: data, style: style),
            ),
            SizedBox(width: 14),
            Expanded(
              child: Stack(
                children: [
                  // الحالة الكبيرة.
                  if (expandedO > 0)
                    Positioned.fill(
                      child: Opacity(
                        opacity: expandedO,
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: AlignmentDirectional.centerStart,
                            maxHeight: double.infinity,
                            child: _expandedInfo(),
                          ),
                        ),
                      ),
                    ),
                  // الحالة المصغّرة.
                  if (collapsedO > 0)
                    Positioned.fill(
                      child: Opacity(
                        opacity: collapsedO,
                        child: IgnorePointer(
                          ignoring: collapsedO < 0.6,
                          child: _collapsedInfo(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _expandedInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                  color: AppColors.accent, shape: BoxShape.circle),
            ),
            SizedBox(width: 6),
            Flexible(
              child: Text(tr('معاينة مباشرة', 'Live preview'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.accent)),
            ),
          ],
        ),
        SizedBox(height: 6),
        Text(typeLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w600, height: 1.35)),
        SizedBox(height: 4),
        Text(tr('كل تعديل يظهر هنا فورًا.', 'Every change shows up here.'),
            style:
                TextStyle(fontSize: 12.5, color: AppColors.mut, height: 1.5)),
        if (designName != null) ...[
          SizedBox(height: 10),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.s3,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded,
                    size: 13, color: AppColors.tx2),
                SizedBox(width: 4),
                Flexible(
                  child: Text(designName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: AppColors.tx2)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _collapsedInfo() {
    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(typeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
              Row(
                children: [
                  if (severe) ...[
                    Icon(Icons.warning_amber_rounded,
                        size: 14, color: AppColors.warn),
                    SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      severe
                          ? tr('ممكن يصعب مسحه', 'May be hard to scan')
                          : (designName ?? tr('تصميمك', 'Your design')),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          color: severe ? AppColors.warn : AppColors.mut),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Tap(
          onTap: onAction,
          semanticLabel: actionLabel,
          child: Container(
            height: 44,
            padding: EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.lime,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check_rounded, size: 18, color: AppColors.onLime),
                SizedBox(width: 6),
                Text(actionLabel,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onLime)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// الرمز مع انتقال ناعم بين الألوان، وتلاشي عند تغيّر الشكل.
class _AnimatedQr extends StatelessWidget {
  final String data;
  final QrStyle style;
  const _AnimatedQr({required this.data, required this.style});

  @override
  Widget build(BuildContext context) {
    final shapeKey = '${style.shape.name}|${style.eyeShape.name}|'
        '${style.frame.name}|${style.logo}';
    return AnimatedSwitcher(
      duration: Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
            scale: Tween(begin: 0.94, end: 1.0).animate(anim), child: child),
      ),
      child: TweenAnimationBuilder<QrStyle>(
        key: ValueKey(shapeKey),
        tween: _StyleTween(begin: style, end: style),
        duration: Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        builder: (_, s, __) => Center(
          child: ProCaptureGuard(
            active: !Pro.instance.isPro && s.usesPro,
            feature: ProFeature.styling,
            child: QrDesignView(
              data: data,
              style: s,
              semanticLabel: tr('معاينة الرمز', 'Code preview'),
              guard: !Pro.instance.isPro && s.usesPro,
            ),
          ),
        ),
      ),
    );
  }
}

/// تدرّج بين تصميمين: الألوان تتدرّج، والباقي يتغيّر مباشرة.
class _StyleTween extends Tween<QrStyle> {
  _StyleTween({super.begin, super.end});

  @override
  QrStyle lerp(double t) {
    final a = begin!, b = end!;
    if (t >= 1 || a == b) return b;
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    Color? opt(Color? x, Color xb, Color? y, Color yb) =>
        x == null && y == null ? null : c(x ?? xb, y ?? yb);
    return QrStyle(
      fg: c(a.fg, b.fg),
      fg2: opt(a.fg2, a.fg, b.fg2, b.fg),
      bg: c(a.bg, b.bg),
      eye: opt(a.eye, a.fg, b.eye, b.fg),
      shape: b.shape,
      eyeShape: b.eyeShape,
      logo: b.logo,
      caption: b.caption,
      frame: b.frame,
      frameColor: opt(a.frameColor, a.fg, b.frameColor, b.fg),
    );
  }
}

// ---------------- رسومات الأشكال الصغيرة ----------------

class _DotsPreview extends CustomPainter {
  final QrShape shape;
  final Color color;
  _DotsPreview(this.shape, this.color);

  static const _grid = [
    [1, 1, 0],
    [0, 1, 1],
    [1, 0, 1],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final m = size.shortestSide / 3;
    final p = Paint()
      ..color = color
      ..isAntiAlias = true;
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        if (_grid[r][c] == 0) continue;
        final cell = Rect.fromLTWH(c * m, r * m, m, m);
        switch (shape) {
          case QrShape.square:
            canvas.drawRect(cell.deflate(m * 0.04), p);
          case QrShape.round:
            canvas.drawRRect(
                RRect.fromRectAndRadius(
                    cell.deflate(m * 0.08), Radius.circular(m * 0.3)),
                p);
          case QrShape.dot:
            canvas.drawCircle(cell.center, m * 0.42, p);
          case QrShape.diamond:
            final cx = cell.center.dx, cy = cell.center.dy, h = m * 0.5;
            canvas.drawPath(
                Path()
                  ..moveTo(cx, cy - h)
                  ..lineTo(cx + h, cy)
                  ..lineTo(cx, cy + h)
                  ..lineTo(cx - h, cy)
                  ..close(),
                p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPreview old) =>
      old.shape != shape || old.color != color;
}

class _EyePreview extends CustomPainter {
  final EyeShape shape;
  final Color color;
  _EyePreview(this.shape, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final m = size.shortestSide / 7;
    final outer = Offset.zero & Size(7 * m, 7 * m);
    final hole = outer.deflate(m);
    final inner = outer.deflate(2 * m);
    final path = Path()..fillType = PathFillType.evenOdd;
    switch (shape) {
      case EyeShape.square:
        path
          ..addRect(outer)
          ..addRect(hole)
          ..addRect(inner);
      case EyeShape.rounded:
        path
          ..addRRect(RRect.fromRectAndRadius(outer, Radius.circular(m * 1.8)))
          ..addRRect(RRect.fromRectAndRadius(hole, Radius.circular(m * 1.1)))
          ..addRRect(RRect.fromRectAndRadius(inner, Radius.circular(m * 0.9)));
      case EyeShape.circle:
        path
          ..addOval(outer)
          ..addOval(hole)
          ..addOval(inner);
      case EyeShape.leaf:
        RRect leaf(Rect r, double big, double small) =>
            RRect.fromRectAndCorners(r,
                topLeft: Radius.circular(big),
                topRight: Radius.circular(small),
                bottomLeft: Radius.circular(small),
                bottomRight: Radius.circular(big));
        path
          ..addRRect(leaf(outer, m * 3, m * 0.5))
          ..addRRect(leaf(hole, m * 2.2, m * 0.2))
          ..addRRect(leaf(inner, m * 1.4, m * 0.3));
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..isAntiAlias = true);
  }

  @override
  bool shouldRepaint(_EyePreview old) =>
      old.shape != shape || old.color != color;
}
