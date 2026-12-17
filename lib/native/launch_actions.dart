import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:quick_actions/quick_actions.dart';

import '../l10n.dart';

/// طرق فتح التطبيق مباشرة على المسح:
/// - اختصار الضغطة المطوّلة على أيقونة التطبيق (quick_actions، نوعه 'scan').
/// - ويدجت "امسح" على الشاشة الرئيسية / شاشة القفل (home_widget، الرابط ramz://scan?homeWidget).
/// - رابط ramz://scan العادي (من رابط أو من تطبيق Shortcuts).
///
/// كل هذا بيوصل لنفس الـ callback: [init] onScan.
class LaunchActions {
  LaunchActions._();

  /// نوع اختصار المسح في quick_actions.
  static const String scanShortcutType = 'scan';

  /// اسم أيقونة الاختصار: صورة في Assets.xcassets على iOS، و drawable على أندرويد.
  static const String _scanShortcutIcon = 'shortcut_scan';

  /// قناة روابط ramz:// العادية على iOS (RamzLaunchLinks في SceneDelegate.swift).
  /// على أندرويد هاي الروابط بتوصل عن طريق home_widget (MainActivity بتحوّلها).
  static const MethodChannel _linksChannel = MethodChannel('ramz/launch_links');

  static const QuickActions _quickActions = QuickActions();

  static void Function()? _onScan;
  static void Function(String id)? _onCode;
  static bool _initialized = false;
  static StreamSubscription<Uri?>? _widgetClicks;
  static DateTime? _lastScanAt;

  /// يجهّز الاختصار والويدجت والروابط. نادِه مرة وحدة بعد ما تتحمّل الإعدادات
  /// (عشان عنوان الاختصار يطلع باللغة الصحيحة).
  ///
  /// [onScan] بيتنادى بعد رسم إطار، فآمن تعمل فيه setState أو تنقّل بين الشاشات.
  /// ما بيعمل إشي على الويب أو داخل الاختبارات، وأي خطأ من الإضافات بينطبع وبس.
  static Future<void> init({
    required void Function() onScan,
    void Function(String id)? onCode,
  }) async {
    _onScan = onScan;
    _onCode = onCode;
    if (!_supported || _initialized) return;
    _initialized = true;
    WidgetsFlutterBinding.ensureInitialized();

    await _guard('quick_actions', () async {
      _quickActions.initialize((String type) {
        if (type == scanShortcutType) _requestScan();
      });
      await _setShortcutItems();
    });

    await _guard('home_widget', () async {
      // نسمع للضغطات وهو شغّال أولًا، بعدين نشوف إذا انفتح أصلًا من الويدجت.
      _widgetClicks ??= HomeWidget.widgetClicked.listen(
        _handleUri,
        onError: (Object e) => debugPrint('LaunchActions: widget click error: $e'),
      );
      _handleUri(await HomeWidget.initiallyLaunchedFromHomeWidget());
    });

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await _guard('launch links', () async {
        _linksChannel.setMethodCallHandler((MethodCall call) async {
          if (call.method == 'onLink' && call.arguments is String) {
            _handleUri(Uri.tryParse(call.arguments as String));
          }
          return null;
        });
        final initial = await _linksChannel.invokeMethod<String>('getInitialLink');
        if (initial != null) _handleUri(Uri.tryParse(initial));
      });
    }
  }

  /// يعيد ضبط عنوان الاختصار بعد ما المستخدم يغيّر لغة التطبيق.
  static Future<void> refreshTitles() async {
    if (!_supported || !_initialized) return;
    await _guard('quick_actions', _setShortcutItems);
  }

  /// هل الرابط هو رابط المسح؟ (ramz://scan، مع أو بدون ?homeWidget)
  static bool isScanLink(Uri uri) {
    if (uri.scheme.toLowerCase() != 'ramz') return false;
    if (uri.host.toLowerCase() == 'scan') return true;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    return segments.isNotEmpty && segments.first.toLowerCase() == 'scan';
  }

  static Future<void> _setShortcutItems() {
    return _quickActions.setShortcutItems(<ShortcutItem>[
      ShortcutItem(
        type: scanShortcutType,
        localizedTitle: tr('امسح رمز', 'Scan a code'),
        icon: _scanShortcutIcon,
      ),
    ]);
  }

  static void _handleUri(Uri? uri) {
    if (uri == null) return;
    final id = codeLinkId(uri);
    if (id != null) {
      if (id.isEmpty) return;
      final binding = WidgetsBinding.instance;
      binding.addPostFrameCallback((_) => _onCode?.call(id));
      binding.scheduleFrame();
      return;
    }
    if (!isScanLink(uri)) return;
    _requestScan();
  }

  /// رابط ويدجت "رمزي" (ramz://code?homeWidget&id=…): بيرجّع رقم الرمز
  /// (أو نص فاضي إذا الويدجت لسا فاضي)، و null إذا مش هالرابط.
  static String? codeLinkId(Uri uri) {
    if (uri.scheme.toLowerCase() != 'ramz') return null;
    if (uri.host.toLowerCase() != 'code') return null;
    return uri.queryParameters['id'] ?? '';
  }

  static void _requestScan() {
    // نفس الضغطة ممكن توصل من طريقين بنفس اللحظة؛ ما بدنا نفتح المسح مرتين.
    final now = DateTime.now();
    final last = _lastScanAt;
    if (last != null && now.difference(last) < const Duration(milliseconds: 800)) return;
    _lastScanAt = now;

    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) => _onScan?.call());
    binding.scheduleFrame();
  }

  static bool get _supported {
    if (kIsWeb) return false;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return false;
    }
    // flutter test بيحط هالمتغيّر؛ ما في إضافات أصلية داخل الاختبارات.
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
    return true;
  }

  static Future<void> _guard(String what, Future<void> Function() body) async {
    try {
      await body();
    } catch (e) {
      debugPrint('LaunchActions: $what failed: $e');
    }
  }
}
