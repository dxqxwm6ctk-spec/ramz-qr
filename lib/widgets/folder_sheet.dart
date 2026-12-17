import 'package:flutter/material.dart';

import '../data/history_store.dart';
import '../data/qr_item.dart';
import '../data/pro.dart';
import '../screens/paywall_screen.dart';
import '../l10n.dart';
import '../theme.dart';
import 'common.dart';

// نوافذ تنظيم السجل: اختيار مجلد، إنشاء/تعديل مجلد، إدارة المجلدات، والملاحظة.

/// نقطة بلون المجلد.
class FolderDot extends StatelessWidget {
  final int color;
  final double size;
  const FolderDot({super.key, required this.color, this.size = 10});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Color(color),
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.line2, width: 1),
        ),
      );
}

/// عدد الرموز بصيغة قصيرة: "٣ رموز".
String folderCountLabel(int n) {
  if (isEn) return n == 1 ? '1 code' : '$n codes';
  if (n == 0) return 'فاضي';
  if (n == 1) return 'رمز واحد';
  if (n == 2) return 'رمزان';
  return '${arDigits(n)} ${n <= 10 ? 'رموز' : 'رمزًا'}';
}

Future<T?> _sheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: builder(c),
      ),
    );

Widget _sheetTitle(String text, {String? sub}) => Padding(
      padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text,
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w600, height: 1.35)),
          if (sub != null) ...[
            SizedBox(height: 2),
            Text(sub,
                style:
                    TextStyle(fontSize: 13, color: AppColors.mut, height: 1.5)),
          ],
        ],
      ),
    );

/// صف داخل النوافذ السفلية (٥٦ بكسل).
class SheetRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final Color? color;

  const SheetRow({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      onLongPress: onLongPress,
      semanticLabel: subtitle == null ? title : '$title، $subtitle',
      selected: selected,
      child: Container(
        constraints: BoxConstraints(minHeight: 56),
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.limeSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? AppColors.limeLine : Colors.transparent),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.s2,
                borderRadius: BorderRadius.circular(12),
              ),
              child: leading,
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: color ?? AppColors.tx)),
                  if (subtitle != null)
                    Text(subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
                ],
              ),
            ),
            if (trailing != null) ...[SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    );
  }
}

/// اختيار ألوان المجلد.
class _ColorRow extends StatelessWidget {
  final int value;
  final ValueChanged<int> onPick;
  const _ColorRow({required this.value, required this.onPick});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final (i, c) in QrFolder.colors.indexed)
          Tap(
            onTap: () => onPick(c),
            selected: c == value,
            semanticLabel: '${tr('لون', 'Colour')} ${arDigits(i + 1)}',
            child: AnimatedContainer(
              duration: Duration(milliseconds: 160),
              width: 44,
              height: 44,
              padding: EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: c == value ? AppColors.tx : Colors.transparent,
                    width: 2),
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.line2),
                ),
                child: c == value
                    ? Icon(Icons.check_rounded,
                        size: 18, color: AppColors.onLime)
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

/// حقل اسم المجلد + الألوان (يُستخدم في الإنشاء والتعديل).
class _FolderFields extends StatelessWidget {
  final TextEditingController name;
  final int color;
  final ValueChanged<int> onColor;
  final VoidCallback onSubmit;
  final bool autofocus;

  const _FolderFields({
    required this.name,
    required this.color,
    required this.onColor,
    required this.onSubmit,
    this.autofocus = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: name,
          autofocus: autofocus,
          maxLength: 30,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmit(),
          style: TextStyle(fontSize: 15),
          decoration: fieldDecoration(
            hint: tr('اسم المجلد (مثلًا: شغل، المطعم)',
                'Folder name (e.g. Work, Shop)'),
            prefix: Padding(
              padding: EdgeInsetsDirectional.only(start: 14, end: 10),
              child: FolderDot(color: color, size: 14),
            ),
          ).copyWith(
            counterText: '',
            prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
          ),
        ),
        SizedBox(height: 14),
        Text(tr('اللون', 'Colour'),
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.mut)),
        SizedBox(height: 8),
        _ColorRow(value: color, onPick: onColor),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// اختيار مجلد

/// يفتح نافذة اختيار المجلد.
/// يرجّع id المجلد، أو '' لـ "بدون مجلد"، أو null إذا انلغى.
/// المجاني لحد ٣ مجلدات، والأكثر من برو.
Future<bool> canAddFolder(BuildContext context) async {
  if (Pro.instance.isPro ||
      HistoryStore.instance.folders.length < kFreeFolders) {
    return true;
  }
  return requirePro(context, ProFeature.folders);
}

Future<String?> pickFolder(BuildContext context, {String? current}) =>
    _sheet<String>(context, (_) => _PickFolderSheet(current: current));

class _PickFolderSheet extends StatefulWidget {
  final String? current;
  const _PickFolderSheet({this.current});

