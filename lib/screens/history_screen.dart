import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/history_store.dart';
import '../data/qr_item.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/folder_sheet.dart';
import 'result_screen.dart';

enum _Filter { all, scan, create, fav }

extension on _Filter {
  String get label => switch (this) {
        _Filter.all => tr('الكل', 'All'),
        _Filter.scan => tr('ممسوحة', 'Scanned'),
        _Filter.create => tr('من إنشائي', 'Created'),
        _Filter.fav => tr('المفضلة', 'Favourites'),
      };

  bool test(QrItem it) => switch (this) {
        _Filter.all => true,
        _Filter.scan => it.kind == QrKind.scan,
        _Filter.create => it.kind == QrKind.create,
        _Filter.fav => it.favorite,
      };
}

/// هل العنصر يطابق كلمة البحث؟ (الاسم، النص المعروض، المحتوى، الملاحظة).
bool historyItemMatches(QrItem it, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return '${it.title}\n${it.display}\n${it.data}\n${it.note}'
      .toLowerCase()
      .contains(q);
}

/// السطر الثاني بالعنصر: للباركود نضيف نوعه (EAN-13 · ...).
String historySubtitle(QrItem it) {
  if (!it.isLinear) return it.display;
  final label = formatLabel(it.format);
  return it.display.contains(label) ? it.display : '$label · ${it.display}';
}

/// يصدّر عناصر السجل كملف CSV ويفتح نافذة المشاركة.
Future<void> _shareCsv(BuildContext context, List<QrItem> items) async {
  if (items.isEmpty) {
    showToast(context, tr('ما في شي نصدّره', 'Nothing to export'));
    return;
  }
  final origin = shareOriginOf(context);
  try {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ramz-history.csv');
    await file.writeAsString(HistoryStore.instance.toCsv(items), flush: true);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'text/csv')],
      subject: tr('سجل رَمز', 'Ramz history'),
      sharePositionOrigin: origin,
    ));
  } catch (_) {
    if (context.mounted) {
      showToast(
          context, tr('ما قدرنا نصدّر السجل', "Couldn't export the history"));
    }
  }
}

/// تصدير السجل كله كملف CSV (لشاشة الأدوات).
Future<void> exportHistoryCsv(BuildContext context) =>
    _shareCsv(context, HistoryStore.instance.items);

/// شاشة ٤: السجل.
class HistoryScreen extends StatefulWidget {
  final VoidCallback? onCreate;
  const HistoryScreen({super.key, this.onCreate});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _Filter _filter = _Filter.all;

