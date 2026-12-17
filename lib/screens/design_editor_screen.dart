import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/brand_kit.dart';
import '../data/history_store.dart';
import '../data/pro.dart';
import '../data/qr_item.dart';
import '../design/design_brand.dart';
import '../design/design_doc.dart';
import '../l10n.dart';
import '../native/capture_guard.dart';
import '../posters/poster_templates.dart';
import '../theme.dart';
import '../widgets/animated_export_sheet.dart';
import '../widgets/color_picker.dart';
import '../widgets/common.dart';
import '../widgets/qr_view.dart';
import 'brand_kit_screen.dart';
import 'paywall_screen.dart';

const _kDraftKey = 'design_draft_v1';

/// تصميم من الصفر: لوحة فاضية، والمستخدم بيضيف الرمز والنصوص والأشكال
/// والملصقات والصور، وبيحركها ويكبّرها ويلفّها بإيده.
///
/// المجاني بيجرّب كل اشي، والحفظ والمشاركة من برو.
class DesignEditorScreen extends StatefulWidget {
  const DesignEditorScreen({super.key, this.item, this.initial, this.selected});

  /// الرمز اللي بنبدأ فيه (إذا null بناخذ آخر رمز بالسجل).
  final QrItem? item;

  /// تصميم جاهز (للاختبارات والمعاينة).
  final DesignDoc? initial;

  /// طبقة مختارة من البداية (للمعاينة).
  final String? selected;

  @override
  State<DesignEditorScreen> createState() => _DesignEditorScreenState();
}

enum _Mode { move, handle }

class _DesignEditorScreenState extends State<DesignEditorScreen> {
  late DesignDoc _doc;
  String? _sel;
  int _ver = 0;
  final _undo = <String>[];
  final _redo = <String>[];
  bool _busy = false;

  // حالة السحب.
  _Mode? _mode;
  String? _pending;
  late DesignLayer _start;
  Offset _startFocal = Offset.zero;
  Offset _startVec = Offset.zero;
  bool _snapX = false, _snapY = false;
  Size _canvas = Size.zero;

  bool get _pro => Pro.instance.isPro;

  QrItem? get _defaultItem {
    if (widget.item != null) return widget.item;
    final items = [...HistoryStore.instance.items]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items.isEmpty ? null : items.first;
  }

  QrItem? _lookup(String id) {
    if (widget.item?.id == id) return widget.item;
    for (final i in HistoryStore.instance.items) {
      if (i.id == id) return i;
    }
    return null;
  }