  @override
  State<_PickFolderSheet> createState() => _PickFolderSheetState();
}

class _PickFolderSheetState extends State<_PickFolderSheet> {
  bool _creating = false;
  final _name = TextEditingController();
  int _color = QrFolder.colors.first;

  @override
  void initState() {
    super.initState();
    final store = HistoryStore.instance;
    _creating = store.folders.isEmpty;
    _color = QrFolder.colors[store.folders.length % QrFolder.colors.length];
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    if (!await canAddFolder(context) || !mounted) return;
    final f = await HistoryStore.instance.addFolder(name, _color);
    if (mounted) Navigator.of(context).pop(f.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = HistoryStore.instance;
    final cur = widget.current ?? '';
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _sheetTitle(tr('نقل إلى مجلد', 'Move to folder')),
          SheetRow(
            leading:
                Icon(Icons.folder_off_outlined, size: 20, color: AppColors.mut),
            title: tr('بدون مجلد', 'No folder'),
            selected: cur.isEmpty,
            trailing: cur.isEmpty
                ? Icon(Icons.check_rounded, color: AppColors.accent)
                : null,
            onTap: () => Navigator.of(context).pop(''),
          ),
          for (final f in store.folders)
            SheetRow(
              leading: FolderDot(color: f.color, size: 16),
              title: f.name,
              subtitle: folderCountLabel(store.countIn(f.id)),
              selected: cur == f.id,
              trailing: cur == f.id
                  ? Icon(Icons.check_rounded, color: AppColors.accent)
                  : null,
              onTap: () => Navigator.of(context).pop(f.id),
            ),
          SizedBox(height: 6),
          AnimatedSize(
            duration: Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_creating
                ? SheetRow(
                    leading: Icon(Icons.create_new_folder_outlined,
                        size: 20, color: AppColors.accent),
                    title: tr('مجلد جديد', 'New folder'),
                    color: AppColors.accent,
                    onTap: () => setState(() => _creating = true),
                  )
                : Container(
                    padding: EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.s2,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(tr('مجلد جديد', 'New folder'),
                            style: TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w600)),
                        SizedBox(height: 10),
                        _FolderFields(
                          name: _name,
                          color: _color,
                          onColor: (c) => setState(() => _color = c),
                          onSubmit: _create,
                        ),
                        SizedBox(height: 14),
                        PrimaryButton(
                          label: tr('إنشاء ونقل', 'Create and move'),
                          icon: Icons.drive_file_move_outline,
                          iconFirst: true,
                          onTap: _name.text.trim().isEmpty ? null : _create,
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// إنشاء / تعديل مجلد

/// ينشئ مجلدًا جديدًا ([folder] = null) أو يعدّل اسمه ولونه أو يحذفه.
/// يرجّع المجلد الجديد/المعدّل، أو null إذا انلغى أو انحذف.
Future<QrFolder?> editFolder(BuildContext context, QrFolder? folder) =>
    _sheet<QrFolder>(context, (_) => _FolderFormSheet(folder: folder));

class _FolderFormSheet extends StatefulWidget {
  final QrFolder? folder;
  const _FolderFormSheet({this.folder});

  @override
  State<_FolderFormSheet> createState() => _FolderFormSheetState();
}

class _FolderFormSheetState extends State<_FolderFormSheet> {
  late final _name = TextEditingController(text: widget.folder?.name ?? '');
  late int _color = widget.folder?.color ??
      QrFolder.colors[
          HistoryStore.instance.folders.length % QrFolder.colors.length];

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final store = HistoryStore.instance;
    final old = widget.folder;
    QrFolder result;
    if (old == null) {
      if (!await canAddFolder(context) || !mounted) return;
      result = await store.addFolder(name, _color);
    } else {
      result = old.copyWith(name: name, color: _color);
      await store.updateFolder(result);
    }
    if (mounted) Navigator.of(context).pop(result);
  }

  Future<void> _delete() async {
    final f = widget.folder;
    if (f == null) return;
    final n = HistoryStore.instance.countIn(f.id);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('حذف المجلد "${f.name}"؟', 'Delete "${f.name}"?')),
        content: Text(n == 0
            ? tr('المجلد فاضي.', 'The folder is empty.')
            : tr(
                'الرموز اللي فيه (${folderCountLabel(n)}) بتضل بالسجل بدون مجلد.',
                'Its codes (${folderCountLabel(n)}) stay in your history without a folder.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(tr('إلغاء', 'Cancel'),
                style: TextStyle(color: AppColors.tx2)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('احذف', 'Delete'),
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await HistoryStore.instance.removeFolder(f.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.folder != null;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _sheetTitle(
            editing
                ? tr('تعديل المجلد', 'Edit folder')
                : tr('مجلد جديد', 'New folder'),
            sub: editing
                ? null
                : tr('رتّب رموزك بمجلدات: شغل، بيت، المطعم…',
                    'Sort your codes into folders: work, home, shop…'),
          ),
          _FolderFields(
            name: _name,
            color: _color,
            autofocus: !editing,
            onColor: (c) => setState(() => _color = c),
            onSubmit: _save,
          ),
          SizedBox(height: 20),
          PrimaryButton(
            label: editing ? tr('حفظ', 'Save') : tr('إنشاء', 'Create'),
            icon: editing ? Icons.check_rounded : Icons.add_rounded,
            iconFirst: true,
            onTap: _name.text.trim().isEmpty ? null : _save,
          ),
          if (editing) ...[
            SizedBox(height: 8),
            TextButton.icon(
              onPressed: _delete,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
                minimumSize: Size.fromHeight(48),
              ),
              icon: Icon(Icons.delete_outline_rounded),
              label: Text(tr('حذف المجلد', 'Delete folder')),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// إدارة المجلدات (من شاشة الأدوات)

/// نافذة فيها كل المجلدات: إضافة، تعديل، حذف.
Future<void> manageFolders(BuildContext context) =>
    _sheet<void>(context, (_) => _ManageFoldersSheet());

class _ManageFoldersSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: HistoryStore.instance,
      builder: (context, _) {
        final store = HistoryStore.instance;
        final folders = store.folders;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _sheetTitle(
                tr('المجلدات', 'Folders'),
                sub: tr('اضغط على مجلد لتعديل اسمه أو لونه أو حذفه.',
                    'Tap a folder to rename, recolour or delete it.'),
              ),
              if (folders.isEmpty)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 22),
                  margin: EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.s2,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.folder_open_rounded,
                          size: 28, color: AppColors.mut),
                      SizedBox(height: 8),
                      Text(tr('ما عندك مجلدات بعد', 'No folders yet'),
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600)),
                      SizedBox(height: 4),
                      Text(
                        tr('المجلدات بتساعدك ترتّب رموزك وتلاقيها بسرعة.',
                            'Folders help you sort your codes and find them fast.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: AppColors.mut),
                      ),
                    ],
                  ),
                ),
              for (final f in folders)
                SheetRow(
                  leading: FolderDot(color: f.color, size: 16),
                  title: f.name,
                  subtitle: folderCountLabel(store.countIn(f.id)),
                  trailing:
                      Icon(Icons.edit_outlined, size: 18, color: AppColors.mut),
                  onTap: () => editFolder(context, f),
                ),
              SizedBox(height: 6),
              SheetRow(
                leading: Icon(Icons.create_new_folder_outlined,
                    size: 20, color: AppColors.accent),
                title: tr('مجلد جديد', 'New folder'),
                color: AppColors.accent,
                onTap: () => editFolder(context, null),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// الملاحظة

/// نافذة لإضافة/تعديل ملاحظة العنصر (تحفظ عبر HistoryStore.setNote).
Future<void> editNote(BuildContext context, QrItem item) =>
    _sheet<void>(context, (_) => _NoteSheet(item: item));

class _NoteSheet extends StatefulWidget {
  final QrItem item;
  const _NoteSheet({required this.item});

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final _c = TextEditingController(text: widget.item.note);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _save(String note) async {
    await HistoryStore.instance.setNote(widget.item.id, note);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final had = widget.item.note.isNotEmpty;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _sheetTitle(
            had ? tr('تعديل الملاحظة', 'Edit note') : tr('ملاحظة', 'Note'),
            sub: widget.item.title,
          ),
          TextField(
            controller: _c,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(fontSize: 15, height: 1.5),
            decoration: fieldDecoration(
              hint: tr('مثلًا: منيو فرع عبدون، كلمة سر الضيوف…',
                  'e.g. Branch menu, guest Wi-Fi…'),
            ),
          ),
          SizedBox(height: 14),
          PrimaryButton(
            label: tr('حفظ الملاحظة', 'Save note'),
            icon: Icons.check_rounded,
            iconFirst: true,
            onTap: () => _save(_c.text),
          ),
          if (had) ...[
            SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => _save(''),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
                minimumSize: Size.fromHeight(48),
              ),
              icon: Icon(Icons.delete_outline_rounded),
              label: Text(tr('حذف الملاحظة', 'Remove note')),
            ),
          ],
        ],
      ),
    );
  }
}