  /// المجلد المختار (null = كل المجلدات).
  String? _folder;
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
    if (isEn) return k == 0 ? 'No items' : (k == 1 ? '1 item' : '$k items');
    if (k == 0) return 'لا توجد عناصر';
    if (k == 1) return 'عنصر واحد';
    if (k == 2) return 'عنصران';
    return '${arDigits(k)}${k <= 10 ? ' عناصر' : ' عنصرًا'}';
  }

  void _open(QrItem it) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ResultScreen(itemId: it.id),
    ));
  }

  Future<void> _delete(QrItem item) async {
    final store = HistoryStore.instance;
    final messenger = ScaffoldMessenger.of(context);
    await store.remove(item.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(tr('انحذف الرمز', 'Code deleted')),
        action: SnackBarAction(
          label: tr('تراجع', 'Undo'),
          textColor: AppColors.lime,
          onPressed: () => store.restore(item),
        ),
      ));
  }

  Future<void> _moveToFolder(QrItem it) async {
    final id = await pickFolder(context, current: it.folderId);
    if (id == null || id == it.folderId) return;
    await HistoryStore.instance.setFolder(it.id, id);
    if (!mounted) return;
    final f = HistoryStore.instance.folderById(id);
    showToast(
        context,
        f == null
            ? tr('انشال من المجلد', 'Removed from folder')
            : tr('انتقل إلى "${f.name}"', 'Moved to "${f.name}"'));
  }

  Future<void> _newFolder() async {
    final f = await editFolder(context, null);
    if (f != null && mounted) setState(() => _folder = f.id);
  }

  /// قائمة الضغط المطوّل على عنصر.
  Future<void> _itemActions(QrItem it, Rect? origin) async {
    final store = HistoryStore.instance;
    final folder = store.folderById(it.folderId);
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (c) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(it.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600, height: 1.35)),
            ),
            SheetRow(
              leading: folder == null
                  ? Icon(Icons.drive_file_move_outline,
                      size: 20, color: AppColors.tx2)
                  : FolderDot(color: folder.color, size: 16),
              title: tr('نقل إلى مجلد', 'Move to folder'),
              subtitle: folder?.name,
              onTap: () => Navigator.pop(c, 'folder'),
            ),
            SheetRow(
              leading: Icon(Icons.sticky_note_2_outlined,
                  size: 20, color: AppColors.tx2),
              title: it.note.isEmpty
                  ? tr('إضافة ملاحظة', 'Add note')
                  : tr('تعديل الملاحظة', 'Edit note'),
              subtitle: it.note.isEmpty ? null : it.note,
              onTap: () => Navigator.pop(c, 'note'),
            ),
            SheetRow(
              leading: Icon(
                  it.favorite ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 20,
                  color: AppColors.star),
              title: it.favorite
                  ? tr('إزالة من المفضلة', 'Remove from favourites')
                  : tr('إضافة إلى المفضلة', 'Add to favourites'),
              onTap: () => Navigator.pop(c, 'fav'),
            ),
            SheetRow(
              leading:
                  Icon(Icons.ios_share_rounded, size: 20, color: AppColors.tx2),
              title: tr('مشاركة', 'Share'),
              onTap: () => Navigator.pop(c, 'share'),
            ),
            Divider(height: 17),
            SheetRow(
              leading: Icon(Icons.delete_outline_rounded,
                  size: 20, color: AppColors.danger),
              title: tr('حذف', 'Delete'),
              color: AppColors.danger,
              onTap: () => Navigator.pop(c, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'folder':
        await _moveToFolder(it);
      case 'note':
        await editNote(context, it);
      case 'fav':
        await store.toggleFavorite(it.id);
      case 'share':
        try {
          await shareItemImage(it, origin: origin);
        } catch (_) {
          if (mounted) {
            showToast(context, tr('ما قدرنا نشارك', "Couldn't share"));
          }
        }
      case 'delete':
        await _delete(it);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: HistoryStore.instance,
      builder: (context, _) {
        final store = HistoryStore.instance;
        // إذا انحذف المجلد المختار نرجع لكل المجلدات.
        final folderId = _folder != null && store.folderById(_folder!) != null
            ? _folder
            : null;
        final q = _search.text;
        final shown = store.items.where((it) {
          if (!_filter.test(it)) return false;
          if (folderId != null && it.folderId != folderId) return false;
          return historyItemMatches(it, q);
        }).toList();

        // تجميع حسب اليوم.
        final groups = <String, List<QrItem>>{};
        for (final it in shown) {
          groups.putIfAbsent(dayLabel(it.createdAt), () => []).add(it);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(shown),
            SizedBox(height: 14),
            _searchField(),
            SizedBox(height: 14),
            _filterRow(),
            SizedBox(height: 10),
            _folderRow(folderId),
            Expanded(
              child: shown.isEmpty
                  ? _empty(q.trim(), folderId)
                  : ListView(
                      padding: EdgeInsets.fromLTRB(20, 16, 20,
                          MediaQuery.paddingOf(context).bottom + 96),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        for (final g in groups.entries) ...[
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                                4, g.key == groups.keys.first ? 0 : 10, 4, 8),
                            child: Text(g.key,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.mut)),
                          ),
                          for (final it in g.value)
                            Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: _tile(it),
                            ),
                        ],
                        Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            tr('اسحب أي عنصر للجنب حتى تحذفه، واضغط مطوّلًا لخيارات أكثر.',
                                'Swipe an item to delete it, or long-press for more options.'),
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

  Widget _header(List<QrItem> shown) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('السجل', 'History'),
                    style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w700,
                        height: 1.35)),
                Text(_countText(shown.length),
                    style: TextStyle(fontSize: 13, color: AppColors.mut)),
              ],
            ),
          ),
          Builder(
            builder: (b) => Tap(
              onTap: shown.isEmpty ? null : () => _shareCsv(b, shown),
              semanticLabel:
                  tr('تصدير السجل كملف CSV', 'Export history as CSV'),
              child: AnimatedOpacity(
                duration: Duration(milliseconds: 160),
                opacity: shown.isEmpty ? .45 : 1,
                child: Container(
                  height: 44,
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: AppColors.s1,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.file_upload_outlined,
                          size: 18, color: AppColors.tx),
                      SizedBox(width: 6),
                      Text(tr('تصدير', 'Export'),
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.tx)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchField() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20),
      child: TextField(
        controller: _search,
        textInputAction: TextInputAction.search,
        style: TextStyle(fontSize: 15),
        onTapOutside: (_) => FocusScope.of(context).unfocus(),
        decoration: fieldDecoration(
          hint: tr('ابحث بالاسم أو الرابط أو الملاحظة…',
              'Search by name, link or note…'),
          radius: 17,
          prefix: Icon(Icons.search_rounded, size: 20, color: AppColors.mut),
        ).copyWith(
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: tr('مسح البحث', 'Clear search'),
                  icon:
                      Icon(Icons.close_rounded, size: 18, color: AppColors.mut),
                  onPressed: _search.clear,
                ),
        ),
      ),
    );
  }

  Widget _filterRow() {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 20),
        children: [
          for (final f in _Filter.values) ...[
            if (f != _Filter.values.first) SizedBox(width: 8),
            _pill(
              label: f.label,
              selected: f == _filter,
              onTap: () => setState(() => _filter = f),
              leading: f == _Filter.fav
                  ? Icon(Icons.star_rounded,
                      size: 14,
                      color: f == _filter ? AppColors.bg : AppColors.star)
                  : null,
            ),
          ],
        ],
      ),
    );
  }

  /// شريحة فلتر: المختار لونه معكوس (نص بلون الخلفية على لون النص).
  Widget _pill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    Widget? leading,
  }) {
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.tx : AppColors.s1,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? AppColors.tx : AppColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[leading, SizedBox(width: 6)],
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: selected ? AppColors.bg : AppColors.tx2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// صف المجلدات: كل المجلدات + المجلدات + "مجلد جديد".
  Widget _folderRow(String? selected) {
    final store = HistoryStore.instance;
    Widget chip({
      required String label,
      required bool on,
      required VoidCallback onTap,
      VoidCallback? onLongPress,
      Widget? leading,
      int? count,
      String? semantic,
      bool dashed = false,
    }) {
      return Tap(
        onTap: onTap,
        onLongPress: onLongPress,
        selected: on,
        semanticLabel: semantic ?? label,
        child: AnimatedContainer(
          duration: Duration(milliseconds: 180),
          padding: EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? AppColors.limeSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: on
                    ? AppColors.limeLine
                    : dashed
                        ? AppColors.line2
                        : AppColors.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[leading, SizedBox(width: 7)],
              Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                      color: on ? AppColors.accent : AppColors.tx2)),
              if (count != null) ...[
                SizedBox(width: 6),
                Text(arDigits(count),
                    style: TextStyle(
                        fontSize: 12,
                        color: on ? AppColors.accent : AppColors.dim)),
              ],
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 20),
        children: [
          if (store.folders.isNotEmpty) ...[
            chip(
              label: tr('كل المجلدات', 'All folders'),
              on: selected == null,
              leading: Icon(Icons.folder_copy_outlined,
                  size: 16,
                  color: selected == null ? AppColors.accent : AppColors.mut),
              onTap: () => setState(() => _folder = null),
            ),
            for (final f in store.folders) ...[
              SizedBox(width: 8),
              chip(
                label: f.name,
                on: selected == f.id,
                leading: FolderDot(color: f.color, size: 10),
                count: store.countIn(f.id),
                semantic:
                    '${tr('مجلد', 'Folder')} ${f.name}، ${folderCountLabel(store.countIn(f.id))}',
                onTap: () =>
                    setState(() => _folder = selected == f.id ? null : f.id),
                onLongPress: () => editFolder(context, f),
              ),
            ],
            SizedBox(width: 8),
          ],
          chip(
            label: store.folders.isEmpty
                ? tr('مجلد جديد', 'New folder')
                : tr('مجلد', 'Folder'),
            semantic: tr('إنشاء مجلد جديد', 'Create a new folder'),
            on: false,
            dashed: true,
            leading: Icon(Icons.add_rounded, size: 16, color: AppColors.accent),
            onTap: _newFolder,
          ),
        ],
      ),
    );
  }

  Widget _tile(QrItem it) {
    final sub = historySubtitle(it);
    final folder = HistoryStore.instance.folderById(it.folderId);
    final scanned = it.kind == QrKind.scan;
    return Dismissible(
      key: ValueKey(it.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _delete(it),
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Icon(Icons.delete_outline_rounded, color: AppColors.danger),
      ),
      child: Builder(
        builder: (b) => Tap(
          onTap: () => _open(it),
          onLongPress: () => _itemActions(it, shareOriginOf(b)),
          semanticLabel: [
            it.title,
            scanned ? tr('مسح', 'Scanned') : tr('إنشاء', 'Created'),
            if (folder != null) '${tr('مجلد', 'Folder')} ${folder.name}',
            if (it.note.isNotEmpty) it.note,
          ].join('، '),
          child: Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.s1,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                          color: it.type.tileBg,
                          borderRadius: BorderRadius.circular(16)),
                      child:
                          Icon(it.type.icon, size: 22, color: it.type.tileFg),
                    ),
                    if (folder != null)
                      PositionedDirectional(
                        top: -3,
                        end: -3,
                        child: Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: Color(folder.color),
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.s1, width: 3),
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(it.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              height: 1.45)),
                      SizedBox(
                        width: double.infinity,
                        child: Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: textDirFor(sub),
                          textAlign:
                              Directionality.of(context) == TextDirection.rtl
                                  ? TextAlign.right
                                  : TextAlign.left,
                          style: TextStyle(
                              fontSize: 13, color: AppColors.mut, height: 1.45),
                        ),
                      ),
                      if (it.note.isNotEmpty)
                        Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Row(
                            children: [
                              Icon(Icons.sticky_note_2_outlined,
                                  size: 12, color: AppColors.dim),
                              SizedBox(width: 5),
                              Expanded(
                                child: Text(it.note,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.dim,
                                        height: 1.4)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SmallChip(
                        label:
                            scanned ? tr('مسح', 'Scan') : tr('إنشاء', 'Made'),
                        lime: !scanned),
                    SizedBox(height: 5),
                    Text(timeLabel(it.createdAt),
                        style: TextStyle(fontSize: 12, color: AppColors.dim)),
                  ],
                ),
                IconButton(
                  tooltip: it.favorite
                      ? tr('إزالة من المفضلة', 'Remove from favourites')
                      : tr('إضافة إلى المفضلة', 'Add to favourites'),
                  onPressed: () => HistoryStore.instance.toggleFavorite(it.id),
                  icon: Icon(
                    it.favorite
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: it.favorite ? AppColors.star : AppColors.dim,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(String q, String? folderId) {
    final store = HistoryStore.instance;
    final hint = q.isNotEmpty
        ? tr('جرّب كلمة بحث أخرى.', 'Try another search.')
        : folderId != null
            ? tr('هالمجلد فاضي. اضغط مطوّلًا على أي رمز وانقله لهون.',
                'This folder is empty. Long-press any code to move it here.')
            : _filter == _Filter.fav
                ? tr('اضغط على النجمة بجانب أي عنصر لإضافته هنا.',
                    'Tap the star next to any item to add it here.')
                : tr('ستظهر رموزك هنا بعد المسح أو الإنشاء.',
                    'Your codes will show here after you scan or create.');
    final canCreate = q.isEmpty &&
        folderId == null &&
        _filter != _Filter.fav &&
        widget.onCreate != null;
    return ListView(
      padding: EdgeInsets.fromLTRB(
          20, 18, 20, MediaQuery.paddingOf(context).bottom + 96),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        DashedBox(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                      color: AppColors.s2,
                      borderRadius: BorderRadius.circular(16)),
                  child: Icon(
                      folderId != null
                          ? Icons.folder_open_rounded
                          : q.isNotEmpty
                              ? Icons.search_off_rounded
                              : Icons.history_rounded,
                      color: AppColors.mut),
                ),
                SizedBox(height: 10),
                Text(tr('لا يوجد شيء هنا', 'Nothing here'),
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                SizedBox(height: 6),
                Text(hint,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 13, color: AppColors.mut, height: 1.5)),
                if (canCreate && store.items.isEmpty) ...[
                  SizedBox(height: 14),
                  TextButton.icon(
                    onPressed: widget.onCreate,
                    icon: Icon(Icons.add_rounded, color: AppColors.accent),
                    label: Text(tr('أنشئ أول رمز', 'Create your first code'),
                        style: TextStyle(color: AppColors.accent)),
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
      CustomPaint(painter: _DashedBorder(AppColors.line2), child: child);
}

class _DashedBorder extends CustomPainter {
  final Color color;
  _DashedBorder(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(24)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorder old) => old.color != color;
}
