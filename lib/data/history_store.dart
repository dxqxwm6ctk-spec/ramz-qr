import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'qr_item.dart';

/// يحفظ السجل على الجهاز (shared_preferences).
class HistoryStore extends ChangeNotifier {
  HistoryStore._();
  static final instance = HistoryStore._();

  static const _key = 'ramz_history_v1';
  static const _vibrateKey = 'ramz_vibrate';

  final List<QrItem> _items = [];
  bool vibrate = true;
  SharedPreferences? _prefs;

  /// الأحدث أولًا.
  List<QrItem> get items => List.unmodifiable(_items);

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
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
    vibrate = _prefs!.getBool(_vibrateKey) ?? true;
    notifyListeners();
  }

  Future<void> _save() async {
    await _prefs?.setString(_key, QrItem.encodeList(_items));
  }

  QrItem? byId(String id) {
    for (final i in _items) {
      if (i.id == id) return i;
    }
    return null;
  }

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

  Future<void> toggleFavorite(String id) async {
    final i = _items.indexWhere((e) => e.id == id);
    if (i < 0) return;
    _items[i] = _items[i].copyWith(favorite: !_items[i].favorite);
    notifyListeners();
    await _save();
  }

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

  Future<void> setVibrate(bool v) async {
    vibrate = v;
    notifyListeners();
    await _prefs?.setBool(_vibrateKey, v);
  }

  static String newId() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);
}