  DesignLayer? get _layer {
    for (final l in _doc.layers) {
      if (l.id == _sel) return l;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _doc = widget.initial ?? _starter();
    _sel = widget.selected;
    if (widget.initial == null && widget.item == null) _restoreDraft();
  }

  Future<void> _restoreDraft() async {
    final p = await SharedPreferences.getInstance();
    final d = DesignDoc.decode(p.getString(_kDraftKey));
    if (d == null || d.layers.isEmpty || !mounted) return;
    setState(() {
      _doc = d;
      _ver++;
    });
  }

  Future<void> _saveDraft() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kDraftKey, _doc.encode());
    } catch (_) {}
  }

  /// بداية جديدة، بهوية العلامة إذا محفوظة.
  DesignDoc _starter() {
    final d = DesignDoc.starter(_defaultItem);
    if (BrandKit.instance.active) applyBrandTo(d);
    return d;
  }

  Future<void> _applyBrand() async {
    if (!BrandKit.instance.isSet) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const BrandKitScreen()));
      if (!mounted || !BrandKit.instance.isSet) return;
    }
    _change(() => applyBrandTo(_doc));
    showToast(context, tr('لبّسنا التصميم هويتك', 'Your brand is on the design'));
  }

  // ------------------- التعديل والتراجع -------------------

  void _snapshot() {
    _undo.add(_doc.encode());
    if (_undo.length > 60) _undo.removeAt(0);
    _redo.clear();
  }

  /// تعديل كامل بخطوة تراجع وحدة.
  void _change(void Function() f) {
    _snapshot();
    setState(() {
      f();
      _ver++;
    });
    _saveDraft();
  }

  /// بداية تعديل مستمر (سلايدر أو كتابة): خطوة تراجع وحدة للكل.
  void _begin() => _snapshot();
  void _live(void Function() f) => setState(() {
        f();
        _ver++;
      });
  void _end() => _saveDraft();

  void _undoStep() {
    if (_undo.isEmpty) return;
    _redo.add(_doc.encode());
    setState(() {
      _doc = DesignDoc.decode(_undo.removeLast())!;
      if (_layer == null) _sel = null;
      _ver++;
    });
    _saveDraft();
  }

  void _redoStep() {
    if (_redo.isEmpty) return;
    _undo.add(_doc.encode());
    setState(() {
      _doc = DesignDoc.decode(_redo.removeLast())!;
      if (_layer == null) _sel = null;
      _ver++;
    });
    _saveDraft();
  }

  void _add(DesignLayer l) => _change(() {
        _doc.layers.add(l);
        _sel = l.id;
      });

  // ------------------- اللمس -------------------

  DesignLayer? _hit(Offset p) {
    for (final l in _doc.layers.reversed) {
      if (hitLayer(l, p, _canvas, item: _lookup(l.itemId))) return l;
    }
    return null;
  }

  Offset _handlePos(DesignLayer l) {
    final s = layerSize(l, _canvas, item: _lookup(l.itemId));
    final c = layerCenter(l, _canvas);
    final v = Offset(s.width / 2, math.max(s.height / 2, 14));
    return c +
        Offset(v.dx * math.cos(l.rot) - v.dy * math.sin(l.rot),
            v.dx * math.sin(l.rot) + v.dy * math.cos(l.rot));
  }

  void _onTapUp(TapUpDetails d) {
    final h = _hit(d.localPosition);
    setState(() => _sel = h?.id);
  }

  void _onDoubleTap() {
    final l = _layer;
    if (l != null && l.kind == LayerKind.text) _editText(l);
  }

  void _onScaleStart(ScaleStartDetails d) {
    final p = d.localFocalPoint;
    final cur = _layer;
    DesignLayer? target;
    if (cur != null && (p - _handlePos(cur)).distance < 28) {
      _mode = _Mode.handle;
      target = cur;
      _startVec = p - layerCenter(cur, _canvas);
    } else {
      target = _hit(p);
      if (target == null && cur != null && d.pointerCount >= 2) target = cur;
      _mode = target == null ? null : _Mode.move;
    }
    if (target == null) return;
    _pending = _doc.encode();
    _start = target.copy();
    _startFocal = p;
    if (_sel != target.id) setState(() => _sel = target!.id);
  }

  void _scaleTo(DesignLayer l, double k) {
    k = k.clamp(0.08 / math.max(_start.w, 0.01), 3.0 / math.max(_start.w, 0.01));
    l.w = _start.w * k;
    l.h = _start.h * k;
    l.size = _start.size * k;
  }

  double _snapAngle(double a) {
    const q = math.pi / 2;
    final n = (a / q).roundToDouble();
    return (a - n * q).abs() < 0.06 ? n * q : a;
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    final l = _layer;
    if (_mode == null || l == null) return;
    if (_pending != null) {
      _undo.add(_pending!);
      if (_undo.length > 60) _undo.removeAt(0);
      _redo.clear();
      _pending = null;
    }
    final p = d.localFocalPoint;
    setState(() {
      if (_mode == _Mode.handle) {
        final v = p - layerCenter(l, _canvas);
        if (_startVec.distance > 1) _scaleTo(l, v.distance / _startVec.distance);
        l.rot = _snapAngle(_start.rot + (v.direction - _startVec.direction));
      } else {
        final dx = (p - _startFocal).dx / _canvas.width;
        final dy = (p - _startFocal).dy / _canvas.height;
        var x = _start.x + dx, y = _start.y + dy;
        _snapX = (x - 0.5).abs() * _canvas.width < 6;
        _snapY = (y - 0.5).abs() * _canvas.height < 6;
        if (_snapX) x = 0.5;
        if (_snapY) y = 0.5;
        l.x = x.clamp(-0.2, 1.2);
        l.y = y.clamp(-0.2, 1.2);
        if (d.pointerCount >= 2) {
          _scaleTo(l, d.scale);
          l.rot = _snapAngle(_start.rot + d.rotation);
        }
      }
      _ver++;
    });
  }

  void _onScaleEnd(ScaleEndDetails d) {
    final changed = _pending == null && _mode != null;
    _mode = null;
    _pending = null;
    setState(() => _snapX = _snapY = false);
    if (changed) _saveDraft();
  }

  // ------------------- إضافة طبقات -------------------

  void _addText() {
    final l = DesignLayer(
      id: newLayerId(),
      kind: LayerKind.text,
      y: 0.35,
      w: 0.8,
      text: tr('نص جديد', 'New text'),
      size: 0.08,
      color: _contrast(),
    );
    _add(l);
    _editText(l, fresh: true);
  }

  /// لون نص واضح فوق الخلفية.
  int _contrast() {
    final c = Color(_doc.bg == BgKind.photo ? 0xFF000000 : _doc.c1);
    return c.computeLuminance() > 0.5 ? 0xFF111418 : 0xFFFFFFFF;
  }

  Future<void> _addQr() async {
    final item = await _pickItem();
    if (item == null) return;
    _add(DesignLayer(
        id: newLayerId(),
        kind: LayerKind.qr,
        w: 0.5,
        h: 0.5,
        itemId: item.id,
        radius: 0.06));
  }

  Future<void> _addShape() async {
    final s = await _pickShape();
    if (s == null) return;
    _add(DesignLayer(
      id: newLayerId(),
      kind: LayerKind.shape,
      shape: s,
      w: s == ShapeKind.line ? 0.6 : 0.4,
      h: s == ShapeKind.line
          ? 0.012
          : s == ShapeKind.pill
              ? 0.14
              : 0.4,
      color: 0xFFC6F432,
    ));
  }

  Future<void> _addSticker() async {
    final i = await _pickSticker();
    if (i == null) return;
    _add(DesignLayer(
        id: newLayerId(),
        kind: LayerKind.sticker,
        icon: i,
        w: 0.2,
        h: 0.2,
        color: 0xFFFFD54A));
  }

  Future<String?> _pickPhoto() async {
    try {
      final x = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 2048, maxHeight: 2048);
      if (x == null) return null;
      final bytes = await x.readAsBytes();
      final name = await LogoStore.instance.save(bytes);
      await LogoStore.instance.load(name);
      return name;
    } catch (_) {
      if (mounted) {
        showToast(context, tr('ما قدرنا نفتح الصورة', "Couldn't open the image"));
      }
      return null;
    }
  }

  Future<void> _addImage() async {
    final name = await _pickPhoto();
    if (name == null) return;
    final img = LogoStore.instance.image(name);
    final ratio = img == null ? 1.0 : img.height / img.width;
    _add(DesignLayer(
        id: newLayerId(),
        kind: LayerKind.image,
        image: name,
        w: 0.5,
        h: 0.5 * ratio,
        radius: 0.06));
  }

  Future<void> _replaceImage(DesignLayer l) async {
    final name = await _pickPhoto();
    if (name == null) return;
    final img = LogoStore.instance.image(name);
    _change(() {
      l.image = name;
      if (img != null) l.h = l.w * img.height / img.width;
    });
  }

  // ------------------- أوامر الطبقة -------------------

  void _delete(DesignLayer l) => _change(() {
        _doc.layers.removeWhere((e) => e.id == l.id);
        _sel = null;
      });

  void _duplicate(DesignLayer l) {
    final c = l.copy(id: newLayerId())
      ..x = l.x + 0.04
      ..y = l.y + 0.03;
    _add(c);
  }

  void _toFront(DesignLayer l) => _change(() {
        _doc.layers
          ..remove(l)
          ..add(l);
      });

  void _toBack(DesignLayer l) => _change(() {
        _doc.layers
          ..remove(l)
          ..insert(0, l);
      });

  void _resetRotation(DesignLayer l) => _change(() => l.rot = 0);

  // ------------------- الحفظ والمشاركة -------------------

  Future<bool> _unlocked() async {
    if (_pro) return true;
    return requirePro(context, ProFeature.design);
  }

  Future<Uint8List> _png() =>
      renderDesignPng(_doc, _lookup, watermark: !_pro);

  String get _fileName =>
      'ramz_design_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (_) {
      if (mounted) {
        showToast(context, tr('صار خطأ، جرّب مرة ثانية', 'Something went wrong, try again'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!await _unlocked()) return;
    await _run(() async {
      final png = await _png();
      if (!await Gal.hasPermission()) {
        if (!await Gal.requestPermission()) {
          if (mounted) {
            showToast(context,
                tr('لازم تسمح بحفظ الصور من الإعدادات', 'Allow saving photos in Settings'));
          }
          return;
        }
      }
      await Gal.putImageBytes(png, name: _fileName);
      if (mounted) showToast(context, tr('انحفظ التصميم بالصور', 'Saved to Photos'));
    });
  }

  Future<void> _share(Rect? origin) async {
    if (!await _unlocked()) return;
    await _run(() async {
      final png = await _png();
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$_fileName.png');
      await file.writeAsBytes(png, flush: true);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        sharePositionOrigin: origin,
      ));
    });
  }

  // ------------------- الواجهة -------------------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Pro.instance, HistoryStore.instance]),
      builder: (context, _) => Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(
            children: [
              _topBar(),
              Expanded(child: _canvasArea()),
              if (!_pro && _sel == null) _tryBanner(),
              _panel(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() => Padding(
        padding: EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Row(
          children: [
            IconBtn(
              icon: Directionality.of(context) == TextDirection.rtl
                  ? Icons.arrow_forward_rounded
                  : Icons.arrow_back_rounded,
              label: tr('رجوع', 'Back'),
              onTap: () => Navigator.of(context).maybePop(),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                tr('تصميمك', 'Your design'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.tx),
              ),
            ),
            _smallIcon(Icons.undo_rounded, tr('تراجع', 'Undo'),
                _undo.isEmpty ? null : _undoStep),
            _smallIcon(Icons.redo_rounded, tr('إعادة', 'Redo'),
                _redo.isEmpty ? null : _redoStep),
            _smallIcon(Icons.movie_filter_outlined,
                tr('متحرك للستوري', 'Animated for stories'),
                _busy
                    ? null
                    : () => showAnimatedExportSheet(context,
                        png: _png, fileName: '${_fileName}_story')),
            SizedBox(width: 4),
            Builder(builder: (ctx) {
              return _smallIcon(Icons.ios_share_rounded, tr('مشاركة', 'Share'),
                  _busy
                      ? null
                      : () {
                          final box = ctx.findRenderObject() as RenderBox?;
                          _share(box == null
                              ? null
                              : box.localToGlobal(Offset.zero) & box.size);
                        });
            }),
            SizedBox(width: 6),
            Tap(
              onTap: _busy ? null : _save,
              semanticLabel: _pro ? tr('حفظ', 'Save') : tr('افتح برو', 'Unlock'),
              child: Container(
                height: 40,
                padding: EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_busy)
                      SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.onLime))
                    else
                      Icon(_pro ? Icons.download_rounded : Icons.lock_open_rounded,
                          size: 18, color: AppColors.onLime),
                    SizedBox(width: 6),
                    Text(_pro ? tr('حفظ', 'Save') : tr('احفظ', 'Save'),
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.onLime)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _smallIcon(IconData icon, String label, VoidCallback? onTap) => Tap(
        onTap: onTap,
        semanticLabel: label,
        child: SizedBox(
          width: 38,
          height: 40,
          child: Icon(icon,
              size: 22,
              color: onTap == null ? AppColors.dim : AppColors.tx),
        ),
      );

  Widget _canvasArea() => LayoutBuilder(builder: (context, box) {
        final aspect = _doc.size.aspect;
        final maxW = box.maxWidth - 32, maxH = box.maxHeight - 20;
        var w = maxW, h = w * aspect;
        if (h > maxH) {
          h = maxH;
          w = h / aspect;
        }
        _canvas = Size(w, h);
        final layer = _layer;
        return Center(
          child: ProCaptureGuard(
            active: !_pro,
            feature: ProFeature.design,
            child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .35),
                  blurRadius: 30,
                  offset: Offset(0, 14),
                  spreadRadius: -10,
                ),
              ],
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: _onTapUp,
              onDoubleTap: _onDoubleTap,
              onScaleStart: _onScaleStart,
              onScaleUpdate: _onScaleUpdate,
              onScaleEnd: _onScaleEnd,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: DesignPainter(_doc, _lookup,
                            watermark: !_pro, guard: !_pro, version: _ver),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _SelectionPainter(
                        layer: layer,
                        size: layer == null
                            ? Size.zero
                            : layerSize(layer, _canvas, item: _lookup(layer.itemId)),
                        center: layer == null
                            ? Offset.zero
                            : layerCenter(layer, _canvas),
                        snapX: _snapX,
                        snapY: _snapY,
                        color: AppColors.lime,
                        version: _ver,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        );
      });

  Widget _tryBanner() => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Tap(
          onTap: () => showPaywall(context, feature: ProFeature.design),
          semanticLabel: tr('برو', 'Pro'),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.s1,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.limeLine),
            ),
            child: Row(
              children: [
                ProBadge(small: true),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr('جرّب كل اشي ببلاش، والحفظ بدون علامة مع برو',
                        'Try everything free. Save without the mark with Pro'),
                    style: TextStyle(fontSize: 12.5, color: AppColors.tx2),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _panel() {
    final l = _layer;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.s1,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      padding: EdgeInsets.fromLTRB(0, 10, 0, 10),
      child: l == null ? _toolsRow() : _layerPanel(l),
    );
  }

  Widget _toolsRow() => SizedBox(
        height: 72,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 12),
          children: [
            _tool(Icons.text_fields_rounded, tr('نص', 'Text'), _addText),
            _tool(Icons.qr_code_2_rounded, tr('رمز', 'Code'), _addQr),
            _tool(Icons.category_outlined, tr('شكل', 'Shape'), _addShape),
            _tool(Icons.emoji_emotions_outlined, tr('ملصق', 'Sticker'), _addSticker),
            _tool(Icons.image_outlined, tr('صورة', 'Photo'), _addImage),
            _tool(Icons.format_color_fill_rounded, tr('الخلفية', 'Background'),
                _backgroundSheet),
            _tool(Icons.workspace_premium_outlined, tr('هويتي', 'My brand'), _applyBrand),
            _tool(Icons.aspect_ratio_rounded, tr('المقاس', 'Size'), _sizeSheet),
            _tool(Icons.layers_outlined, tr('الطبقات', 'Layers'), _layersSheet),
          ],
        ),
      );

  Widget _tool(IconData icon, String label, VoidCallback onTap,
          {bool on = false}) =>
      Tap(
        onTap: onTap,
        semanticLabel: label,
        child: Container(
          width: 66,
          margin: EdgeInsets.symmetric(horizontal: 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 42,
                decoration: BoxDecoration(
                  color: on ? AppColors.chip : AppColors.s2,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: on ? AppColors.limeLine : AppColors.line),
                ),
                child: Icon(icon, size: 22, color: on ? AppColors.accent : AppColors.tx),
              ),
              SizedBox(height: 5),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: AppColors.tx2)),
            ],
          ),
        ),
      );

  String _kindLabel(LayerKind k) => switch (k) {
        LayerKind.text => tr('نص', 'Text'),
        LayerKind.qr => tr('الرمز', 'Code'),
        LayerKind.shape => tr('شكل', 'Shape'),
        LayerKind.sticker => tr('ملصق', 'Sticker'),
        LayerKind.image => tr('صورة', 'Photo'),
      };

  Widget _layerPanel(DesignLayer l) {
    final specific = <Widget>[
      if (l.kind == LayerKind.text) ...[
        _tool(Icons.edit_rounded, tr('عدّل النص', 'Edit text'), () => _editText(l)),
        _tool(Icons.font_download_outlined, tr('الخط', 'Font'), () => _fontSheet(l)),
        _tool(Icons.palette_outlined, tr('اللون', 'Colour'), () => _colorSheet(l)),
        _tool(
            switch (l.align) {
              0 => Icons.format_align_right_rounded,
              2 => Icons.format_align_left_rounded,
              _ => Icons.format_align_center_rounded,
            },
            tr('المحاذاة', 'Align'),
            () => _change(() => l.align = (l.align + 1) % 3)),
        _tool(Icons.format_bold_rounded, tr('عريض', 'Bold'),
            () => _change(() => l.bold = !l.bold),
            on: l.bold),
      ],
      if (l.kind == LayerKind.qr) ...[
        _tool(Icons.swap_horiz_rounded, tr('غيّر الرمز', 'Change code'), () async {
          final it = await _pickItem();
          if (it != null) _change(() => l.itemId = it.id);
        }),
        _tool(Icons.crop_square_rounded, tr('لوحة بيضاء', 'White plate'),
            () => _change(() => l.plate = !l.plate),
            on: l.plate),
        _tool(Icons.rounded_corner_rounded, tr('الزوايا', 'Corners'),
            () => _change(() => l.radius = l.radius > 0.1 ? 0 : l.radius + 0.06)),
      ],
      if (l.kind == LayerKind.shape) ...[
        _tool(Icons.category_outlined, tr('الشكل', 'Shape'), () async {
          final s = await _pickShape();
          if (s != null) _change(() => l.shape = s);
        }),
        _tool(Icons.palette_outlined, tr('اللون', 'Colour'), () => _colorSheet(l)),
        _tool(l.outline ? Icons.crop_din_rounded : Icons.square_rounded,
            l.outline ? tr('حدود', 'Outline') : tr('تعبئة', 'Fill'),
            () => _change(() => l.outline = !l.outline)),
      ],
      if (l.kind == LayerKind.sticker) ...[
        _tool(Icons.emoji_emotions_outlined, tr('الملصق', 'Sticker'), () async {
          final i = await _pickSticker();
          if (i != null) _change(() => l.icon = i);
        }),
        _tool(Icons.palette_outlined, tr('اللون', 'Colour'), () => _colorSheet(l)),
      ],
      if (l.kind == LayerKind.image) ...[
        _tool(Icons.image_outlined, tr('بدّل الصورة', 'Replace'), () => _replaceImage(l)),
        _tool(Icons.rounded_corner_rounded, tr('الزوايا', 'Corners'),
            () => _change(() => l.radius = l.radius >= 0.5
                ? 0
                : l.radius >= 0.06
                    ? 0.5
                    : 0.06)),
      ],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 10, 6),
          child: Row(
            children: [
              Text(_kindLabel(l.kind),
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.tx)),
              Spacer(),
              _smallIcon(Icons.content_copy_rounded, tr('نسخة', 'Duplicate'),
                  () => _duplicate(l)),
              _smallIcon(Icons.delete_outline_rounded, tr('احذف', 'Delete'),
                  () => _delete(l)),
              SizedBox(width: 4),
              Tap(
                onTap: () => setState(() => _sel = null),
                semanticLabel: tr('تم', 'Done'),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: Text(tr('تم', 'Done'),
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent)),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 72,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 12),
            children: [
              ...specific,
              _tool(Icons.flip_to_front_rounded, tr('لقدّام', 'Front'), () => _toFront(l)),
              _tool(Icons.flip_to_back_rounded, tr('لورا', 'Back'), () => _toBack(l)),
              if (l.rot != 0)
                _tool(Icons.rotate_left_rounded, tr('بدون لف', 'Straighten'),
                    () => _resetRotation(l)),
            ],
          ),
        ),
        _slider(
          tr('الحجم', 'Size'),
          l.w.clamp(0.05, 1.5),
          0.05,
          1.5,
          (v) {
            final k = v / l.w;
            l.w = v;
            l.h *= k;
            l.size *= k;
          },
        ),
        if (l.kind != LayerKind.qr)
          _slider(tr('الشفافية', 'Opacity'), l.opacity, 0.1, 1,
              (v) => l.opacity = v),
      ],
    );
  }

  Widget _slider(String label, double value, double min, double max,
          void Function(double) set) =>
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            SizedBox(
              width: 70,
              child: Text(label,
                  style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  activeTrackColor: AppColors.accent,
                  inactiveTrackColor: AppColors.line2,
                  thumbColor: AppColors.accent,
                  overlayShape: SliderComponentShape.noOverlay,
                ),
                child: Slider(
                  value: value.clamp(min, max),
                  min: min,
                  max: max,
                  onChangeStart: (_) => _begin(),
                  onChanged: (v) => _live(() => set(v)),
                  onChangeEnd: (_) => _end(),
                ),
              ),
            ),
          ],
        ),
      );

  // ------------------- النوافذ -------------------

  Future<T?> _sheet<T>(String title, Widget Function(BuildContext) body) =>
      showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useRootNavigator: true,
        backgroundColor: AppColors.s1,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                18, 14, 18, 18 + MediaQuery.of(ctx).viewInsets.bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                        color: AppColors.line2,
                        borderRadius: BorderRadius.circular(99)),
                  ),
                ),
                SizedBox(height: 12),
                Text(title,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.tx)),
                SizedBox(height: 14),
                body(ctx),
              ],
            ),
          ),
        ),
      );

  Future<void> _editText(DesignLayer l, {bool fresh = false}) async {
    final c = TextEditingController(text: l.text);
    if (fresh) {
      c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);
    }
    if (!fresh) _begin();
    await _sheet<void>(
      tr('النص', 'Text'),
      (ctx) => TextField(
        controller: c,
        autofocus: true,
        minLines: 1,
        maxLines: 5,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 18, color: AppColors.tx),
        decoration: InputDecoration(
          filled: true,
          fillColor: AppColors.s2,
          hintText: tr('اكتب هون', 'Type here'),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        ),
        onChanged: (v) => _live(() => l.text = v),
      ),
    );
    if (l.text.trim().isEmpty) {
      setState(() {
        _doc.layers.remove(l);
        _sel = null;
        _ver++;
      });
    }
    _end();
  }

  Future<void> _fontSheet(DesignLayer l) => _sheet<void>(
        tr('الخط', 'Font'),
        (ctx) => StatefulBuilder(
          builder: (ctx, set) => Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final f in kDesignFonts)
                Tap(
                  onTap: () {
                    _change(() => l.font = f);
                    set(() {});
                  },
                  semanticLabel: designFontLabel(f),
                  child: Container(
                    width: 150,
                    padding: EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                    decoration: BoxDecoration(
                      color: l.font == f ? AppColors.chip : AppColors.s2,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: l.font == f ? AppColors.limeLine : AppColors.line),
                    ),
                    child: Column(
                      children: [
                        Text(isEn ? 'Aa رمز' : 'رَمز Aa',
                            style: TextStyle(
                                fontFamily: f, fontSize: 24, color: AppColors.tx)),
                        SizedBox(height: 4),
                        Text(designFontLabel(f),
                            style: TextStyle(fontSize: 12, color: AppColors.mut)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );

  Widget _swatches(int current, void Function(int) pick,
          {required String title}) =>
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final c in [...brandSwatches(), ...kDesignSwatches])
            Tap(
              onTap: () => pick(c.toARGB32()),
              semanticLabel: '#${c.toARGB32().toRadixString(16)}',
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: current == c.toARGB32() ? AppColors.accent : AppColors.line2,
                      width: current == c.toARGB32() ? 3 : 1),
                ),
              ),
            ),
          Tap(
            onTap: () async {
              final c = await pickColor(context, initial: Color(current), title: title);
              if (c != null) pick(c.toARGB32());
            },
            semanticLabel: tr('لون ثاني', 'Custom colour'),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(colors: [
                  Color(0xFFFF5C5C),
                  Color(0xFFFFD54A),
                  Color(0xFF5CE07A),
                  Color(0xFF4A8BFF),
                  Color(0xFFB57BFF),
                  Color(0xFFFF5C5C),
                ]),
              ),
              child: Icon(Icons.add_rounded, size: 20, color: Colors.white),
            ),
          ),
        ],
      );

  Future<void> _colorSheet(DesignLayer l) => _sheet<void>(
        tr('اللون', 'Colour'),
        (ctx) => StatefulBuilder(
          builder: (ctx, set) => _swatches(l.color, (c) {
            _change(() => l.color = c);
            set(() {});
          }, title: tr('اللون', 'Colour')),
        ),
      );

  Future<QrItem?> _pickItem() {
    final items = [...HistoryStore.instance.items]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (widget.item != null && !items.any((i) => i.id == widget.item!.id)) {
      items.insert(0, widget.item!);
    }
    if (items.isEmpty) {
      showToast(context,
          tr('اعمل رمز أول من صفحة الإنشاء', 'Create a code first from the Create tab'));
      return Future.value();
    }
    return _sheet<QrItem>(
      tr('اختر الرمز', 'Pick a code'),
      (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.55),
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final it in items)
              Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Tap(
                  onTap: () => Navigator.of(ctx).pop(it),
                  semanticLabel: it.title,
                  child: Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.s2,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: FittedBox(
                                child: SizedBox(
                                    width: 120, child: ItemCodeView(item: it))),
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            it.title.isEmpty ? it.display : it.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14.5, color: AppColors.tx),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<ShapeKind?> _pickShape() => _sheet<ShapeKind>(
        tr('اختر شكل', 'Pick a shape'),
        (ctx) => Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final s in ShapeKind.values)
              Tap(
                onTap: () => Navigator.of(ctx).pop(s),
                semanticLabel: s.name,
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.s2,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: CustomPaint(
                    painter: _ShapeIconPainter(s, AppColors.accent),
                  ),
                ),
              ),
          ],
        ),
      );

  Future<int?> _pickSticker() => _sheet<int>(
        tr('اختر ملصق', 'Pick a sticker'),
        (ctx) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, ic) in kStickerIcons.indexed)
              Tap(
                onTap: () => Navigator.of(ctx).pop(i),
                semanticLabel: '$i',
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.s2,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(ic, size: 28, color: AppColors.tx),
                ),
              ),
          ],
        ),
      );

  Future<void> _backgroundSheet() => _sheet<void>(
        tr('الخلفية', 'Background'),
        (ctx) => StatefulBuilder(builder: (ctx, set) {
          void apply(void Function() f) {
            _change(f);
            set(() {});
          }

          Widget seg(BgKind k, String label) => Expanded(
                child: Tap(
                  onTap: () async {
                    if (k == BgKind.photo && _doc.photo == null) {
                      final n = await _pickPhoto();
                      if (n == null) return;
                      apply(() {
                        _doc.photo = n;
                        _doc.bg = k;
                      });
                    } else {
                      apply(() => _doc.bg = k);
                    }
                  },
                  semanticLabel: label,
                  selected: _doc.bg == k,
                  child: Container(
                    height: 40,
                    margin: EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _doc.bg == k ? AppColors.chip : AppColors.s2,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: _doc.bg == k ? AppColors.limeLine : AppColors.line),
                    ),
                    child: Text(label,
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: _doc.bg == k ? AppColors.accent : AppColors.tx)),
                  ),
                ),
              );

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                seg(BgKind.color, tr('لون', 'Colour')),
                seg(BgKind.gradient, tr('تدرّج', 'Gradient')),
                seg(BgKind.photo, tr('صورة', 'Photo')),
              ]),
              SizedBox(height: 16),
              if (_doc.bg == BgKind.color)
                _swatches(_doc.c1, (c) => apply(() => _doc.c1 = c),
                    title: tr('لون الخلفية', 'Background colour')),
              if (_doc.bg == BgKind.gradient) ...[
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final (a, b) in kDesignGradients)
                      Tap(
                        onTap: () => apply(() {
                          _doc.c1 = a.toARGB32();
                          _doc.c2 = b.toARGB32();
                        }),
                        semanticLabel: tr('تدرّج', 'Gradient'),
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [a, b]),
                            border: Border.all(
                                color: _doc.c1 == a.toARGB32() && _doc.c2 == b.toARGB32()
                                    ? AppColors.accent
                                    : AppColors.line2,
                                width: _doc.c1 == a.toARGB32() && _doc.c2 == b.toARGB32()
                                    ? 3
                                    : 1),
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _colorButton(tr('اللون الأول', 'First colour'), _doc.c1,
                          (c) => apply(() => _doc.c1 = c)),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: _colorButton(tr('اللون الثاني', 'Second colour'), _doc.c2,
                          (c) => apply(() => _doc.c2 = c)),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                _sheetSlider(tr('الاتجاه', 'Angle'), _doc.angle, 0, 2,
                    (v) => _live(() => _doc.angle = v), set),
              ],
              if (_doc.bg == BgKind.photo) ...[
                Tap(
                  onTap: () async {
                    final n = await _pickPhoto();
                    if (n != null) apply(() => _doc.photo = n);
                  },
                  semanticLabel: tr('اختر صورة', 'Choose a photo'),
                  child: Container(
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.s2,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Text(tr('اختر صورة من الجهاز', 'Choose a photo'),
                        style: TextStyle(fontSize: 14, color: AppColors.tx)),
                  ),
                ),
                SizedBox(height: 8),
                _sheetSlider(tr('التغميق', 'Darken'), _doc.dim, 0, 0.8,
                    (v) => _live(() => _doc.dim = v), set),
              ],
            ],
          );
        }),
      );

  Widget _colorButton(String label, int value, void Function(int) pick) => Tap(
        onTap: () async {
          final c = await pickColor(context, initial: Color(value), title: label);
          if (c != null) pick(c.toARGB32());
        },
        semanticLabel: label,
        child: Container(
          height: 44,
          padding: EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AppColors.s2,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                    color: Color(value),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.line2)),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: AppColors.tx)),
              ),
            ],
          ),
        ),
      );

  Widget _sheetSlider(String label, double value, double min, double max,
          void Function(double) onChanged, StateSetter set) =>
      Row(
        children: [
          SizedBox(
            width: 70,
            child: Text(label, style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
          ),
          Expanded(
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              activeColor: AppColors.accent,
              onChangeStart: (_) => _begin(),
              onChanged: (v) {
                onChanged(v);
                set(() {});
              },
              onChangeEnd: (_) => _end(),
            ),
          ),
        ],
      );

  Future<void> _sizeSheet() => _sheet<void>(
        tr('المقاس', 'Size'),
        (ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final s in [
                  PosterSize.story,
                  PosterSize.portrait,
                  PosterSize.square,
                  PosterSize.a4,
                  PosterSize.card,
                ])
                  Tap(
                    onTap: () {
                      _change(() => _doc.size = s);
                      Navigator.of(ctx).pop();
                    },
                    semanticLabel: s.longLabel,
                    child: Container(
                      width: 96,
                      padding: EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _doc.size == s ? AppColors.chip : AppColors.s2,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: _doc.size == s ? AppColors.limeLine : AppColors.line),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 30 / math.max(1, s.aspect),
                            height: 30 * math.min(1, s.aspect),
                            decoration: BoxDecoration(
                              border: Border.all(color: AppColors.tx2, width: 1.6),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(s.longLabel,
                              style: TextStyle(fontSize: 13, color: AppColors.tx)),
                          Text(s.label,
                              style: TextStyle(fontSize: 11, color: AppColors.mut)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 16),
            Tap(
              onTap: () {
                _change(() {
                  final keep = _doc.size;
                  _doc = _starter()..size = keep;
                  _sel = null;
                });
                Navigator.of(ctx).pop();
              },
              semanticLabel: tr('ابدأ تصميم جديد', 'Start a new design'),
              child: Container(
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.s2,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line),
                ),
                child: Text(tr('ابدأ تصميم جديد', 'Start a new design'),
                    style: TextStyle(fontSize: 14, color: AppColors.tx)),
              ),
            ),
          ],
        ),
      );

  Future<void> _layersSheet() => _sheet<void>(
        tr('الطبقات', 'Layers'),
        (ctx) => StatefulBuilder(
          builder: (ctx, set) => _doc.layers.isEmpty
              ? Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(tr('لسا ما في طبقات', 'No layers yet'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.mut)),
                )
              : ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(ctx).size.height * 0.5),
                  child: ReorderableListView(
                    shrinkWrap: true,
                    buildDefaultDragHandles: true,
                    onReorder: (a, b) {
                      // القائمة معروضة من فوق لتحت (الأعلى أول).
                      final n = _doc.layers.length;
                      final from = n - 1 - a;
                      var to = n - 1 - (b > a ? b - 1 : b);
                      _change(() {
                        final l = _doc.layers.removeAt(from);
                        to = to.clamp(0, _doc.layers.length);
                        _doc.layers.insert(to, l);
                      });
                      set(() {});
                    },
                    children: [
                      for (final l in _doc.layers.reversed)
                        Container(
                          key: ValueKey(l.id),
                          margin: EdgeInsets.only(bottom: 8),
                          child: Tap(
                            onTap: () {
                              setState(() => _sel = l.id);
                              Navigator.of(ctx).pop();
                            },
                            semanticLabel: _kindLabel(l.kind),
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: l.id == _sel ? AppColors.chip : AppColors.s2,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.line),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                      switch (l.kind) {
                                        LayerKind.text => Icons.text_fields_rounded,
                                        LayerKind.qr => Icons.qr_code_2_rounded,
                                        LayerKind.shape => Icons.category_outlined,
                                        LayerKind.sticker => kStickerIcons[l.icon],
                                        LayerKind.image => Icons.image_outlined,
                                      },
                                      size: 20,
                                      color: AppColors.tx2),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      l.kind == LayerKind.text
                                          ? l.text.replaceAll('\n', ' ')
                                          : _kindLabel(l.kind),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 14, color: AppColors.tx),
                                    ),
                                  ),
                                  Icon(Icons.drag_handle_rounded, color: AppColors.mut),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      );
}

