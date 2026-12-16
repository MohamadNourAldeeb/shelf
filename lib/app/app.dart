import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../app/strings.dart';
import '../core/format.dart';
import '../core/theme/theme.dart';
import '../core/theme/tokens.dart';
import '../data/settings.dart';
import '../l10n/app_localizations.dart';
import '../ui/lock/app_lock.dart';
import '../ui/onboarding/onboarding.dart';
import '../ui/shell.dart';
import '../ui/splash/splash.dart';
import 'services.dart';

/// Root widget: theme, language (Arabic default, English secondary),
/// numerals from the OS (D7), app lock.
class ShelfApp extends StatefulWidget {
  const ShelfApp({super.key, required this.services, this.home});
  final Services services;

  /// The overlay passes its own root; the app uses the lock gate + shell.
  final Widget? home;

  @override
  State<ShelfApp> createState() => _ShelfAppState();
}

class _ShelfAppState extends State<ShelfApp> with WidgetsBindingObserver {
  Services get s => widget.services;
  bool? _arabicDigits;
  String? _digitsFor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    s.settings.addListener(_onSettings);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    s.settings.removeListener(_onSettings);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) =>
      setState(() => _digitsFor = null);

  void _onSettings() => setState(() {});

  /// Arabic is the default and fallback; English only when chosen or when
  /// the device language is English (NFR-9).
  Locale get _locale {
    switch (s.settings.language) {
      case AppLanguage.ar:
        return const Locale('ar');
      case AppLanguage.en:
        return const Locale('en');
      case AppLanguage.system:
        final device = ui.PlatformDispatcher.instance.locale;
        return device.languageCode == 'en'
            ? const Locale('en')
            : const Locale('ar');
    }
  }

  void _syncFormat(String lang) {
    if (_digitsFor != lang) {
      _digitsFor = lang;
      s.bridge.usesArabicDigits(lang).then((v) {
        if (mounted && v != _arabicDigits) setState(() => _arabicDigits = v);
      });
    }
    s.format = ShelfFormat(
      arabicUnits: lang == 'ar',
      arabicDigits: _arabicDigits ?? lang == 'ar',
    );
    if (!s.overlay) s.library.locale = lang;
  }

  void _wireEngineStrings(S l) {
    final f = s.format;
    final wifiOnly = s.settings.networkPolicy == NetworkPolicy.unmeteredOnly;
    s.engine
      ..describe = ((item, live) =>
          l.describe(item, live, f, wifiOnly: wifiOnly))
      ..notificationStrings = l.notificationStrings
      ..summarize = ((agg, eta) => [
        if (agg.fraction != null) f.percent(agg.fraction!),
        if (agg.speed > 0) f.speed(agg.speed),
        if (eta != null) l.remaining(f.eta(eta)),
      ].join(' · '))
      ..summarizeTotals = ((agg, eta, total) =>
          l.notificationTotals(agg, eta, total, f))
      ..completedDetail = ((item, avg) =>
          '${f.bytes(item.totalBytes)} · ${f.speed(avg)}')
      ..failureMessage = ((item) => l.errorMessage(item.errorCode!));
  }

  @override
  Widget build(BuildContext context) {
    final locale = _locale;
    _syncFormat(locale.languageCode);
    return ServicesScope(
      services: s,
      child: MaterialApp(
        title: 'Shelf',
        debugShowCheckedModeBanner: false,
        locale: locale,
        supportedLocales: S.supportedLocales,
        localizationsDelegates: const [
          S.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        themeMode: s.settings.themeMode,
        theme: buildTheme(ShelfColors.light),
        darkTheme: buildTheme(ShelfColors.dark),
        themeAnimationDuration: const Duration(milliseconds: 300),
        builder: (context, child) {
          if (!s.overlay) _wireEngineStrings(S.of(context));
          return child!;
        },
        home:
            widget.home ??
            const SplashGate(
              child: AppLockGate(child: Onboarding(child: Shell())),
            ),
      ),
    );
  }
}
