import 'dart:math' as math;

import 'models.dart';

enum Trend { rise, fall, flat }

/// Statistics of a currency pair over a period (weekly and monthly comparison screens).
class PeriodStats {
  const PeriodStats._({
    required this.points,
    required this.min,
    required this.max,
    required this.average,
    required this.first,
    required this.last,
    required this.change,
    required this.changePercent,
    required this.trend,
    required this.volatilityPercent,
  });

  /// Changes smaller than this (in %) are reported as "no change": BNM quotes 4 decimals,
  /// so anything below half a basis point is rounding noise.
  static const flatThresholdPercent = 0.005;

  final List<RatePoint> points;
  final RatePoint min;
  final RatePoint max;
  final double average;
  final RatePoint first;
  final RatePoint last;

  /// last − first, in units of the quote currency.
  final double change;

  /// change / first × 100.
  final double changePercent;
  final Trend trend;

  /// Population standard deviation relative to the average, in %.
  final double volatilityPercent;

  /// Returns null for an empty series: there is nothing to compare.
  static PeriodStats? compute(Iterable<RatePoint> series) {
    final points = series.toList()..sort((a, b) => a.date.compareTo(b.date));
    if (points.isEmpty) return null;

    var min = points.first;
    var max = points.first;
    var sum = 0.0;
    for (final point in points) {
      if (point.value < min.value) min = point;
      if (point.value > max.value) max = point;
      sum += point.value;
    }
    final average = sum / points.length;
    final first = points.first;
    final last = points.last;
    final change = last.value - first.value;
    final changePercent = first.value == 0 ? 0.0 : change / first.value * 100;

    final variance =
        points.fold<double>(0, (acc, p) => acc + math.pow(p.value - average, 2)) / points.length;
    final volatility = average == 0 ? 0.0 : math.sqrt(variance) / average * 100;

    final Trend trend;
    if (changePercent.abs() < flatThresholdPercent) {
      trend = Trend.flat;
    } else {
      trend = change > 0 ? Trend.rise : Trend.fall;
    }

    return PeriodStats._(
      points: List.unmodifiable(points),
      min: min,
      max: max,
      average: average,
      first: first,
      last: last,
      change: change,
      changePercent: changePercent,
      trend: trend,
      volatilityPercent: volatility,
    );
  }
}
