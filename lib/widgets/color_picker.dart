import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import '../theme.dart';
import 'common.dart';

/// ألوان جاهزة تحت منتقي الألوان.
const presetColors = <Color>[
  Color(0xFF0D1014),
  Color(0xFFFFFFFF),
  Color(0xFFC8F23C),
  Color(0xFF111827),
  Color(0xFF0061FF),
  Color(0xFF00C2D1),
  Color(0xFF18A058),
  Color(0xFF0F5132),
  Color(0xFFFF8A00),
  Color(0xFFE5267B),
  Color(0xFF6A00F4),
  Color(0xFF2B1B6B),
  Color(0xFFC0571B),
  Color(0xFFE9C46A),
  Color(0xFFFFF4E0),
  Color(0xFFF3F8FF),
];

/// النص السداسي للون (بدون الشفافية).
String colorHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// يقرأ لون من نص مثل #A1B2C3 أو A1B2C3 أو ABC.
Color? parseHex(String s) {
  var h = s.trim().replaceFirst('#', '');
  if (h.length == 3) h = h.split('').map((x) => '$x$x').join();
  if (h.length != 6 || !RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(h)) return null;
  return Color(0xFF000000 | int.parse(h, radix: 16));
}

/// يفتح منتقي ألوان من تحت ويرجّع اللون المختار (أو null إذا لغى).
Future<Color?> pickColor(BuildContext context,
    {required Color initial, String? title}) {
  return showModalBottomSheet<Color>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ColorPickerSheet(
        initial: initial.withValues(alpha: 1),
        title: title ?? tr('اختر لون', 'Pick a colour')),
  );
}

class _ColorPickerSheet extends StatefulWidget {
  final Color initial;
  final String title;
  const _ColorPickerSheet({required this.initial, required this.title});

  @override
  State<_ColorPickerSheet> createState() => _ColorPickerSheetState();
}

class _ColorPickerSheetState extends State<_ColorPickerSheet> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);
  late final _hex = TextEditingController(text: _hexNoHash(widget.initial));
  final _hexFocus = FocusNode();

  Color get _color => _hsv.toColor();

  static String _hexNoHash(Color c) => colorHex(c).substring(1);

  @override
  void dispose() {
    _hex.dispose();
    _hexFocus.dispose();
    super.dispose();
  }

  void _set(HSVColor h, {bool fromHex = false}) {
    setState(() => _hsv = h);
    if (!fromHex) {
      final t = _hexNoHash(h.toColor());
      if (_hex.text.toUpperCase() != t) {
        _hex.value = TextEditingValue(
            text: t, selection: TextSelection.collapsed(offset: t.length));
      }
    }
  }

  void _setColor(Color c) {
    // نحافظ على درجة اللون إذا كان اللون رمادي (التشبع صفر).
    var h = HSVColor.fromColor(c);
    if (h.saturation == 0) h = h.withHue(_hsv.hue);
    _set(h);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.paddingOf(context).bottom;
    return Container(
      margin: EdgeInsets.only(top: 60),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: AppColors.line),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.line2,
                    borderRadius: BorderRadius.circular(4)),
              ),
            ),
            SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(widget.title,
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          height: 1.35)),
                ),
                _comparePill(),
              ],
            ),
            SizedBox(height: 16),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                children: [
                  _SvSquare(hsv: _hsv, onChanged: _set),
                  SizedBox(height: 16),
                  _HueSlider(
                      hue: _hsv.hue, onChanged: (h) => _set(_hsv.withHue(h))),
                ],
              ),
            ),
            SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _hex,
                    focusNode: _hexFocus,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.left,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F]')),
                      LengthLimitingTextInputFormatter(6),
                    ],
                    style: TextStyle(
                        fontSize: 16,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w500),
                    decoration: fieldDecoration(
                      hint: 'RRGGBB',
                      hintDir: TextDirection.ltr,
                      prefix: Padding(
                        padding: EdgeInsetsDirectional.only(start: 16, end: 4),
                        child: Text('#',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                                fontSize: 16,
                                color: AppColors.mut,
                                fontWeight: FontWeight.w600)),
                      ),
                    ).copyWith(
                        prefixIconConstraints:
                            BoxConstraints(minWidth: 0, minHeight: 0)),
                    onChanged: (v) {
                      final c = parseHex(v);
                      if (c != null && v.length == 6) {
                        var h = HSVColor.fromColor(c);
                        if (h.saturation == 0) h = h.withHue(_hsv.hue);
                        _set(h, fromHex: true);
                      }
                    },
                    onSubmitted: (v) {
                      final c = parseHex(v);
                      if (c != null) _setColor(c);
                    },
                  ),
                ),
                SizedBox(width: 10),
                Semantics(
                  label: tr('اللون الحالي', 'Current colour'),
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 150),
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _color,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.line2),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 18),
            SectionLabel(tr('ألوان جاهزة', 'Presets')),
            SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in presetColors)
                  _Swatch(
                    color: c,
                    selected: c.toARGB32() == _color.toARGB32(),
                    onTap: () => _setColor(c),
                  ),
              ],
            ),
            SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Tap(
                    onTap: () => Navigator.of(context).pop(),
                    semanticLabel: tr('إلغاء', 'Cancel'),
                    child: Container(
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.s1,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Text(tr('إلغاء', 'Cancel'),
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w500)),
                    ),
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: PrimaryButton(
                    label: tr('تم', 'Done'),
                    icon: Icons.check_rounded,
                    onTap: () => Navigator.of(context).pop(_color),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// اللون القديم بجانب الجديد.
  Widget _comparePill() {
    return Semantics(
      label: tr('قبل وبعد', 'Before and after'),
      child: Container(
        height: 32,
        width: 76,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.line2),
        ),
        child: Row(
          children: [
            Expanded(
              child: Tap(
                onTap: () => _setColor(widget.initial),
                semanticLabel: tr('رجّع اللون القديم', 'Restore old colour'),
                child: Container(color: widget.initial),
              ),
            ),
            Expanded(child: Container(color: _color)),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _Swatch(
      {required this.color, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final light = color.computeLuminance() > 0.5;
    return Tap(
      onTap: onTap,
      semanticLabel: colorHex(color),
      selected: selected,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 160),
        width: 44,
        height: 44,
        padding: EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
              color: selected ? AppColors.accent : AppColors.line2,
              width: selected ? 2.2 : 1),
        ),
        child: Container(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: selected
              ? Icon(Icons.check_rounded,
                  size: 18,
                  color: light ? Color(0xFF0D1014) : Color(0xFFFFFFFF))
              : null,
        ),
      ),
    );
  }
}

