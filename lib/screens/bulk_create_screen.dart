import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/sheet_import.dart';
import '../data/sheet_pdf.dart';
import '../data/pro.dart';
import 'paywall_screen.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/event_kit.dart';

/// أقصى عدد رموز بالورقة الوحدة (أكثر من هيك الطباعة بتصير ثقيلة على الجوال).
const kMaxBulkCodes = 500;

/// إنشاء بالجملة: جدول (إكسل أو CSV أو قائمة ملصوقة) → ورقة PDF فيها
/// رمز لكل سطر، جاهزة للطباعة والقص.
class BulkCreateScreen extends StatefulWidget {
  const BulkCreateScreen({super.key, this.stickers = false});

  /// يفتح على ورقة ستيكرات مرقّمة.
  final bool stickers;

  @override
  State<BulkCreateScreen> createState() => _BulkCreateScreenState();
}

class _BulkCreateScreenState extends State<BulkCreateScreen> {
  SheetTable? _table;
  String? _fileName;
  bool _paste = false;
  bool _seq = false;
  final _pasteCtl = TextEditingController();
  final _seqPrefix = TextEditingController();
  final _seqStart = TextEditingController(text: '1');
  final _seqCount = TextEditingController(text: '40');
  final _titleCtl = TextEditingController();
  Timer? _pasteTimer;

  bool _header = false;
  int _contentCol = 0;
  int _labelCol = -1;
  SheetGrid _grid = SheetGrid.g3x4;
  bool _showLabel = true;
  bool _showNumber = false;
  bool _busy = false;

  // النتيجة المحسوبة.
  List<SheetCode> _codes = const [];
  int _emptyRows = 0;
  int _tooLong = 0;
  int _over = 0;

  // آخر PDF (حتى الطباعة ثم المشاركة ما يعيدوا البناء).
  Uint8List? _pdf;
  String _pdfKey = '';

