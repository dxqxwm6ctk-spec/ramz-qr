import 'package:flutter/material.dart';

import '../data/history_store.dart';
import '../data/qr_item.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

enum _Filter { all, scan, create, fav }

extension on _Filter {
  String get label => switch (this) {
        _Filter.all => 'الكل',
        _Filter.scan => 'ممسوحة',
        _Filter.create => 'من إنشائي',
        _Filter.fav => 'المفضلة',
      };

  bool test(QrItem it) => switch (this) {
        _Filter.all => true,
        _Filter.scan => it.kind == QrKind.scan,
        _Filter.create => it.kind == QrKind.create,
        _Filter.fav => it.favorite,
      };
}

/// شاشة ٤: السجل.
class HistoryScreen extends StatefulWidget {
  final VoidCallback? onCreate;
  const HistoryScreen({super.key, this.onCreate});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _Filter _filter = _Filter.all;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _countText(int k) {
    if (k == 0) return 'لا توجد عناصر';
    if (k == 1) return 'عنصر واحد';
    if (k == 2) return 'عنصران';
    return '${arDigits(k)}${k <= 10 ? ' عناصر' : ' عنصرًا'}';
  }

  Future<void> _delete(QrItem item) async {
    final store = HistoryStore.instance;
    await store.remove(item.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('انحذف الرمز'),
        action: SnackBarAction(
          label: 'تراجع',
          textColor: AppColors.lime,
          onPressed: () => store.restore(item),
        ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: HistoryStore.instance,
      builder: (context, _) {
        final q = _search.text.trim().toLowerCase();
        final shown = HistoryStore.instance.items.where((it) {
          if (!_filter.test(it)) return false;
          if (q.isEmpty) return true;
          return '${it.title} ${it.display} ${it.data}'
              .toLowerCase()
              .contains(q);
        }).toList();

        // تجميع حسب اليوم.
        final groups = <String, List<QrItem>>{};
        for (final it in shown) {
          groups.putIfAbsent(dayLabel(it.createdAt), () => []).add(it);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  const Expanded(
                    child: Text('السجل',
                        style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w700,
                            height: 1.35)),
                  ),
                  Text(_countText(shown.length),
                      style:
                          const TextStyle(fontSize: 13, color: AppColors.mut)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                style: const TextStyle(fontSize: 15),
                decoration: fieldDecoration(
                  hint: 'ابحث برابط أو اسم…',
                  radius: 17,
                  prefix: const Icon(Icons.search_rounded,
                      size: 20, color: AppColors.mut),
                ).copyWith(
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'مسح البحث',
                          icon: const Icon(Icons.close_rounded,
                              size: 18, color: AppColors.mut),
                          onPressed: _search.clear,
                        ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final f in _Filter.values) ...[
                    if (f != _Filter.values.first) const SizedBox(width: 8),
                    Tap(
                      onTap: () => setState(() => _filter = f),
                      semanticLabel: f.label,
                      selected: f == _filter,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: f == _filter ? AppColors.tx : AppColors.s1,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                              color:
                                  f == _filter ? AppColors.tx : AppColors.line),
                        ),
                        child: Row(
                          children: [
                            if (f == _Filter.fav) ...[
                              Icon(Icons.star_rounded,
                                  size: 14,
                                  color: f == _filter
                                      ? AppColors.onLime
                                      : AppColors.star),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              f.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: f == _filter
                                    ? AppColors.onLime
                                    : AppColors.tx2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? _empty(q)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        for (final g in groups.entries) ...[
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                                4, g.key == groups.keys.first ? 0 : 10, 4, 8),
                            child: Text(g.key,
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.mut)),
                          ),
                          for (final it in g.value)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _tile(it),
                            ),
                        ],
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'اسحب أي عنصر للجنب حتى تحذفه.',
                            textAlign: TextAlign.center,
                            style:
                                TextStyle(fontSize: 12, color: AppColors.dim),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _tile(QrItem it) {
    final ltr = it.type == QrType.url || it.type == QrType.email;
    return Dismissible(
      key: ValueKey(it.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _delete(it),
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: const Color(0x33FF8A80),
          borderRadius: BorderRadius.circular(22),
        ),
        child:
            const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
      ),
      child: Tap(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ResultScreen(itemId: it.id),
        )),
        semanticLabel:
            '${it.title}، ${it.kind == QrKind.scan ? 'مسح' : 'إنشاء'}',
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.s1,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                    color: it.type.tileBg,
                    borderRadius: BorderRadius.circular(16)),
                child: Icon(it.type.icon, size: 22, color: it.type.tileFg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(it.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            height: 1.45)),
                    SizedBox(
                      width: double.infinity,
                      child: Text(
                        it.display,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: ltr ? TextDirection.ltr : null,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            fontSize: 13, color: AppColors.mut, height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SmallChip(
                      label: it.kind == QrKind.scan ? 'مسح' : 'إنشاء',
                      lime: it.kind == QrKind.create),
                  const SizedBox(height: 5),
                  Text(timeLabel(it.createdAt),
                      style:
                          const TextStyle(fontSize: 12, color: AppColors.dim)),
                ],
              ),
              IconButton(
                tooltip: it.favorite ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                onPressed: () => HistoryStore.instance.toggleFavorite(it.id),
                icon: Icon(
                  it.favorite ? Icons.star_rounded : Icons.star_border_rounded,
                  color: it.favorite ? AppColors.star : AppColors.dim,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty(String q) {
    final hint = q.isNotEmpty
        ? 'جرّب كلمة بحث أخرى.'
        : _filter == _Filter.fav
            ? 'اضغط على النجمة بجانب أي عنصر لإضافته هنا.'
            : 'ستظهر رموزك هنا بعد المسح أو الإنشاء.';
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 8),
        DashedBox(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                      color: AppColors.s2,
                      borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Icons.search_rounded, color: AppColors.mut),
                ),
                const SizedBox(height: 10),
                const Text('لا يوجد شيء هنا',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(hint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: AppColors.mut)),
                if (q.isEmpty &&
                    _filter != _Filter.fav &&
                    widget.onCreate != null) ...[
                  const SizedBox(height: 14),
                  TextButton.icon(
                    onPressed: widget.onCreate,
                    icon: const Icon(Icons.add_rounded, color: AppColors.lime),
                    label: const Text('أنشئ أول رمز',
                        style: TextStyle(color: AppColors.lime)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// إطار منقّط حول رسالة "لا يوجد شيء هنا".
class DashedBox extends StatelessWidget {
  final Widget child;
  const DashedBox({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _DashedBorder(), child: child);
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, const Radius.circular(24)));
    final p = Paint()
      ..color = AppColors.line2
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
