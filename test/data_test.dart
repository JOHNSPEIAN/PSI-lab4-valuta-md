import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:valuta_md/data/bnm_api.dart';
import 'package:valuta_md/data/bnm_parser.dart';
import 'package:valuta_md/data/rates_repository.dart';
import 'package:valuta_md/data/rates_store.dart';
import 'package:valuta_md/domain/errors.dart';
import 'package:valuta_md/domain/models.dart';

final _fixture = File('test/fixtures/bnm_2026-12-09.xml').readAsStringSync();
final _requested = DateTime.utc(2026, 12, 9);

/// Answers from a map; dates missing from it are "not published".
class FakeSource implements RatesSource {
  FakeSource(this.answers);

  final Map<DateTime, Object> answers;
  final calls = <DateTime>[];

  @override
  Future<RatesDay> fetchDay(DateTime day) async {
    calls.add(day);
    final answer = answers[day];
    if (answer == null) throw NotPublished(day);
    if (answer is RatesException) throw answer;
    return answer as RatesDay;
  }
}

RatesDay usdDay(int day, double usd) => RatesDay(DateTime.utc(2026, 12, day), [
  ExchangeRate(currency: const Currency('USD', 'Доллар США'), nominal: 1, value: usd),
]);

void main() {
  group('BNM XML parsing', () {
    test('parses the recorded answer of 09.12.2026', () {
      final day = parseBnmXml(_fixture, _requested);
      expect(day.date, _requested);
      expect(day.rates.length, 40);
      expect(day.rate('USD')!.value, 18.5843);
      expect(day.rate('USD')!.currency.name, 'Доллар США');
      expect(day.rate('HUF')!.nominal, 100);
      expect(day.perUnit('HUF'), closeTo(0.054647, 1e-12));
      expect(day.perUnit('MDL'), 1);
    });

    test('empty answer and document without currencies mean "not published"', () {
      expect(() => parseBnmXml('', _requested), throwsA(isA<NotPublished>()));
      expect(() => parseBnmXml('<ValCurs Date="09.12.2026"></ValCurs>', _requested), throwsA(isA<NotPublished>()));
    });

    for (final (name, xml) in [
      ('broken XML', '<ValCurs><Valute><CharCode>USD'),
      ('HTML page', '<html><body>maintenance</body></html>'),
      ('missing value', '<ValCurs><Valute><CharCode>USD</CharCode><Nominal>1</Nominal><Name>x</Name></Valute></ValCurs>'),
      ('text value', '<ValCurs><Valute><CharCode>USD</CharCode><Nominal>1</Nominal><Name>x</Name><Value>n/a</Value></Valute></ValCurs>'),
      ('bad date', '<ValCurs Date="31.02.2026"><Valute><CharCode>USD</CharCode><Nominal>1</Nominal><Name>x</Name><Value>1</Value></Valute></ValCurs>'),
    ]) {
      test('$name is reported as malformed data', () {
        expect(() => parseBnmXml(xml, _requested), throwsA(isA<MalformedData>()));
      });
    }
  });

  group('repository', () {
    final today = DateTime.utc(2026, 12, 9);

    test('weekend uses Friday and explains it', () async {
      final source = FakeSource({DateTime.utc(2026, 12, 4): usdDay(4, 18.5)});
      final repo = RatesRepository(source: source, store: RatesStore(), clock: () => today);
      final snap = await repo.latest(on: DateTime.utc(2026, 12, 6));
      expect(snap.day.date, DateTime.utc(2026, 12, 4));
      expect(snap.notice!.kind, RateNoticeKind.weekend);
      expect(source.calls, [DateTime.utc(2026, 12, 4)]);
    });

    test('no network: falls back to the saved day and marks it offline', () async {
      final store = RatesStore();
      await store.putDay(usdDay(8, 18.5), DateTime.utc(2026, 12, 8, 12));
      final source = FakeSource({today: const NetworkFailure('offline')});
      final snap = await RatesRepository(source: source, store: store, clock: () => today).latest(refresh: true);
      expect(snap.origin, DataOrigin.offline);
      expect(snap.day.date, DateTime.utc(2026, 12, 8));
    });

    test('no network and nothing saved: a typed error, not a crash', () async {
      final repo = RatesRepository(
        source: FakeSource({today: const NetworkFailure('offline')}),
        store: RatesStore(),
        clock: () => today,
      );
      expect(repo.latest(), throwsA(isA<NoRatesAvailable>()));
    });

    test('week series: business days only, saved days reused, empty when nothing is known', () async {
      final store = RatesStore();
      final source = FakeSource({
        for (final d in [3, 4, 7, 8, 9]) DateTime.utc(2026, 12, d): usdDay(d, 18 + d / 100),
      });
      final repo = RatesRepository(source: source, store: store, clock: () => today);
      final week = await repo.series(days: 7, base: 'USD', quote: 'MDL', end: today);
      expect(week.points.length, 5);
      expect(week.unavailableDays, 0);

      source.calls.clear();
      await repo.series(days: 7, base: 'USD', quote: 'MDL', end: today);
      expect(source.calls, isEmpty); // everything came from the local database

      final offline = RatesRepository(
        source: FakeSource({for (final d in [1, 2]) DateTime.utc(2026, 12, d): const NetworkFailure('x')}),
        store: RatesStore(),
        clock: () => today,
      );
      final empty = await offline.series(days: 2, base: 'USD', quote: 'MDL', end: DateTime.utc(2026, 12, 2));
      expect(empty.points, isEmpty);
      expect(empty.offline, isTrue);
    });
  });

  group('local database survives a restart', () {
    test('a new FileRatesStore reads what the previous one saved', () async {
      final dir = await Directory.systemTemp.createTemp('valuta_test');
      final file = File('${dir.path}/rates_db.json');
      final first = FileRatesStore(file);
      await first.putDay(usdDay(9, 18.5843), DateTime.utc(2026, 12, 9, 14));
      await first.markEmpty([DateTime.utc(2026, 12, 1)]);

      final restarted = FileRatesStore(file);
      await restarted.load();
      expect(restarted.day(DateTime.utc(2026, 12, 9))!.rate('USD')!.value, 18.5843);
      expect(restarted.isKnownEmpty(DateTime.utc(2026, 12, 1)), isTrue);

      await file.writeAsString('{corrupted');
      final broken = FileRatesStore(file);
      await broken.load(); // must not throw
      expect(broken.dayCount, 0);
      await dir.delete(recursive: true);
    });
  });
}
