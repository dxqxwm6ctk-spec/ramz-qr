import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/brand_kit.dart';
import 'data/history_store.dart';
import 'data/pro.dart';
import 'data/settings.dart';
import 'native/launch_actions.dart';
import 'native/shared_image.dart';
import 'screens/home_shell.dart';
import 'screens/nav.dart';
import 'screens/result_screen.dart';
import 'theme.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await AppSettings.instance.load();
  await HistoryStore.instance.load();
  await Pro.instance.init();
  await BrandKit.instance.load();
  runApp(RamzApp());
  // الويدجت واختصار الأيقونة بيفتحوا الكاميرا مباشرة.
  await LaunchActions.init(onScan: () {
    rootNavigatorKey.currentState?.popUntil((r) => r.isFirst);
    homeTab.value = Tabs.scan;
  }, onCode: (id) {
    // ويدجت "رمزي": نفتح نفس الرمز.
    if (HistoryStore.instance.byId(id) == null) return;
    final nav = rootNavigatorKey.currentState;
    if (nav == null) return;
    nav.popUntil((r) => r.isFirst);
    nav.push(MaterialPageRoute<void>(
        builder: (_) => ResultScreen(itemId: id)));
  });
  // صورة أو لقطة شاشة مشاركة من تطبيق ثاني (أندرويد): نقرأ الرمز اللي فيها.
  await SharedImage.init(rootNavigatorKey);
}

void _applySystemUi() {
  final dark = AppSettings.instance.isDark;
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: AppColors.bg,
    systemNavigationBarIconBrightness:
        dark ? Brightness.light : Brightness.dark,
  ));
}

class RamzApp extends StatefulWidget {
  const RamzApp({super.key});

  @override
  State<RamzApp> createState() => _RamzAppState();
}

class _RamzAppState extends State<RamzApp> with WidgetsBindingObserver {
  late bool _dark = AppSettings.instance.isDark;
  late String _lang = AppSettings.instance.language;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppSettings.instance.addListener(_onSettings);
    _applySystemUi();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppSettings.instance.removeListener(_onSettings);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _onSettings();

  @override
  void didChangeLocales(List<Locale>? locales) => _onSettings();

  /// الألوان والنصوص بتنقرا وقت البناء، فلما يتغير الوضع أو اللغة
  /// بنعيد بناء كل الشاشات المفتوحة بدون ما نخسر حالتها.
  void _onSettings() {
    final s = AppSettings.instance;
    if (s.isDark == _dark && s.language == _lang) return;
    _dark = s.isDark;
    _lang = s.language;
    _applySystemUi();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void mark(Element e) {
        e.markNeedsBuild();
        e.visitChildren(mark);
      }

      final root = WidgetsBinding.instance.rootElement;
      if (root != null) mark(root);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      key: ValueKey('app'),
      navigatorKey: rootNavigatorKey,
      title: _lang == 'en' ? 'Ramz' : 'رَمز',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeAnimationDuration: Duration(milliseconds: 250),
      locale: Locale(_lang),
      supportedLocales: [Locale('ar'), Locale('en')],
      localizationsDelegates: [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: HomeShell(),
    );
  }
}
