import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ru');
  Intl.defaultLocale = 'ru';
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final services = await AppServices.create();
  runApp(ValutaApp(services: services));
  // Always ask the network at start-up, so airplane mode is detected and clearly shown.
  await services.rates.load(refresh: true);
  assert(() {
    debugPrint('valuta: rates ready'); // lets scripts wait for the first real screen in debug builds
    return true;
  }());
}