/// مربع التشبع والسطوع.
class _SvSquare extends StatelessWidget {
  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;
  const _SvSquare({required this.hsv, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final h = (w * 0.62).clamp(170.0, 240.0);
      void update(Offset p) {
        final s = (p.dx / w).clamp(0.0, 1.0);
        final v = 1 - (p.dy / h).clamp(0.0, 1.0);
        onChanged(hsv.withSaturation(s).withValue(v));
      }

      final thumb = Offset(hsv.saturation * w, (1 - hsv.value) * h);
      return Semantics(
        label: tr('التشبع والسطوع', 'Saturation and brightness'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (d) => update(d.localPosition),
          onPanUpdate: (d) => update(d.localPosition),
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: CustomPaint(painter: _SvPainter(hsv.hue)),
                  ),
                ),
                Positioned(
                  left: thumb.dx - 13,
                  top: thumb.dy - 13,
                  child: IgnorePointer(child: _Thumb(color: hsv.toColor())),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _SvPainter extends CustomPainter {
  final double hue;
  _SvPainter(this.hue);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(colors: [
          Color(0xFFFFFFFF),
          HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
        ]).createShader(r),
    );
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xFF000000)],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(_SvPainter old) => old.hue != hue;
}

/// شريط درجة اللون.
class _HueSlider extends StatelessWidget {
  final double hue;
  final ValueChanged<double> onChanged;
  const _HueSlider({required this.hue, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      const h = 28.0;
      void update(Offset p) => onChanged((p.dx / w).clamp(0.0, 1.0) * 359.9);
      return Semantics(
        label: tr('درجة اللون', 'Hue'),
        slider: true,
        value: '${hue.round()}',
        onIncrease: () => onChanged((hue + 10).clamp(0, 359.9)),
        onDecrease: () => onChanged((hue - 10).clamp(0, 359.9)),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (d) => update(d.localPosition),
          onPanUpdate: (d) => update(d.localPosition),
          child: SizedBox(
            width: w,
            height: 44,
            child: Stack(
              alignment: Alignment.centerLeft,
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: h,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(h / 2),
                    gradient: LinearGradient(colors: [
                      for (var i = 0; i <= 6; i++)
                        HSVColor.fromAHSV(1, i * 60.0 % 360, 1, 1).toColor(),
                    ]),
                  ),
                ),
                Positioned(
                  left: (hue / 360 * w - 13).clamp(-4, w - 22),
                  child: IgnorePointer(
                    child: _Thumb(
                        color: HSVColor.fromAHSV(1, hue, 1, 1).toColor()),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _Thumb extends StatelessWidget {
  final Color color;
  const _Thumb({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Color(0xFFFFFFFF), width: 3),
        boxShadow: [
          BoxShadow(
              color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
    );
  }
}
