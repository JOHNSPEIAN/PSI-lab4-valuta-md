import 'calendar.dart';

/// A currency: ISO code and a human-readable (Russian) name.
class Currency {
  const Currency(this.code, this.name);

  final String code;
  final String name;

  static const mdl = Currency('MDL', 'Молдавский лей');

  @override
  bool operator ==(Object other) => other is Currency && other.code == code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => code;
}

/// `value` MDL are paid for `nominal` units of [currency] (BNM quotes some currencies per 10 or 100).
class ExchangeRate {
  ExchangeRate({required this.currency, required this.nominal, required this.value}) {
    if (nominal <= 0) throw ArgumentError.value(nominal, 'nominal', 'must be positive');
    if (!(value > 0) || value.isInfinite) {
      throw ArgumentError.value(value, 'value', 'must be a positive number');
    }
  }

  final Currency currency;
  final int nominal;
  final double value;

  double get perUnit => value / nominal;

  Map<String, Object> toJson() =>
      {'code': currency.code, 'name': currency.name, 'nominal': nominal, 'value': value};

  factory ExchangeRate.fromJson(Map<String, dynamic> json) => ExchangeRate(
        currency: Currency(json['code'] as String, json['name'] as String),
        nominal: (json['nominal'] as num).toInt(),
        value: (json['value'] as num).toDouble(),
      );
}

/// All official rates published for one day. MDL is the implicit base currency.
class RatesDay {
  RatesDay(DateTime date, Iterable<ExchangeRate> rates)
      : date = dayOf(date),
        rates = List.unmodifiable(rates) {
    if (this.rates.isEmpty) throw ArgumentError('a rates day needs at least one rate');
    for (final rate in this.rates) {
      final code = rate.currency.code;
      if (code == Currency.mdl.code) throw ArgumentError('MDL must not be listed');
      if (_index.containsKey(code)) throw ArgumentError('duplicate currency $code');
      _index[code] = rate;
    }
  }

  final DateTime date;
  final List<ExchangeRate> rates;
  final Map<String, ExchangeRate> _index = {};

  /// MDL first, then the quoted currencies by code.
  List<Currency> get currencies =>
      [Currency.mdl, ...(rates.map((r) => r.currency).toList()..sort((a, b) => a.code.compareTo(b.code)))];

  bool has(String code) => code == Currency.mdl.code || _index.containsKey(code);

  Currency? currency(String code) => code == Currency.mdl.code ? Currency.mdl : _index[code]?.currency;

  ExchangeRate? rate(String code) => _index[code];

  /// MDL for one unit of [code].
  double? perUnit(String code) => code == Currency.mdl.code ? 1 : _index[code]?.perUnit;

  /// Units of [quote] for one unit of [base].
  double? pairRate(String base, String quote) {
    final b = perUnit(base);
    final q = perUnit(quote);
    if (b == null || q == null) return null;
    return b / q;
  }

  Map<String, Object> toJson() =>
      {'date': dayKey(date), 'rates': rates.map((r) => r.toJson()).toList()};

  factory RatesDay.fromJson(Map<String, dynamic> json) => RatesDay(
        parseDayKey(json['date'] as String),
        (json['rates'] as List).map((e) => ExchangeRate.fromJson(e as Map<String, dynamic>)),
      );
}

/// One value of a currency pair on a day.
class RatePoint {
  const RatePoint(this.date, this.value);

  final DateTime date;
  final double value;
}
