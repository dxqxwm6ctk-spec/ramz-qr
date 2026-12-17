import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import 'qr_item.dart';

/// يحفظ السجل والمجلدات على الجهاز (shared_preferences).
class HistoryStore extends ChangeNotifier {
  HistoryStore._();
  static final instance = HistoryStore._();

  static const _key = 'ramz_history_v1';
  static const _foldersKey = 'ramz_folders_v1';

  final List<QrItem> _items = [];
  final List<QrFolder> _folders = [];
  SharedPreferences? _prefs;

  /// الأحدث أولًا.
  List<QrItem> get items => List.unmodifiable(_items);
  List<QrFolder> get folders => List.unmodifiable(_folders);

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    _items.clear();
    if (raw != null) {
      try {
        _items.addAll(QrItem.decodeList(raw));
      } catch (_) {
        // بيانات تالفة: نبدأ بسجل فاضي.
      }
    }
    _items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _folders.clear();
    final rawF = _prefs!.getString(_foldersKey);
    if (rawF != null) {
      try {
        _folders.addAll((jsonDecode(rawF) as List)
            .whereType<Map>()
            .map((m) => QrFolder.fromJson(Map<String, dynamic>.from(m))));
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> _save() async {
    await _prefs?.setString(_key, QrItem.encodeList(_items));
  }

  Future<void> _saveFolders() async {
    await _prefs?.setString(
        _foldersKey, jsonEncode(_folders.map((f) => f.toJson()).toList()));
  }

  QrItem? byId(String id) {
    for (final i in _items) {
      if (i.id == id) return i;
    }
    return null;
  }

  QrFolder? folderById(String id) {
    for (final f in _folders) {
      if (f.id == id) return f;
    }
    return null;
  }

  int countIn(String folderId) =>
      _items.where((i) => i.folderId == folderId).length;

  /// يضيف عنصرًا. إذا انمسح نفس الرمز خلال آخر دقيقتين ما بنكرره.
  Future<QrItem> add(QrItem item) async {
    if (item.kind == QrKind.scan) {
      for (final old in _items) {
        if (old.kind == QrKind.scan &&
            old.data == item.data &&
            item.createdAt.difference(old.createdAt).inMinutes < 2) {
          return old;
        }
      }
    }
    _items.insert(0, item);
    notifyListeners();
    await _save();
    return item;
  }

  /// يستبدل عنصرًا موجودًا بنسخة معدّلة (نفس id).
  Future<void> update(QrItem item) async {
    final i = _items.indexWhere((e) => e.id == item.id);
    if (i < 0) {
      await add(item);
      return;
    }
    _items[i] = item;
    notifyListeners();
    await _save();
  }

  Future<void> _edit(String id, QrItem Function(QrItem) f) async {
    final i = _items.indexWhere((e) => e.id == id);
    if (i < 0) return;
    _items[i] = f(_items[i]);
    notifyListeners();
    await _save();
  }

  Future<void> toggleFavorite(String id) =>
      _edit(id, (it) => it.copyWith(favorite: !it.favorite));

  Future<void> setNote(String id, String note) =>
      _edit(id, (it) => it.copyWith(note: note.trim()));

  Future<void> setFolder(String id, String folderId) =>
      _edit(id, (it) => it.copyWith(folderId: folderId));

  Future<void> remove(String id) async {
    _items.removeWhere((e) => e.id == id);
    notifyListeners();
    await _save();
  }

  Future<void> restore(QrItem item) async {
    _items.add(item);
    _items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    notifyListeners();
    await _save();
  }

  Future<void> clear() async {
    _items.clear();
    notifyListeners();
    await _save();
  }

  // ---------- المجلدات ----------

  Future<QrFolder> addFolder(String name, int color) async {
    final f = QrFolder(id: newId(), name: name.trim(), color: color);
    _folders.add(f);
    notifyListeners();
    await _saveFolders();
    return f;
  }

  Future<void> updateFolder(QrFolder f) async {
    final i = _folders.indexWhere((e) => e.id == f.id);
    if (i < 0) return;
    _folders[i] = f;
    notifyListeners();
    await _saveFolders();
  }

  /// يحذف المجلد بس، والرموز اللي فيه بترجع بدون مجلد.
  Future<void> removeFolder(String id) async {
    _folders.removeWhere((f) => f.id == id);
    for (var i = 0; i < _items.length; i++) {
      if (_items[i].folderId == id) {
        _items[i] = _items[i].copyWith(folderId: '');
      }
    }
    notifyListeners();
    await _saveFolders();
    await _save();
  }

  static String newId() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  /// ملف CSV للسجل (مع BOM حتى يفتح إكسل العربي صح).
  String toCsv([List<QrItem>? only]) {
    String cell(String s) {
      final needs = s.contains(RegExp(r'[",\n\r]'));
      final v = s.replaceAll('"', '""');
      return needs ? '"$v"' : v;
    }

    final b = StringBuffer('﻿');
    b.writeln([
      tr('الاسم', 'Title'),
      tr('النوع', 'Type'),
      tr('المصدر', 'Source'),
      tr('المحتوى', 'Content'),
      tr('الصيغة', 'Format'),
      tr('ملاحظة', 'Note'),
      tr('المجلد', 'Folder'),
      tr('مفضلة', 'Favourite'),
      tr('التاريخ', 'Date'),
    ].map(cell).join(','));
    for (final it in only ?? _items) {
      b.writeln([
        it.title,
        it.type.label,
        it.kind == QrKind.scan ? tr('مسح', 'Scanned') : tr('إنشاء', 'Created'),
        it.data,
        formatLabel(it.format),
        it.note,
        folderById(it.folderId)?.name ?? '',
        it.favorite ? tr('نعم', 'Yes') : '',
        it.createdAt.toIso8601String().substring(0, 19).replaceFirst('T', ' '),
      ].map(cell).join(','));
    }
    return b.toString();
  }
}
