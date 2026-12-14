import 'package:flutter/material.dart';

import '../data/history_store.dart';
import '../data/qr_content.dart';
import '../data/qr_item.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/qr_view.dart';
import 'result_screen.dart';

/// معلومات الحقل الرئيسي لكل نوع.
class _TypeField {
  final String label;
  final String hint;
  final TextInputType keyboard;
  final TextDirection? dir;
  const _TypeField(this.label, this.hint, this.keyboard, this.dir);
}

const _fields = {
  QrType.url:
      _TypeField('الرابط', 'https://', TextInputType.url, TextDirection.ltr),
  QrType.text:
      _TypeField('النص', 'اكتب رسالتك هنا', TextInputType.multiline, null),
  QrType.wifi:
      _TypeField('اسم الشبكة', 'اسم الشبكة (SSID)', TextInputType.text, null),
  QrType.contact:
      _TypeField('رقم الهاتف', '+962', TextInputType.phone, TextDirection.ltr),
  QrType.email: _TypeField('البريد الإلكتروني', 'name@example.com',
      TextInputType.emailAddress, TextDirection.ltr),
  QrType.place: _TypeField(
      'العنوان أو الإحداثيات', 'عمّان، الأردن', TextInputType.text, null),
};

/// شاشة ٢: إنشاء رمز جديد.
class CreateScreen extends StatefulWidget {
  /// زر الرجوع (في التبويب يرجع لشاشة المسح).
  final VoidCallback? onBack;

  /// للتعديل: نبدأ من رمز موجود.
  final QrItem? initial;

  const CreateScreen({super.key, this.onBack, this.initial});

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends State<CreateScreen> {
  QrType _type = QrType.url;
  String _color = 'lime';
  QrShape _shape = QrShape.round;
  String _security = 'WPA';
  String? _error;

  /// إذا رجع المستخدم من "رمزك جاهز" للتعديل، نعدّل نفس العنصر بدل ما نضيف جديد.
  String? _editingId;

  final _main = TextEditingController();
  final _title = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    final it = widget.initial;
    if (it != null) {
      _type = it.type;
      _color = it.colorId;
      _shape = it.shape;
      _main.text = it.fields['main'] ?? '';
      _title.text = it.title;
      _password.text = it.fields['password'] ?? '';
      _name.text = it.fields['name'] ?? '';
      _security = it.fields['security'] ?? 'WPA';
    }
    for (final c in [_main, _password, _name]) {
      c.addListener(_changed);
    }
  }

  void _changed() => setState(() => _error = null);

  @override
  void dispose() {
    for (final c in [_main, _title, _password, _name]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, String> get _values => {
        'main': _main.text,
        if (_type == QrType.wifi) 'password': _password.text,
        if (_type == QrType.wifi) 'security': _security,
        if (_type == QrType.contact) 'name': _name.text,
      };

  String? _validate() {
    final v = _main.text.trim();
    if (v.isEmpty) return 'اكتب ${_fields[_type]!.label} أول';
    switch (_type) {
      case QrType.url:
        final u = Uri.tryParse(v.contains('://') ? v : 'https://$v');
        if (u == null || !u.host.contains('.')) {
          return 'الرابط مش واضح، جرّب مثل example.com';
        }
      case QrType.email:
        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) {
          return 'البريد مش صحيح';
        }
      case QrType.contact:
        if (!RegExp(r'^[+\d][\d\s-]{5,}$').hasMatch(v)) {
          return 'رقم الهاتف مش صحيح';
        }
      case QrType.wifi:
        if (_security != 'nopass' && _password.text.isEmpty) {
          return 'اكتب كلمة سر الشبكة';
        }
      default:
        break;
    }
    return null;
  }

  Future<void> _create() async {
    FocusScope.of(context).unfocus();
    final err = _validate();
    final data = QrContent.build(_type, _values);
    if (err != null || data == null) {
      setState(() => _error = err ?? 'اكتب المحتوى أول');
      return;
    }
    if (QrMatrix.tryCreate(data) == null) {
      setState(() => _error = 'النص طويل جدًا على رمز واحد');
      return;
    }
    final parsed = QrContent.parse(data);
    final title = _title.text.trim().isNotEmpty
        ? _title.text.trim()
        : switch (_type) {
            QrType.contact when _name.text.trim().isNotEmpty =>
              _name.text.trim(),
            QrType.place => _main.text.trim(),
            _ => parsed.title,
          };
    final display = switch (_type) {
      QrType.place => _main.text.trim(),
      QrType.contact => _main.text.trim(),
      _ => parsed.display,
    };
    final existing = widget.initial ??
        (_editingId == null ? null : HistoryStore.instance.byId(_editingId!));
    final item = QrItem(
      id: existing?.id ?? HistoryStore.newId(),
      kind: QrKind.create,
      type: _type,
      title: title,
      data: data,
      display: display,
      createdAt: existing?.createdAt ?? DateTime.now(),
      favorite: existing?.favorite ?? false,
      colorId: _color,
      shape: _shape,
      fields: _values,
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
      _main.clear();
      _title.clear();
      _password.clear();
      _name.clear();
      setState(() => _error = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _fields[_type]!;
    final pal = QrPalette.byId(_color);
    final data = QrContent.build(_type, _values) ?? QrContent.sample(_type);
    final standalone = widget.initial != null;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
          child: Row(
            children: [
              IconBtn(
                icon: Icons.arrow_back_rounded,
                label: 'رجوع',
                onTap: standalone
                    ? () => Navigator.of(context).maybePop()
                    : widget.onBack,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  standalone ? 'تعديل الرمز' : 'إنشاء رمز جديد',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w600, height: 1.35),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              _preview(data, pal),
              const SizedBox(height: 18),
              const SectionLabel('نوع المحتوى'),
              const SizedBox(height: 10),
              _typesGrid(),
              const SizedBox(height: 18),
              SectionLabel(f.label),
              const SizedBox(height: 10),
              TextField(
                key: ValueKey(_type),
                controller: _main,
                keyboardType: f.keyboard,
                textDirection: f.dir,
                minLines: 1,
                maxLines: _type == QrType.text ? 4 : 1,
                autocorrect: _type == QrType.text,
                style: const TextStyle(fontSize: 15.5),
                decoration: fieldDecoration(hint: f.hint, hintDir: f.dir),
              ),
              ..._extraFields(),
              const SizedBox(height: 18),
              const SectionLabel('اسم للرمز (اختياري)'),
              const SizedBox(height: 10),
              TextField(
                controller: _title,
                style: const TextStyle(fontSize: 15.5),
                decoration: fieldDecoration(hint: 'مثلًا: قائمة المقهى'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!,
                    style: const TextStyle(
                        color: AppColors.danger, fontSize: 13.5)),
              ],
              const SizedBox(height: 18),
              SectionLabel('لون الرمز', bold: pal.name),
              const SizedBox(height: 10),
              _swatches(),
              const SizedBox(height: 18),
              const SectionLabel('شكل النقاط'),
              const SizedBox(height: 10),
              _shapes(),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [AppColors.bg, AppColors.bg, Color(0x000B0E12)],
              stops: [0, .7, 1],
            ),
          ),
          child: PrimaryButton(
            label: standalone ? 'احفظ التعديل' : 'أنشئ الرمز',
            icon: Icons.arrow_forward_rounded,
            onTap: _create,
          ),
        ),
      ],
    );

    if (!standalone) return body;
    return Scaffold(body: SafeArea(child: body));
  }

