import 'package:flutter_test/flutter_test.dart';
import 'package:valuta_md/domain/amount_input.dart';
import 'package:valuta_md/domain/calendar.dart';
import 'package:valuta_md/domain/conversion.dart';
import 'package:valuta_md/domain/models.dart';
import 'package:valuta_md/domain/period_stats.dart';

RatePoint p(int day, double value) => RatePoint(DateTime.utc(2026, 12, day), value);

RatesDay sampleDay() => RatesDay(DateTime.utc(2026, 12, 9), [
  ExchangeRate(currency: const Currency('USD', 'Доллар США'), nominal: 1, value: 18.5843),
  ExchangeRate(currency: const Currency('EUR', 'Евро'), nominal: 1, value: 20.1454),
  ExchangeRate(currency: const Currency('HUF', 'Форинт'), nominal: 100, value: 5.4647),
]);

void main() {
  group('PeriodStats (comparison screens)', () {
    test('min, max with dates, average, absolute and percent change', () {
      final stats = PeriodStats.compute([p(1, 18.0), p(2, 18.6), p(3, 17.9), p(4, 18.3)])!;
      expect(stats.min.value, 17.9);
      expect(stats.min.date, DateTime.utc(2026, 12, 3));
      expect(stats.max.value, 18.6);
      expect(stats.max.date, DateTime.utc(2026, 12, 2));
      expect(stats.average, closeTo(18.2, 1e-12));
      expect(stats.change, closeTo(0.3, 1e-12));
      expect(stats.changePercent, closeTo(0.3 / 18.0 * 100, 1e-9));
      expect(stats.trend, Trend.rise);
    });

    test('falling series reports a fall with a negative percentage', () {
      final stats = PeriodStats.compute([p(1, 20.0), p(2, 19.5)])!;
      expect(stats.change, closeTo(-0.5, 1e-12));
      expect(stats.changePercent, closeTo(-2.5, 1e-12));
      expect(stats.trend, Trend.fall);
    });

    test('changes below half a basis point count as "no change"', () {
      expect(PeriodStats.compute([p(1, 18.5843), p(2, 18.5843)])!.trend, Trend.flat);
      expect(PeriodStats.compute([p(1, 18.5843), p(2, 18.5844)])!.trend, Trend.flat);
      expect(PeriodStats.compute([p(1, 18.5843), p(2, 18.5893)])!.trend, Trend.rise);
    });

    test('points are sorted by date before computing', () {
      final stats = PeriodStats.compute([p(3, 3), p(1, 1), p(2, 2)])!;
      expect(stats.first.value, 1);
      expect(stats.last.value, 3);
    });

    test('empty data set gives no statistics instead of crashing', () {
      expect(PeriodStats.compute(const []), isNull);
    });

    test('single point: no change, flat trend, zero spread', () {
      final stats = PeriodStats.compute([p(9, 18.5843)])!;
      expect(stats.change, 0);
      expect(stats.changePercent, 0);
      expect(stats.trend, Trend.flat);
      expect(stats.volatilityPercent, 0);
      expect(stats.min.value, stats.max.value);
    });
  });

  group('conversion', () {
    final day = sampleDay();

    test('foreign to MDL and back', () {
      expect(convert(100, 'USD', 'MDL', day)!.result, closeTo(1858.43, 1e-9));
      expect(convert(1858.43, 'MDL', 'USD', day)!.result, closeTo(100, 1e-9));
    });

    test('cross rate through MDL and nominal 100', () {
      expect(convert(100, 'EUR', 'USD', day)!.result, closeTo(100 * 20.1454 / 18.5843, 1e-9));
      expect(convert(1000, 'HUF', 'MDL', day)!.result, closeTo(54.647, 1e-9));
    });

    test('identical currencies give the amount and rate 1', () {
      final c = convert(42, 'EUR', 'EUR', day)!;
      expect(c.result, 42);
      expect(c.rate, 1);
      expect(c.inverseRate, 1);
    });

    test('unknown currency returns null', () => expect(convert(1, 'XYZ', 'MDL', day), isNull));
  });

  group('amount validation', () {
    test('accepts human formats', () {
      expect(parseAmount('1500').value, 1500);
      expect(parseAmount('1 500,50').value, 1500.5);
      expect(parseAmount('0.5').value, 0.5);
      expect(parseAmount(',25').value, 0.25);
    });

    for (final (input, error) in [
      ('', AmountError.empty),
      ('   ', AmountError.empty),
      (null, AmountError.empty),
      ('abc', AmountError.notANumber),
      ('12a', AmountError.notANumber),
      ('1,2,3', AmountError.notANumber),
      ('0', AmountError.zero),
      ('0,00', AmountError.zero),
      ('-5', AmountError.negative),
      ('1,234', AmountError.tooManyDecimals),
      ('9999999999999', AmountError.tooLarge),
    ]) {
      test('rejects "$input" as $error', () => expect(parseAmount(input).error, error));
    }
  });

  group('keypad editing', () {
    String type(String keys) => keys.split('').fold('', (text, k) => applyKey(text, k == '<' ? Keys.backspace : k));

    test('builds numbers and ignores invalid keystrokes', () {
      expect(type('100'), '100');
      expect(type(',5'), '0,5');
      expect(type('007'), '7'); // no leading zeros
      expect(type('1,2,3'), '1,23'); // one comma only
      expect(type('1,239'), '1,23'); // at most two decimals
      expect(type('12<'), '1');
      expect(type('a1'), '1');
      expect(type('9' * 20).length, maxIntegerDigits);
    });
  });

  group('business days', () {
    test('weekend maps to Friday and periods skip weekends', () {
      expect(businessDayOnOrBefore(DateTime.utc(2026, 12, 6)), DateTime.utc(2026, 12, 4));
      expect(previousBusinessDay(DateTime.utc(2026, 12, 7)), DateTime.utc(2026, 12, 4));
      expect(businessDaysBetween(DateTime.utc(2026, 12, 3), DateTime.utc(2026, 12, 9)).length, 5);
    });
  });
}
