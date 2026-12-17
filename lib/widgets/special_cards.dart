import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/emv_qr.dart';
import '../data/invoice_qr.dart';
import '../data/secret_message.dart';
import '../l10n.dart';
import '../theme.dart';
import 'common.dart';

// بطاقات الأنواع الخاصة: الدفع، الفاتورة، والرسالة السرية.

/// صف معلومة: عنوان صغير وقيمة.
class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool ltr;
  final Color? color;
  const InfoRow(this.label, this.value,
      {super.key, this.ltr = false, this.color});

  @override
  Widget build(BuildContext context) {
    final dir = ltr || !RegExp(r'[؀-ۿ]').hasMatch(value)
        ? TextDirection.ltr
        : null;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(label,
                style: TextStyle(fontSize: 13, color: AppColors.mut, height: 1.45)),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(value,
                  textDirection: dir,
                  style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: color ?? AppColors.tx)),
            ),
          ),
        ],
      ),
    );
  }
}

/// ملاحظة صغيرة بلون (تحذير أو معلومة).
class NoteBox extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final bool strong;
  const NoteBox(
      {super.key,
      required this.icon,
      required this.text,
      required this.color,
      this.strong = false});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: strong,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: strong ? .14 : .08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: strong ? .5 : .25)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
                      color: strong ? color : AppColors.tx2)),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _cardShell({required Widget child, Color? border}) => Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border ?? AppColors.line),
      ),
      child: child,
    );

Widget _cardHeader(IconData icon, String kind, String title, Color tint) {
  return Row(children: [
    Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: .15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: tint, size: 21),
    ),
    SizedBox(width: 12),
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(kind, style: TextStyle(fontSize: 12, color: AppColors.mut)),
          SizedBox(height: 2),
          Text(title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.tx)),
        ],
      ),
    ),
  ]);
}

// ---------------------------------------------------------------------------

/// تحذير رمز الدفع المعدّل.
String paymentTamperWarning() =>
    tr('الكود ممكن يكون معدّل، لا تدفع منه', 'This code may have been altered. Don\'t pay with it');

/// بطاقة رمز الدفع: بنعرض اللي مكتوب بالرمز، ورَمز ما بيدفع.
class PaymentCard extends StatelessWidget {
  final EmvPayment payment;
  const PaymentCard({super.key, required this.payment});