  Widget _preview(String data, QrPalette pal) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 120,
            height: 120,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: pal.bg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0x14FFFFFF)),
            ),
            child: QrView(
                data: data,
                color: pal.fg,
                shape: _shape,
                semanticLabel: 'معاينة الرمز'),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                          color: AppColors.lime, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    const Text('معاينة مباشرة',
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.lime)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(_type.label,
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        height: 1.35)),
                const SizedBox(height: 6),
                const Text('كل تعديل يظهر هنا فورًا.',
                    style: TextStyle(
                        fontSize: 13, color: AppColors.mut, height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _typesGrid() {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.3,
      children: [
        for (final t in QrType.values)
          Tap(
            onTap: () => setState(() {
              if (_type != t) _main.clear();
              _type = t;
              _error = null;
            }),
            semanticLabel: t.label,
            selected: t == _type,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: t == _type ? AppColors.tx : AppColors.s1,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                    color: t == _type ? AppColors.tx : AppColors.line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(t.icon,
                      size: 18,
                      color: t == _type ? AppColors.onLime : AppColors.tx2),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      t.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: t == _type ? AppColors.onLime : AppColors.tx2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _extraFields() {
    if (_type == QrType.wifi) {
      return [
        const SizedBox(height: 18),
        const SectionLabel('نوع الحماية'),
        const SizedBox(height: 10),
        _segmented<String>(
          const [('WPA', 'WPA/WPA2'), ('WEP', 'WEP'), ('nopass', 'بدون')],
          _security,
          (v) => setState(() {
            _security = v;
            _error = null;
          }),
        ),
        if (_security != 'nopass') ...[
          const SizedBox(height: 18),
          const SectionLabel('كلمة السر'),
          const SizedBox(height: 10),
          TextField(
            controller: _password,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(fontSize: 15.5),
            decoration:
                fieldDecoration(hint: '••••••••', hintDir: TextDirection.ltr),
          ),
        ],
      ];
    }
    if (_type == QrType.contact) {
      return [
        const SizedBox(height: 18),
        const SectionLabel('الاسم'),
        const SizedBox(height: 10),
        TextField(
          controller: _name,
          keyboardType: TextInputType.name,
          style: const TextStyle(fontSize: 15.5),
          decoration: fieldDecoration(hint: 'الاسم الكامل'),
        ),
      ];
    }
    return const [];
  }

  Widget _swatches() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final p in QrPalette.all)
          Tap(
            onTap: () => setState(() => _color = p.id),
            semanticLabel: p.name,
            selected: p.id == _color,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 52,
              height: 52,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: AppColors.s1,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(
                    color: p.id == _color ? AppColors.lime : AppColors.line,
                    width: 2),
              ),
              child: Container(
                decoration: BoxDecoration(
                    color: p.bg, borderRadius: BorderRadius.circular(12)),
                alignment: Alignment.center,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                      color: p.fg, borderRadius: BorderRadius.circular(4)),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _shapes() {
    return _segmented<QrShape>(
      [for (final s in QrShape.values) (s, s.label)],
      _shape,
      (v) => setState(() => _shape = v),
      leading: (s, on) => Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: on ? AppColors.tx : AppColors.mut,
          borderRadius: BorderRadius.circular(switch (s) {
            QrShape.square => 0,
            QrShape.round => 3,
            QrShape.dot => 7,
          }),
        ),
      ),
    );
  }

  Widget _segmented<T>(
    List<(T, String)> options,
    T value,
    ValueChanged<T> onPick, {
    Widget Function(T value, bool on)? leading,
  }) {
    return Container(
      padding: const EdgeInsets.all(4),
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
                  duration: const Duration(milliseconds: 180),
                  height: 44,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: o.$1 == value
                        ? const Color(0xFF2A313B)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (leading != null) ...[
                        leading(o.$1, o.$1 == value),
                        const SizedBox(width: 8)
                      ],
                      Text(
                        o.$2,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: o.$1 == value ? AppColors.tx : AppColors.mut,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
