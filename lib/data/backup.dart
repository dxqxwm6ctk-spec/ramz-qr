import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'history_store.dart';
import 'qr_item.dart';
import 'settings.dart';

/// النسخ الاحتياطي: ملف JSON فيه السجل (مع الملاحظات والمجلدات) والإعدادات.
///
/// كل شي على الجهاز: الملف بينكتب بمجلد مؤقت وبيتشارك بنافذة المشاركة،
/// والاسترجاع من ملف بيختاره المستخدم. ما في أي اتصال بالإنترنت.
/// الرسائل السرية بالسجل مخزّنة مشفّرة أصلًا، فالنسخة بتنقلها زي ما هي.
class Backup {
  Backup._();

  /// علامة الملف حتى نعرف إنه نسخة من رَمز.
  static const String marker = 'ramz-backup';

  /// نسخة صيغة الملف. إذا تغيّرت الصيغة بنزيدها.
  static const int formatVersion = 1;

  /// اسم الملف: ramz-backup-YYYY-MM-DD.json
  static String fileName([DateTime? now]) {
    final d = now ?? DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'ramz-backup-${d.year}-${two(d.month)}-${two(d.day)}.json';
  }

  /// يبني نص النسخة من السجل والإعدادات الحالية.
  static String encode({
    HistoryStore? store,
    AppSettings? settings,
    DateTime? now,
  }) {
    final st = store ?? HistoryStore.instance;
    final se = settings ?? AppSettings.instance;
    final data = <String, dynamic>{
      'app': marker,
      'version': formatVersion,
      'createdAt': (now ?? DateTime.now()).toIso8601String(),
      'items': st.items.map((e) => e.toJson()).toList(),
      'folders': st.folders.map((f) => f.toJson()).toList(),
      'settings': se.toBackup(),
    };
    return const JsonEncoder.withIndent(' ').convert(data);
  }

  /// يقرأ ملف النسخة ويتأكد من شكله. بيرمي [BackupFormatException] إذا مش صالح.
  static BackupData parse(String raw) {
    Object? json;
    try {
      // بعض المحررات بتضيف BOM بأول الملف.
      json = jsonDecode(raw.startsWith('﻿') ? raw.substring(1) : raw);
    } on FormatException {
      throw const BackupFormatException(BackupProblem.notJson);
    }
    if (json is! Map || json['app'] != marker) {
      throw const BackupFormatException(BackupProblem.notRamz);
    }
    final version = json['version'];
    if (version is! int || version < 1) {
      throw const BackupFormatException(BackupProblem.notRamz);
    }
    if (version > formatVersion) {
      throw const BackupFormatException(BackupProblem.tooNew);
    }
    final rawItems = json['items'];
    final rawFolders = json['folders'] ?? const [];
    final rawSettings = json['settings'] ?? const {};
    if (rawItems is! List || rawFolders is! List || rawSettings is! Map) {
      throw const BackupFormatException(BackupProblem.notRamz);
    }

    final items = <QrItem>[];
    var skipped = 0;
    for (final m in rawItems) {
      try {
        if (m is! Map || m['id'] is! String || m['kind'] is! String) {
          skipped++;
          continue;
        }
        items.add(QrItem.fromJson(Map<String, dynamic>.from(m)));
      } catch (_) {
        skipped++;
      }
    }
    final folders = <QrFolder>[];
    for (final m in rawFolders) {
      try {
        if (m is! Map || m['id'] is! String) continue;
        folders.add(QrFolder.fromJson(Map<String, dynamic>.from(m)));
      } catch (_) {}
    }
    return BackupData(
      items: items,
      folders: folders,
      settings: Map<String, dynamic>.from(rawSettings),
      invalidItems: skipped,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    );
  }

  /// يطبّق النسخة على السجل عن طريق دوال HistoryStore العامة.
  ///
  /// [replace]: يمسح السجل والمجلدات الحالية أولًا ويطبّق إعدادات النسخة كمان.
  /// غير هيك (دمج): بيضيف بس العناصر الجديدة، والمجلدات بنفس الاسم بتندمج.
  static Future<RestoreReport> apply(
    BackupData data, {
    required bool replace,
    HistoryStore? store,
    AppSettings? settings,
  }) async {
    final st = store ?? HistoryStore.instance;
    if (replace) {
      await st.clear();
      for (final f in List.of(st.folders)) {
        await st.removeFolder(f.id);
      }
    }

    // المجلدات: addFolder بيعطي id جديد، فبنحوّل أرقام المجلدات بالعناصر.
    final folderMap = <String, String>{};
    var foldersAdded = 0;
    for (final f in data.folders) {
      final same = st.folderById(f.id);
      if (same != null) {
        folderMap[f.id] = same.id;
        continue;
      }
      final byName = _folderNamed(st, f.name);
      if (byName != null) {
        folderMap[f.id] = byName.id;
        continue;
      }
      final created = await st.addFolder(f.name, f.color);
      folderMap[f.id] = created.id;
      foldersAdded++;
    }

    var added = 0;
    var existing = 0;
    for (final it in data.items) {
      if (st.byId(it.id) != null) {
        existing++;
        continue;
      }
      final folder = it.folderId.isEmpty ? '' : (folderMap[it.folderId] ?? '');
      await st
          .restore(folder == it.folderId ? it : it.copyWith(folderId: folder));
      added++;
    }

    if (replace) {
      await (settings ?? AppSettings.instance).applyBackup(data.settings);
    }

    return RestoreReport(
      added: added,
      alreadyThere: existing,
      invalid: data.invalidItems,
      foldersAdded: foldersAdded,
    );
  }

  static QrFolder? _folderNamed(HistoryStore st, String name) {
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return null;
    for (final f in st.folders) {
      if (f.name.trim().toLowerCase() == n) return f;
    }
    return null;
  }

  /// يكتب النسخة بملف مؤقت ويفتح نافذة المشاركة (حفظ بالملفات، إيميل، …).
  static Future<void> share({Rect? origin, String? subject}) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/${fileName()}');
    await file.writeAsString(encode(), flush: true);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/json')],
      subject: subject,
      sharePositionOrigin: origin,
    ));
  }
}

/// محتوى ملف نسخة بعد التحقق منه.
class BackupData {
  final List<QrItem> items;
  final List<QrFolder> folders;
  final Map<String, dynamic> settings;

  /// عناصر بالملف ما قدرنا نقرأها (بنتجاهلها).
  final int invalidItems;
  final DateTime? createdAt;

  const BackupData({
    required this.items,
    required this.folders,
    required this.settings,
    this.invalidItems = 0,
    this.createdAt,
  });
}

/// نتيجة الاسترجاع (للرسالة اللي بتطلع للمستخدم).
class RestoreReport {
  final int added;
  final int alreadyThere;
  final int invalid;
  final int foldersAdded;

  const RestoreReport({
    required this.added,
    required this.alreadyThere,
    required this.invalid,
    required this.foldersAdded,
  });
}

enum BackupProblem {
  /// مش ملف JSON أصلًا.
  notJson,

  /// JSON بس مش نسخة من رَمز أو شكلها غلط.
  notRamz,

  /// نسخة من إصدار أحدث من التطبيق.
  tooNew,
}

class BackupFormatException implements Exception {
  final BackupProblem problem;
  const BackupFormatException(this.problem);

  @override
  String toString() => 'BackupFormatException(${problem.name})';
}