  @override
  Widget build(BuildContext context) {
    final p = payment;
    final bad = !p.crcValid;
    final name = p.displayName.isEmpty ? tr('تاجر', 'Merchant') : p.displayName;
    final ids = <String>{
      for (final a in p.accounts) ...a.ids,
    }.where((e) => e.trim().isNotEmpty).toList();
    final networks = <String>{
      for (final a in p.accounts)
        if (a.network.trim().isNotEmpty) a.network.trim(),
    }.toList();
    final tip = switch (p.tipIndicator) {
      '01' => tr('بيطلب منك تضيف إكرامية', 'Asks you to add a tip'),
      '02' when p.convenienceFee != null =>
        '${p.convenienceFee} ${p.currencyLabel ?? ''}'.trim(),
      '03' when p.convenienceFeePercent != null =>
        '${p.convenienceFeePercent}%',
      _ => null,
    };
    return _cardShell(
      border: bad ? AppColors.danger.withValues(alpha: .6) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cardHeader(Icons.payments_outlined, tr('دفع', 'Payment'), name,
              bad ? AppColors.danger : AppColors.accent),
          if (bad) ...[
            SizedBox(height: 12),
            NoteBox(
              icon: Icons.gpp_bad_rounded,
              text: paymentTamperWarning(),
              color: AppColors.danger,
              strong: true,
            ),
          ],
          SizedBox(height: 10),
          InfoRow(
            tr('المبلغ', 'Amount'),
            p.amountLabel ?? tr('المبلغ بتدخله أنت', 'You enter the amount'),
            color: p.amountLabel == null ? AppColors.tx2 : null,
          ),
          if (p.amountLabel == null && p.currencyLabel != null)
            InfoRow(tr('العملة', 'Currency'), p.currencyLabel!),
          if (tip != null) InfoRow(tr('رسوم أو إكرامية', 'Fee or tip'), tip),
          if (p.displayCity != null) InfoRow(tr('المدينة', 'City'), p.displayCity!),
          if (p.countryLabel != null)
            InfoRow(tr('الدولة', 'Country'), p.countryLabel!),
          if (p.isStatic != null)
            InfoRow(
                tr('نوع الرمز', 'Code type'),
                p.isStatic!
                    ? tr('ثابت (نفس الرمز لكل الزبائن)', 'Static (same for everyone)')
                    : tr('متغيّر (لعملية وحدة)', 'Dynamic (one payment)')),
          if (p.billNumber != null)
            InfoRow(tr('رقم الفاتورة', 'Bill number'), p.billNumber!, ltr: true),
          if (p.reference != null)
            InfoRow(tr('المرجع', 'Reference'), p.reference!, ltr: true),
          if (p.purpose != null) InfoRow(tr('الغرض', 'Purpose'), p.purpose!),
          if (p.terminal != null)
            InfoRow(tr('رقم الجهاز', 'Terminal'), p.terminal!, ltr: true),
          if (ids.isNotEmpty)
            InfoRow(tr('معرّف الحساب', 'Account ID'), ids.join('\n'), ltr: true),
          if (networks.isNotEmpty)
            InfoRow(tr('الشبكة', 'Network'), networks.join('\n'), ltr: true),
          SizedBox(height: 10),
          NoteBox(
            icon: Icons.info_outline_rounded,
            text: tr(
                'رَمز ما بيدفع. لتدفع، امسح نفس الرمز من تطبيق البنك أو المحفظة تبعك وتأكد من اسم التاجر والمبلغ هناك.',
                "Ramz doesn't pay. To pay, scan this code from your bank or wallet app and check the merchant and amount there."),
            color: AppColors.mut,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

/// بطاقة الفاتورة الإلكترونية (قراءة تجريبية، ما بنقول إنها صحيحة).
class InvoiceCard extends StatelessWidget {
  final InvoiceQr invoice;
  const InvoiceCard({super.key, required this.invoice});

  @override
  Widget build(BuildContext context) {
    final v = invoice;
    return _cardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cardHeader(Icons.receipt_long_outlined,
              tr('فاتورة إلكترونية', 'E-invoice'), v.title, AppColors.accent),
          SizedBox(height: 10),
          if (v.seller != null) InfoRow(tr('البائع', 'Seller'), v.seller!),
          if (v.taxNumber != null)
            InfoRow(tr('الرقم الضريبي', 'Tax number'), v.taxNumber!, ltr: true),
          if (v.dateLabel != null)
            InfoRow(tr('التاريخ والوقت', 'Date & time'), v.dateLabel!),
          if (v.total != null) InfoRow(tr('الإجمالي', 'Total'), v.total!, ltr: true),
          if (v.tax != null) InfoRow(tr('الضريبة', 'Tax'), v.tax!, ltr: true),
          SizedBox(height: 10),
          NoteBox(
            icon: Icons.science_outlined,
            text: invoiceTrialNote(),
            color: AppColors.warn,
          ),
        ],
      ),
    );
  }
}

String invoiceTrialNote() => tr('قراءة تجريبية، تأكد من الفاتورة الأصلية',
    'Trial reading. Check the original invoice');

// ---------------------------------------------------------------------------

/// بطاقة الرسالة السرية: كلمة سر وزر "افتح". النص المفتوح بيضل على الشاشة بس.
class SecretUnlockCard extends StatefulWidget {
  final String data;

  /// نسخة مضغوطة (داخل بطاقة المسح).
  final bool compact;
  const SecretUnlockCard({super.key, required this.data, this.compact = false});

  @override
  State<SecretUnlockCard> createState() => _SecretUnlockCardState();
}

class _SecretUnlockCardState extends State<SecretUnlockCard> {
  final _pass = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String? _error;

  /// النص المفتوح: بالذاكرة بس، ما بينحفظ بأي مكان.
  String? _clear;

  @override
  void didUpdateWidget(SecretUnlockCard old) {
    super.didUpdateWidget(old);
    if (old.data != widget.data) {
      _clear = null;
      _error = null;
      _pass.clear();
    }
  }

  @override
  void dispose() {
    _pass.dispose();
    _clear = null;
    super.dispose();
  }

