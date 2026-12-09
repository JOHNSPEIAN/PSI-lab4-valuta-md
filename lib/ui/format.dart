import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../domain/period_stats.dart';

/// Russian number and date formatting: `1 234,56`, `09.12.2026`, `9 дек`.
abstract final class Fmt {
  static final _amount = NumberFormat('#,##0.00', 'ru');
  static final _rate = NumberFormat('#,##0.0000', 'ru');
  static final _plain = NumberFormat('#,##0.##', 'ru');
  static final _date = DateFormat('dd.MM.yyyy', 'ru');
  static final _short = DateFormat('d MMM', 'ru');
  static final _dayMonth = DateFormat('d MMMM', 'ru');
  static final _time = DateFormat('HH:mm', 'ru');
  static final _weekday = DateFormat('EEEE', 'ru');

  static String amount(double value) {
    if (value != 0 && value.abs() < 0.01) return _significant(value);
    return _amount.format(value);
  }

  /// Amounts that the user typed: no forced trailing zeros.
  static String typed(double value) => _plain.format(value);

  static String rate(double value) {
    if (value != 0 && value.abs() < 0.0001) return _significant(value);
    return _rate.format(value);
  }

  static String signedRate(double value) =>
      '${value > 0
          ? '+'
          : value < 0
          ? '−'
          : ''}${rate(value.abs())}';

  static String percent(double value) {
    final sign = value > 0.0000001
        ? '+'
        : value < -0.0000001
        ? '−'
        : '';
    return '$sign${NumberFormat('0.00', 'ru').format(value.abs())} %';
  }

  static String date(DateTime d) => _date.format(d);
  static String short(DateTime d) => _short.format(d).replaceAll('.', '');
  static String dayMonth(DateTime d) => _dayMonth.format(d);
  static String time(DateTime d) => _time.format(d.toLocal());
  static String weekday(DateTime d) => _weekday.format(d);
  static String dateTime(DateTime d) => '${_date.format(d.toLocal())} ${_time.format(d.toLocal())}';

  static String trend(Trend trend) => switch (trend) {
    Trend.rise => 'Рост',
    Trend.fall => 'Падение',
    Trend.flat => 'Без изменений',
  };

  static String days(int n) {
    final mod10 = n % 10, mod100 = n % 100;
    final word = mod10 == 1 && mod100 != 11
        ? 'день'
        : mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)
        ? 'дня'
        : 'дней';
    return '$n $word';
  }

  /// Two significant digits for tiny values (0,0034), so they never show as 0,00.
  static String _significant(double value) {
    final magnitude = (math.log(value.abs()) / math.ln10).floor();
    final digits = (-magnitude + 1).clamp(2, 10);
    return NumberFormat('#,##0.${'0' * digits}', 'ru').format(value);
  }
}