class _SelectionPainter extends CustomPainter {
  _SelectionPainter({
    required this.layer,
    required this.size,
    required this.center,
    required this.snapX,
    required this.snapY,
    required this.color,
    required this.version,
  });

  final DesignLayer? layer;
  final Size size;
  final Offset center;
  final bool snapX, snapY;
  final Color color;
  final int version;

  @override
  void paint(Canvas canvas, Size cs) {
    final guide = Paint()
      ..color = const Color(0xFFFF5CA8)
      ..strokeWidth = 1;
    if (snapX) canvas.drawLine(Offset(cs.width / 2, 0), Offset(cs.width / 2, cs.height), guide);
    if (snapY) canvas.drawLine(Offset(0, cs.height / 2), Offset(cs.width, cs.height / 2), guide);
    final l = layer;
    if (l == null) return;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(l.rot);
    final r = Rect.fromCenter(
            center: Offset.zero,
            width: size.width,
            height: math.max(size.height, 28))
        .inflate(5);
    canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(6)),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
    final h = r.bottomRight;
    canvas.drawCircle(h, 11, Paint()..color = color);
    canvas.drawCircle(
        h,
        11,
        Paint()
          ..color = const Color(0xFF15171A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    // سهم دائري صغير (تكبير ولف).
    final arc = Paint()
      ..color = const Color(0xFF15171A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: h, radius: 5), -0.4, 4.2, false, arc);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SelectionPainter old) =>
      old.version != version ||
      old.layer?.id != layer?.id ||
      old.snapX != snapX ||
      old.snapY != snapY;
}

class _ShapeIconPainter extends CustomPainter {
  _ShapeIconPainter(this.shape, this.color);
  final ShapeKind shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final l = DesignLayer(
      id: 'icon',
      kind: LayerKind.shape,
      shape: shape,
      color: color.toARGB32(),
      w: 0.6,
      h: shape == ShapeKind.line
          ? 0.05
          : shape == ShapeKind.pill
              ? 0.3
              : 0.6,
    );
    paintDesignLayer(canvas, size, l);
  }

  @override
  bool shouldRepaint(_ShapeIconPainter old) => old.shape != shape || old.color != color;
}
