import '../domain/calendar.dart';
import '../domain/errors.dart';
import '../domain/models.dart';
import 'bnm_api.dart';
import 'rates_store.dart';

/// Where the shown rates came from.
enum DataOrigin {
  /// Downloaded from the National Bank of Moldova just now.
  network,

  /// Read from the device database (published rates never change, so this is still exact).
  storage,

  /// The source could not be reached; the newest saved day is shown instead.
  offline,
}

enum RateNoticeKind { weekend, notPublished, notYetPublished }

/// Why the rate date differs from the requested date.
class RateNotice {
  const RateNotice(this.kind, this.requested, this.used);

  final RateNoticeKind kind;
  final DateTime requested;
  final DateTime used;
}

class RatesSnapshot {
  const RatesSnapshot({
    required this.day,
    required this.origin,
    required this.requested,
    this.savedAt,
    this.notice,
    this.failure,
  });

  final RatesDay day;
  final DataOrigin origin;
  final DateTime requested;
  final DateTime? savedAt;
  final RateNotice? notice;

  /// Why the network could not be used (only for [DataOrigin.offline]).
  final RatesException? failure;
}

class SeriesResult {
  const SeriesResult({
    required this.points,
    required this.from,
    required this.to,
    required this.businessDays,
    required this.unavailableDays,
    required this.offline,
  });

  final List<RatePoint> points;
  final DateTime from;
  final DateTime to;

  /// Business days in the period.
  final int businessDays;

  /// Business days that could not be loaded (no network and not saved).
  final int unavailableDays;

  /// At least one request failed because the source was unreachable.
  final bool offline;
}

/// Combines the BNM feed with the local database: weekends map to Friday, unpublished dates
/// step back, every downloaded day is saved, and without network the saved days are used.
class RatesRepository {
  RatesRepository({
    required this.source,
    required this.store,
    DateTime Function()? clock,
    this.maxFallbackDays = 10,
    this.parallelism = 6,
  }) : _clock = clock ?? DateTime.now;

  final RatesSource source;
  final RatesStore store;
  final DateTime Function() _clock;
  final int maxFallbackDays;
  final int parallelism;

  DateTime get today => dayOf(_clock());

  /// Rates in force on [on] (default: today).
  Future<RatesSnapshot> latest({DateTime? on, bool refresh = false}) async {
    final requested = dayOf(on ?? _clock());
    final earliest = addDays(requested, -maxFallbackDays);
    var candidate = businessDayOnOrBefore(requested);
    RatesException? failure;

    while (!candidate.isBefore(earliest)) {
      final stored = store.day(candidate);
      if (stored != null && !refresh) return _snapshot(stored, DataOrigin.storage, requested);
      if (store.isKnownEmpty(candidate) && !refresh) {
        candidate = previousBusinessDay(candidate);
        continue;
      }
      try {
        final day = await source.fetchDay(candidate);
        await store.putDay(day, _clock());
        return _snapshot(day, DataOrigin.network, requested);
      } on NotPublished {
        if (candidate.isBefore(today)) await store.markEmpty([candidate]);
        candidate = previousBusinessDay(candidate);
      } on NetworkFailure catch (e) {
        failure = e;
        break;
      } on MalformedData catch (e) {
        failure = e;
        break;
      }
    }

    if (failure != null) {
      final saved = store.latestOnOrBefore(requested);
      if (saved != null) return _snapshot(saved, DataOrigin.offline, requested, failure: failure);
      throw NoRatesAvailable(failure);
    }
    throw const NoRatesAvailable(null);
  }

  /// Values of [base] in [quote] for every business day of the [days]-day period ending at [end].
  Future<SeriesResult> series({
    required int days,
    required String base,
    required String quote,
    required DateTime end,
  }) async {
    final to = dayOf(end);
    final from = addDays(to, -(days - 1));
    final wanted = businessDaysBetween(from, to);
    final missing = wanted.where((d) => store.day(d) == null && !store.isKnownEmpty(d)).toList();

    var offline = false;
    var unavailable = 0;
    final downloaded = <RatesDay>[];
    final noRates = <DateTime>[];
    for (var i = 0; i < missing.length; i += parallelism) {
      final chunk = missing.skip(i).take(parallelism).toList();
      if (offline) {
        unavailable += chunk.length; // do not keep hammering an unreachable source
        continue;
      }
      final results = await Future.wait(
        chunk.map((day) async {
          try {
            return await source.fetchDay(day);
          } on NotPublished {
            if (day.isBefore(today)) noRates.add(day);
            return null;
          } on RatesException {
            offline = true;
            unavailable++;
            return null;
          }
        }),
      );
      downloaded.addAll(results.whereType<RatesDay>());
    }
    if (downloaded.isNotEmpty) await store.putAll(downloaded, _clock());
    if (noRates.isNotEmpty) await store.markEmpty(noRates);

    final points = <RatePoint>[];
    for (final day in wanted) {
      final value = store.day(day)?.pairRate(base, quote);
      if (value != null) points.add(RatePoint(day, value));
    }
    return SeriesResult(
      points: points,
      from: from,
      to: to,
      businessDays: wanted.length,
      unavailableDays: unavailable,
      offline: offline,
    );
  }

  /// The previous published day before [day] (for the daily change on the rates list).
  Future<RatesDay?> previousDay(RatesDay day) async {
    var candidate = previousBusinessDay(day.date);
    for (var i = 0; i < maxFallbackDays; i++) {
      final stored = store.day(candidate);
      if (stored != null) return stored;
      if (!store.isKnownEmpty(candidate)) {
        try {
          final fetched = await source.fetchDay(candidate);
          await store.putDay(fetched, _clock());
          return fetched;
        } on NotPublished {
          await store.markEmpty([candidate]);
        } on RatesException {
          return null;
        }
      }
      candidate = previousBusinessDay(candidate);
    }
    return null;
  }

  RatesSnapshot _snapshot(RatesDay day, DataOrigin origin, DateTime requested, {RatesException? failure}) {
    RateNotice? notice;
    if (isWeekend(requested) && day.date != requested) {
      notice = RateNotice(RateNoticeKind.weekend, requested, day.date);
    } else if (day.date != requested) {
      notice = RateNotice(
        requested.isBefore(today) ? RateNoticeKind.notPublished : RateNoticeKind.notYetPublished,
        requested,
        day.date,
      );
    }
    return RatesSnapshot(
      day: day,
      origin: origin,
      requested: requested,
      savedAt: store.savedAt(day.date),
      notice: notice,
      failure: failure,
    );
  }
}
