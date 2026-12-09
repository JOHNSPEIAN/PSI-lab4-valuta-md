import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/bnm_api.dart';
import 'data/rates_repository.dart';
import 'data/rates_store.dart';
import 'data/settings_store.dart';
import 'state/analytics_controller.dart';
import 'state/converter_controller.dart';
import 'state/rates_controller.dart';
import 'ui/home_shell.dart';
import 'ui/theme.dart';

/// Everything the screens need, created once in [AppServices.create].
class AppServices {
  AppServices({
    required this.settings,
    required this.repository,
    required this.rates,
    required this.converter,
  }) : themeMode = ValueNotifier(settings.themeMode),
       week = AnalyticsController(days: 7, repository: repository, converter: converter, rates: rates),
       month = AnalyticsController(days: 30, repository: repository, converter: converter, rates: rates);

  final SettingsStore settings;
  final RatesRepository repository;
  final RatesController rates;
  final ConverterController converter;
  final ValueNotifier<ThemeMode> themeMode;

  /// Comparison screens; both load as soon as today's rates are known, so the month is
  /// already saved on the device before the user goes offline.
  final AnalyticsController week;
  final AnalyticsController month;

  static Future<AppServices> create() async {
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsStore(prefs);
    final dir = await getApplicationSupportDirectory();
    final store = FileRatesStore(File('${dir.path}${Platform.pathSeparator}rates_db.json'));
    await store.load();
    final repository = RatesRepository(source: BnmApi(), store: store);
    final rates = RatesController(repository);
    final converter = ConverterController(settings, rates);
    return AppServices(settings: settings, repository: repository, rates: rates, converter: converter);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode.value = mode;
    await settings.setThemeMode(mode);
  }
}

/// Gives every widget below access to [AppServices].
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.services;

  @override
  bool updateShouldNotify(AppScope oldWidget) => services != oldWidget.services;
}

class ValutaApp extends StatelessWidget {
  const ValutaApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: services,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: services.themeMode,
        builder: (context, mode, _) => MaterialApp(
          title: 'Валюта MD',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: mode,
          themeAnimationDuration: const Duration(milliseconds: 400),
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const HomeShell(),
        ),
      ),
    );
  }
}