  @override
  void initState() {
    super.initState();
    if (widget.stickers) {
      _grid = SheetGrid.s4x10;
      _showNumber = true;
      _seq = true;
      _seqPrefix.text = tr('صنف-', 'ITEM-');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _buildSeq();
      });
    }
  }

  /// أرقام متسلسلة: البادئة + الرقم (بأصفار قدّامه حتى يترتبوا).
  void _buildSeq() {
    final start =
        int.tryParse(westernDigits(_seqStart.text.trim())) ?? 1;
    final count = (int.tryParse(westernDigits(_seqCount.text.trim())) ?? 0)
        .clamp(0, kMaxBulkCodes);
    final width = '${start + count - 1}'.length.clamp(3, 9);
    final prefix = _seqPrefix.text.trim();
    final rows = [
      for (var i = 0; i < count; i++)
        () {
          final code = '$prefix${'${start + i}'.padLeft(width, '0')}';
          return [code, code];
        }(),
    ];
    _table = rows.isEmpty ? null : SheetTable(rows);
    _fileName = null;
    _header = false;
    _contentCol = 0;
    _labelCol = 1;
    if (_titleCtl.text.trim().isEmpty && widget.stickers) {
      _titleCtl.text = tr('ستيكرات', 'Stickers');
    }
    _recompute();
  }

  @override
  void dispose() {
    _pasteTimer?.cancel();
    _seqPrefix.dispose();
    _seqStart.dispose();
    _seqCount.dispose();
    _pasteCtl.dispose();
    _titleCtl.dispose();
    super.dispose();
  }

  // ───────────── البيانات ─────────────

  void _setTable(SheetTable? t, {String? fileName}) {
    _table = t;
    _fileName = fileName;
    if (t != null && !t.isEmpty) {
      _header = t.looksLikeHeader;
      _guessColumns();
    }
    _recompute();
  }

  void _guessColumns() {
    final t = _table!;
    var content = t.guessColumn([
      'link',
      'url',
      'content',
      'code',
      'الرابط',
      'رابط',
      'المحتوى',
      'الرمز',
      'الكود',
      'كود',
    ], header: _header);
    if (content < 0) {
      // أول عمود فيه روابط، وإلا الأول.
      final rows = t.dataRows(header: _header).take(20);
      for (var c = 0; c < t.columnCount && content < 0; c++) {
        if (rows.any((r) => RegExp(r'^(https?://|www\.)', caseSensitive: false)
            .hasMatch(SheetTable.cell(r, c)))) {
          content = c;
        }
      }
    }
    _contentCol = content < 0 ? 0 : content;
    var label = t.guessColumn(
        ['name', 'label', 'title', 'الاسم', 'اسم', 'العنوان'],
        header: _header);
    if (label == _contentCol) label = -1;
    if (label < 0 && t.columnCount == 2) label = 1 - _contentCol;
    _labelCol = label;
  }

  void _recompute() {
    final t = _table;
    final codes = <SheetCode>[];
    var empty = 0, long = 0, over = 0;
    if (t != null) {
      if (_contentCol >= t.columnCount) _contentCol = 0;
      if (_labelCol >= t.columnCount) _labelCol = -1;
      for (final r in t.dataRows(header: _header)) {
        final data = SheetTable.cell(r, _contentCol).trim();
        if (data.isEmpty) {
          empty++;
          continue;
        }
        if (codes.length >= kMaxBulkCodes) {
          over++;
          continue;
        }
        // فحص سريع: النص القصير أكيد بيتسع، والطويل بنجربه فعليًا.
        if (utf8.encode(data).length > 900 && !qrFits(data)) long++;
        codes.add(SheetCode(
          data,
          label: _labelCol >= 0 ? SheetTable.cell(r, _labelCol).trim() : '',
          number: codes.length + 1,
        ));
      }
    }
    setState(() {
      _codes = codes;
      _emptyRows = empty;
      _tooLong = long;
      _over = over;
      _pdf = null;
    });
  }

  Future<void> _pickFile() async {
    if (_busy) return;
    final picked = await pickSheet(context);
    if (picked == null || !mounted) return;
    _pasteTimer?.cancel();
    _paste = false;
    _seq = false;
    _setTable(picked.table, fileName: picked.name);
    if (_titleCtl.text.trim().isEmpty) {
      final base = picked.name.replaceAll(RegExp(r'\.[^.]+$'), '');
      _titleCtl.text = base;
    }
  }

  void _onPaste(String v) {
    _pasteTimer?.cancel();
    _pasteTimer = Timer(Duration(milliseconds: 300), () {
      if (!mounted) return;
      final t = v.trim().isEmpty ? null : parseCsv(v);
      final first = _table == null;
      _table = t;
      _fileName = null;
      if (t != null && (first || _contentCol >= t.columnCount)) {
        _header = t.looksLikeHeader;
        _guessColumns();
      }
      _recompute();
    });
  }

  void _clear() {
    _pasteTimer?.cancel();
    _pasteCtl.clear();
    _setTable(null);
  }

  // ───────────── الـ PDF ─────────────

  String get _key => [
        _codes.length,
        _codes.isEmpty ? '' : _codes.first.data,
        _codes.isEmpty ? '' : _codes.last.data,
        _grid.name,
        _showLabel,
        _showNumber,
        _titleCtl.text.trim(),
        _contentCol,
        _labelCol,
        _header,
      ].join('|');

  Future<Uint8List?> _buildPdf() async {
    final key = _key;
    if (_pdf != null && key == _pdfKey) return _pdf;
    setState(() => _busy = true);
    try {
      final pdf = await buildQrSheetPdf(
        _codes,
        grid: _grid,
        showLabel: _showLabel && _labelCol >= 0,
        showNumber: _showNumber,
        title: _titleCtl.text.trim(),
        kit: PdfTextKit(scale: _codes.length > 200 ? 3 : 4),
      );
      _pdf = pdf;
      _pdfKey = key;
      return pdf;
    } catch (_) {
      if (mounted) {
        showToast(
            context,
            tr('ما قدرنا نجهّز الورقة، جرّب مرة ثانية',
                "Couldn't build the sheet, try again"));
      }
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _pdfName =>
      safeFileName(_titleCtl.text, tr('رموز_رمز', 'ramz_codes'));

  Future<void> _print() async {
    if (_busy || _codes.isEmpty) return;
    if (!await requirePro(context, ProFeature.bulk) || !mounted) return;
    final pdf = await _buildPdf();
    if (pdf == null || !mounted) return;
    await printPdf(context, pdf, _pdfName);
  }

  Future<void> _share(BuildContext btn) async {
    if (_busy || _codes.isEmpty) return;
    final origin = originOf(btn);
    if (!await requirePro(context, ProFeature.bulk) || !mounted) return;
    final pdf = await _buildPdf();
    if (pdf == null || !mounted) return;
    await sharePdf(context, pdf, '$_pdfName.pdf', origin: origin);
  }

  // ───────────── الواجهة ─────────────

  @override
  Widget build(BuildContext context) {
    final pages = (_codes.length / _grid.perPage).ceil();
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: widget.stickers
                  ? tr('ورقة ستيكرات', 'Sticker sheet')
                  : tr('إنشاء بالجملة', 'Bulk create'),
              subtitle: widget.stickers
                  ? tr('رموز مرقّمة على ورق A4، جاهزة للصق',
                      'Numbered codes on A4, ready to stick')
                  : tr('رمز لكل سطر بجدولك، بورقة وحدة للطباعة',
                      'One code per row, on a print-ready sheet'),
              busy: _busy,
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.only(top: 6, bottom: 16),
                children: [
                  _source(),
                  if (_table == null && !_seq)
                    _howTo()
                  else if (_table != null) ...[
                    if (!_seq) _columns(),
                    _layout(pages),
                  ],
                ],
              ),
            ),
            if (_codes.isNotEmpty) _actions(),
          ],
        ),
      ),
    );
  }

  Widget _source() => Panel(
        title: tr('من وين الرموز؟', 'Where are the codes from?'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              PickChip(
                label: tr('ملف إكسل أو CSV', 'Excel or CSV file'),
                icon: Icons.upload_file_rounded,
                selected: !_paste && _fileName != null,
                onTap: _pickFile,
              ),
              PickChip(
                label: tr('الصق قائمة', 'Paste a list'),
                icon: Icons.content_paste_rounded,
                selected: _paste,
                onTap: () {
                  if (_paste) return;
                  setState(() {
                    _paste = true;
                    _seq = false;
                  });
                  _fileName = null;
                  _setTable(null);
                },
              ),
              PickChip(
                label: tr('أرقام متسلسلة', 'Numbered sequence'),
                icon: Icons.format_list_numbered_rounded,
                selected: _seq,
                onTap: () {
                  if (_seq) return;
                  setState(() {
                    _seq = true;
                    _paste = false;
                    _showNumber = true;
                  });
                  _buildSeq();
                },
              ),
            ]),
            if (_seq) ...[
              SizedBox(height: 12),
              TextField(
                controller: _seqPrefix,
                onChanged: (_) => _buildSeq(),
                maxLength: 120,
                buildCounter: arCounter,
                style: TextStyle(color: AppColors.tx, fontSize: 15),
                decoration: fieldDecoration(
                    hint: tr('قبل الرقم: INV- أو رابط ينتهي بـ /',
                        'Before the number: INV- or a link ending in /')),
              ),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _seqStart,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _buildSeq(),
                    style: TextStyle(color: AppColors.tx, fontSize: 15),
                    decoration: fieldDecoration(hint: tr('من رقم', 'Start at')),
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _seqCount,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _buildSeq(),
                    style: TextStyle(color: AppColors.tx, fontSize: 15),
                    decoration: fieldDecoration(hint: tr('كم واحد', 'How many')),
                  ),
                ),
              ]),
              if (_codes.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    tr('من ${_codes.first.data} لـ ${_codes.last.data}',
                        'From ${_codes.first.data} to ${_codes.last.data}'),
                    textDirection: TextDirection.ltr,
                    textAlign: isEn ? TextAlign.left : TextAlign.right,
                    style: TextStyle(fontSize: 12.5, color: AppColors.mut),
                  ),
                ),
            ],
            if (_paste) ...[
              SizedBox(height: 12),
              TextField(
                controller: _pasteCtl,
                onChanged: _onPaste,
                minLines: 4,
                maxLines: 8,
                style:
                    TextStyle(color: AppColors.tx, fontSize: 14, height: 1.5),
                decoration: fieldDecoration(
                    hint: tr(
                        'كل سطر رمز. للاسم حطه بعد فاصلة:\nhttps://menu.example.com/1, طاولة ١',
                        'One code per line. Add a name after a comma:\nhttps://menu.example.com/1, Table 1')),
              ),
            ],
            if (_fileName != null && _table != null) ...[
              SizedBox(height: 12),
              Row(children: [
                Icon(Icons.description_outlined,
                    size: 20, color: AppColors.accent),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _fileName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.tx),
                  ),
                ),
                Text(
                    tr('${arDigits(_table!.rows.length)} سطر',
                        '${_table!.rows.length} rows'),
                    style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
                SizedBox(width: 4),
                IconButton(
                  tooltip: tr('شيل الملف', 'Remove file'),
                  icon: Icon(Icons.close_rounded, color: AppColors.mut),
                  onPressed: _clear,
                ),
              ]),
            ],
          ],
        ),
      );

  Widget _howTo() => Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(Icons.grid_view_rounded, color: AppColors.accent),
              SizedBox(width: 10),
              Expanded(
                child: Text(tr('كيف بتشتغل؟', 'How it works'),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.tx)),
              ),
            ]),
            SizedBox(height: 10),
            for (final (i, s) in [
              tr('جهّز جدول فيه عمود روابط أو نصوص، وعمود أسماء إذا بدك.',
                  'Prepare a sheet with a column of links or text, and names if you like.'),
              tr('اختار العمود اللي بيصير رمز، والعمود اللي بينكتب تحته.',
                  'Pick the column that becomes the code, and the one printed under it.'),
              tr('اطبع الورقة وقصّ على الخطوط. مثلًا: رمز لكل طاولة بالمطعم.',
                  'Print and cut along the lines. E.g. a code for every table.'),
            ].indexed)
              Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: AppColors.limeSoft,
                          borderRadius: BorderRadius.circular(8)),
                      child: Text(arDigits(i + 1),
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accent)),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(s,
                          style: TextStyle(
                              fontSize: 14, height: 1.5, color: AppColors.tx2)),
                    ),
                  ],
                ),
              ),
            Text(
                tr('بيقبل .xlsx و .csv، لحد ${arDigits(kMaxBulkCodes)} رمز بالمرة.',
                    'Accepts .xlsx and .csv, up to $kMaxBulkCodes codes at once.'),
                style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
          ],
        ),
      );

  Widget _columns() {
    final t = _table!;
    final names = t.columnNames(
        header: _header,
        fallback: (n) => tr('عمود ${arDigits(n)}', 'Column $n'));
    final dataCount = t.dataRows(header: _header).length;
    return Panel(
      title: tr('الأعمدة', 'Columns'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchRow(
            label: tr('أول سطر عناوين', 'First row is headers'),
            sub: tr('ما بيصير رمز', "It won't become a code"),
            value: _header,
            onChanged: t.rows.length < 2
                ? (_) {}
                : (v) {
                    _header = v;
                    _recompute();
                  },
          ),
          SizedBox(height: 10),
          _subLabel(tr('شو اللي بيصير رمز؟', 'What becomes the code?')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var c = 0; c < names.length; c++)
              PickChip(
                label: names[c],
                selected: c == _contentCol,
                onTap: () {
                  _contentCol = c;
                  if (_labelCol == c) _labelCol = -1;
                  _recompute();
                },
              ),
          ]),
          SizedBox(height: 14),
          _subLabel(tr(
              'الاسم تحت الرمز (اختياري)', 'Name under the code (optional)')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            PickChip(
              label: tr('بدون', 'None'),
              selected: _labelCol < 0,
              onTap: () {
                _labelCol = -1;
                _recompute();
              },
            ),
            for (var c = 0; c < names.length; c++)
              if (c != _contentCol)
                PickChip(
                  label: names[c],
                  selected: c == _labelCol,
                  onTap: () {
                    _labelCol = c;
                    _recompute();
                  },
                ),
          ]),
          SizedBox(height: 14),
          SheetPreview(
            table: t,
            header: _header,
            highlight: {_contentCol, if (_labelCol >= 0) _labelCol},
          ),
          if (dataCount > 6)
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                  tr('وكمان ${arDigits(dataCount - 6)} سطر…',
                      'and ${dataCount - 6} more rows…'),
                  style: TextStyle(fontSize: 12, color: AppColors.dim)),
            ),
          SizedBox(height: 6),
          if (_codes.isEmpty)
            NoteLine(
                tr('العمود اللي اخترته فاضي. اختار عمود ثاني.',
                    'The chosen column is empty. Pick another one.'),
                danger: true)
          else
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                tr('رح يطلع ${arDigits(_codes.length)} رمز',
                    '${_codes.length} codes'),
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent),
              ),
            ),
          if (_over > 0)
            NoteLine(tr(
                'الحد ${arDigits(kMaxBulkCodes)} رمز بالمرة، فرح نطبع أول ${arDigits(kMaxBulkCodes)} بس. قسّم الملف لملفات أصغر للباقي (${arDigits(_over)}).',
                'The limit is $kMaxBulkCodes codes at once, so only the first $kMaxBulkCodes will print. Split the file for the other $_over.')),
          if (_emptyRows > 0)
            NoteLine(
                tr('${arDigits(_emptyRows)} سطر فاضي بهالعمود رح ينترك.',
                    '$_emptyRows empty rows will be skipped.'),
                icon: Icons.remove_circle_outline_rounded),
          if (_tooLong > 0)
            NoteLine(
                tr('${arDigits(_tooLong)} خانة طويلة كثير وما بتتسع برمز، رح تطلع فاضية.',
                    '$_tooLong cells are too long for a code and will be blank.'),
                danger: true),
        ],
      ),
    );
  }

  Widget _subLabel(String s) => Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: Text(s,
            style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.tx2)),
      );

  Widget _layout(int pages) => Panel(
        title: tr('شكل الورقة', 'Sheet layout'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final g in SheetGrid.sheets)
                PickChip(
                  label: switch (g) {
                    SheetGrid.g2x3 =>
                      tr('${g.label} · كبار', '${g.label} · large'),
                    SheetGrid.g3x4 =>
                      tr('${g.label} · وسط', '${g.label} · medium'),
                    _ => tr('${g.label} · صغار', '${g.label} · small'),
                  },
                  selected: g == _grid,
                  onTap: () => setState(() => _grid = g),
                ),
            ]),
            SizedBox(height: 12),
            Text(tr('ورق ستيكرات', 'Sticker sheets'),
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tx2)),
            SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final g in SheetGrid.stickers)
                PickChip(
                  label: tr('${g.label} · ${arDigits(g.perPage)} ستيكر',
                      '${g.label} · ${g.perPage} labels'),
                  icon: Icons.sell_outlined,
                  selected: g == _grid,
                  onTap: () => setState(() => _grid = g),
                ),
            ]),
            if (_codes.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  tr('${arDigits(_grid.perPage)} رمز بالصفحة · ${pages == 1 ? 'صفحة وحدة' : '${arDigits(pages)} صفحات'} A4',
                      '${_grid.perPage} per page · $pages A4 ${pages == 1 ? 'page' : 'pages'}'),
                  style: TextStyle(fontSize: 12.5, color: AppColors.mut),
                ),
              ),
            SizedBox(height: 8),
            SwitchRow(
              label: tr('الاسم تحت الرمز', 'Name under the code'),
              sub: _labelCol < 0
                  ? tr('اختار عمود الاسم فوق', 'Pick a name column above')
                  : null,
              value: _showLabel && _labelCol >= 0,
              onChanged: (v) => setState(() => _showLabel = v),
            ),
            SwitchRow(
              label: _grid.sticker
                  ? tr('رقم كبير جنب الرمز', 'Big number next to the code')
                  : tr('رقم بزاوية كل رمز', 'Number in the corner'),
              value: _showNumber,
              onChanged: (v) => setState(() => _showNumber = v),
            ),
            SizedBox(height: 10),
            TextField(
              controller: _titleCtl,
              onChanged: (_) => setState(() {}),
              maxLength: 60,
              buildCounter: arCounter,
              style: TextStyle(color: AppColors.tx, fontSize: 15),
              decoration: fieldDecoration(
                  hint: tr('عنوان أسفل الصفحة (اختياري)',
                      'Footer title (optional)')),
            ),
          ],
        ),
      );

  Widget _actions() => Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: AppColors.bg,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Row(children: [
          Expanded(
            child: PrimaryButton(
              label: tr('اطبع ${arDigits(_codes.length)} رمز',
                  'Print ${_codes.length} codes'),
              icon: Icons.print_rounded,
              iconFirst: true,
              onTap: _busy ? null : _print,
            ),
          ),
          SizedBox(width: 10),
          Builder(
            builder: (btn) => IconBtn(
              icon: Icons.ios_share_rounded,
              label: tr('شارك الـ PDF', 'Share PDF'),
              size: 58,
              onTap: _busy ? null : () => _share(btn),
            ),
          ),
        ]),
      );
}
