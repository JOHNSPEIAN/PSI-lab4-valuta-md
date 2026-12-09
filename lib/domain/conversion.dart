import 'models.dart';

class Conversion {
  const Conversion({
    required this.amount,
    required this.from,
    required this.to,
    required this.result,
    required this.rate,
    required this.inverseRate,
    required this.date,
  });

  final double amount;
  final Currency from;
  final Currency to;
  final double result;

  /// 1 [from] = [rate] [to].
  final double rate;

  /// 1 [to] = [inverseRate] [from].
  final double inverseRate;
  final DateTime date;
}

/// Converts through MDL: amount × perUnit(from) / perUnit(to). Returns null if a currency is missing.
Conversion? convert(double amount, String from, String to, RatesDay day) {
  final fromCurrency = day.currency(from);
  final toCurrency = day.currency(to);
  if (fromCurrency == null || toCurrency == null) return null;
  final rate = from == to ? 1.0 : day.pairRate(from, to)!;
  final inverse = from == to ? 1.0 : day.pairRate(to, from)!;
  return Conversion(
    amount: amount,
    from: fromCurrency,
    to: toCurrency,
    result: amount * rate,
    rate: rate,
    inverseRate: inverse,
    date: day.date,
  );
}