  Future<void> _open() async {
    final pass = _pass.text;
    if (pass.isEmpty) {
      setState(() => _error = tr('اكتب كلمة السر أول', 'Enter the password first'));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final text = await SecretMessage.decrypt(widget.data, pass);
      if (!mounted) return;
      setState(() {
        _clear = text;
        _pass.clear();
      });
    } on SecretMessageException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.error == SecretError.badFormat
          ? tr('الكود ناقص أو تالف', 'The code is incomplete or damaged')
          : tr('كلمة السر غلط', 'Wrong password'));
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = tr('ما قدرنا نفتحها', "Couldn't open it"));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _lock() => setState(() {
        _clear = null;
        _error = null;
      });

  @override
  Widget build(BuildContext context) {
    final compact = widget.compact;
    final body = _clear != null ? _opened() : _locked();
    if (compact) return body;
    return _cardShell(
      border: _clear != null ? AppColors.limeLine : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cardHeader(
              _clear != null ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
              tr('رسالة سرية', 'Secret message'),
              _clear != null
                  ? tr('انفتحت على جهازك', 'Opened on your device')
                  : tr('مقفلة بكلمة سر', 'Locked with a password'),
              AppColors.accent),
          SizedBox(height: 12),
          body,
        ],
      ),
    );
  }

  Widget _locked() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!widget.compact) ...[
          Text(
              tr('اكتب كلمة السر لتفتحها. الرسالة بتنفتح على جهازك بس وما بتنحفظ بالسجل.',
                  "Enter the password to open it. It opens only on your device and isn't saved to history."),
              style: TextStyle(fontSize: 12.5, height: 1.5, color: AppColors.mut)),
          SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('secret-password'),
                controller: _pass,
                obscureText: !_show,
                autocorrect: false,
                enableSuggestions: false,
                textDirection: TextDirection.ltr,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _open(),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                style: TextStyle(fontSize: 15),
                decoration: fieldDecoration(
                  hint: tr('كلمة السر', 'Password'),
                  radius: 14,
                ).copyWith(
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  suffixIcon: IconButton(
                    tooltip: _show
                        ? tr('إخفاء كلمة السر', 'Hide password')
                        : tr('إظهار كلمة السر', 'Show password'),
                    icon: Icon(
                        _show
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                        color: AppColors.mut),
                    onPressed: () => setState(() => _show = !_show),
                  ),
                ),
              ),
            ),
            SizedBox(width: 8),
            Tap(
              onTap: _busy ? null : _open,
              semanticLabel: tr('افتح', 'Open'),
              child: Container(
                height: 48,
                padding: EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _busy
                      ? AppColors.lime.withValues(alpha: .5)
                      : AppColors.lime,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: _busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppColors.onLime))
                    : Text(tr('افتح', 'Open'),
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.onLime)),
              ),
            ),
          ],
        ),
        if (_error != null) ...[
          SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Row(children: [
              Icon(Icons.error_outline_rounded,
                  size: 16, color: AppColors.danger),
              SizedBox(width: 6),
              Expanded(
                child: Text(_error!,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.danger)),
              ),
            ]),
          ),
        ],
      ],
    );
  }

  Widget _opened() {
    final text = _clear!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: BoxConstraints(maxHeight: widget.compact ? 120 : 320),
          padding: EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.s2,
            borderRadius: BorderRadius.circular(14),
          ),
          child: SingleChildScrollView(
            child: SelectableText(
              text,
              textDirection: RegExp(r'[؀-ۿ]').hasMatch(text)
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              style: TextStyle(fontSize: 15, height: 1.6, color: AppColors.tx),
            ),
          ),
        ),
        SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _smallBtn(Icons.copy_rounded, tr('نسخ الرسالة', 'Copy message'),
                  () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (mounted) showToast(context, tr('انتسخت', 'Copied'));
              }),
            ),
            SizedBox(width: 8),
            Expanded(
              child: _smallBtn(
                  Icons.lock_outline_rounded, tr('سكّرها', 'Lock again'), _lock),
            ),
          ],
        ),
      ],
    );
  }

  Widget _smallBtn(IconData icon, String label, VoidCallback onTap) {
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        height: 44,
        padding: EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: AppColors.tx),
            SizedBox(width: 6),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx)),
            ),
          ],
        ),
      ),
    );
  }
}
