import 'package:flutter/foundation.dart';

import '../data/rates_repository.dart';
import '../domain/errors.dart';
import '../domain/period_stats.dart';
import 'converter_controller.dart';
import 'rates_controller.dart';

/// Weekly (7 days) or monthly (30 days) comparison of the converter's currency pair.
class AnalyticsController extends ChangeNotifier {
  AnalyticsController({
    required this.days,
    required this.repository,
    required this.converter,
    required this.rates,
  }) {
    converter.addListener(_maybeReload);
    rates.addListener(_maybeReload);
  }

  final int days;
  final RatesRepository repository;
  final ConverterController converter;
  final RatesController rates;

  SeriesResult? series;
  PeriodStats? stats;
  RatesException? error;
  bool loading = false;
  String? _loadedKey;
  int _generation = 0;

  String get base => converter.from;
  String get quote => converter.to;

  String? get _key {
    final end = rates.day?.date;
    return end == null ? null : '$base/$quote@${end.toIso8601String()}';
  }

  void _maybeReload() {
    if (_key != null && _key != _loadedKey && !loading) load();
  }

  Future<void> load({bool force = false}) async {
    final key = _key;
    final end = rates.day?.date;
    if (key == null || end == null) return;
    if (!force && key == _loadedKey && series != null) return;
    final generation = ++_generation;
    loading = true;
    notifyListeners();
    try {
      final result = await repository.series(days: days, base: base, quote: quote, end: end);
      if (generation != _generation) return; // a newer request (pair changed) won
      series = result;
      stats = PeriodStats.compute(result.points);
      error = null;
      _loadedKey = key;
    } on RatesException catch (e) {
      if (generation == _generation) error = e;
    } catch (e) {
      if (generation == _generation) error = NetworkFailure(e.toString());
    } finally {
      if (generation == _generation) {
        loading = false;
        notifyListeners();
        if (_key != _loadedKey) _maybeReload(); // pair changed while loading
      }
    }
  }

  @override
  void dispose() {
    converter.removeListener(_maybeReload);
    rates.removeListener(_maybeReload);
    super.dispose();
  }
}
