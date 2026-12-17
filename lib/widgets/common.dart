import 'package:flutter/material.dart';

import '../l10n.dart';
import '../theme.dart';

/// زر يصغر قليلًا عند الضغط (مثل .tap في التصميم).
class Tap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final bool? selected;

  const Tap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.selected,
  });

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      selected: widget.selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down ? 0.96 : 1,
          duration: Duration(milliseconds: 120),
          child: widget.child,
        ),
      ),
    );
  }
}

/// زر أيقونة مربع (44×44).
class IconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String label;
  final double size;

  const IconBtn({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(size >= 58 ? 18 : 14),
          border: Border.all(color: AppColors.line),
        ),
        child: Icon(icon, size: 20, color: AppColors.tx),
      ),
    );
  }
}

/// الزر الليموني الرئيسي.
class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool iconFirst;

  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.iconFirst = false,
  });

  @override
  Widget build(BuildContext context) {
    final iconW =
        icon == null ? null : Icon(icon, size: 20, color: AppColors.onLime);
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        height: 58,
        padding: EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: onTap == null
              ? AppColors.lime.withValues(alpha: .5)
              : AppColors.lime,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.lime.withValues(alpha: .35),
              blurRadius: 28,
              offset: Offset(0, 10),
              spreadRadius: -14,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (iconFirst && iconW != null) ...[
              iconW,
              SizedBox(width: 10)
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.onLime,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (!iconFirst && iconW != null) ...[
              SizedBox(width: 10),
              iconW
            ],
          ],
        ),
      ),
    );
  }
}

/// شعار رَمز (مربع ليموني فيه ٤ مربعات).
class RamzLogo extends StatelessWidget {
  final double size;
  final Color bg;
  final Color fg;
  const RamzLogo({
    super.key,
    this.size = 36,
    this.bg = AppColors.lime,
    this.fg = AppColors.onLime,
  });

  @override
  Widget build(BuildContext context) {
    final pad = size * 0.22;
    final gap = size * 0.083;
    final cell = (size - pad * 2 - gap) / 2;
    Widget box({bool outline = false}) => Container(
          width: cell,
          height: cell,
          decoration: BoxDecoration(
            color: outline ? Colors.transparent : fg,
            borderRadius: BorderRadius.circular(size * 0.055),
            border: outline ? Border.all(color: fg, width: size * 0.055) : null,
          ),
        );
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: size > 24
            ? [
                BoxShadow(
                  color: AppColors.lime.withValues(alpha: .45),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                  spreadRadius: -8,
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [box(), box()]),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [box(), box(outline: true)],
          ),
        ],
      ),
    );
  }
}

/// شارة صغيرة (مسح / إنشاء).
class SmallChip extends StatelessWidget {
  final String label;
  final bool lime;
  const SmallChip({super.key, required this.label, this.lime = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: lime ? AppColors.limeSoft : AppColors.s3,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: lime ? AppColors.lime : AppColors.tx2,
        ),
      ),
    );
  }
}

/// عنوان صغير رمادي فوق كل مجموعة.
class SectionLabel extends StatelessWidget {
  final String text;
  final String? bold;
  const SectionLabel(this.text, {super.key, this.bold});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: text,
        children: [
          if (bold != null)
            TextSpan(
              text: ' · $bold',
              style: TextStyle(color: AppColors.tx2),
            ),
        ],
      ),
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.mut,
        height: 1.4,
      ),
    );
  }
}

/// حقل إدخال بنفس شكل التصميم.
InputDecoration fieldDecoration(
    {TextDirection? hintDir,
    String? hint,
    Widget? prefix,
    double radius = 16}) {
  OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    hintText: hint,
    hintTextDirection: hintDir,
    hintStyle: TextStyle(color: AppColors.dim),
    filled: true,
    fillColor: AppColors.s1,
    isDense: true,
    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    prefixIcon: prefix,
    enabledBorder: b(AppColors.line2),
    focusedBorder: b(AppColors.lime, 1.5),
    errorBorder: b(AppColors.danger),
    focusedErrorBorder: b(AppColors.danger, 1.5),
    errorStyle: TextStyle(color: AppColors.danger),
  );
}

void showToast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
        SnackBar(content: Text(msg), duration: Duration(seconds: 2)));
}

/// "اليوم" / "أمس" / تاريخ.
String dayLabel(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return tr('اليوم', 'Today');
  if (diff == 1) return tr('أمس', 'Yesterday');
  return arDigits('${d.day}/${d.month}/${d.year}');
}

/// الوقت بصيغة ١:٢٠ م
String timeLabel(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return arDigits('$h:$m ${d.hour < 12 ? tr('ص', 'AM') : tr('م', 'PM')}');
}
