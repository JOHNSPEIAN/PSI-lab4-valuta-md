import 'dart:convert';
import 'dart:io';

import '../domain/calendar.dart';
import '../domain/models.dart';

/// Local database of official rates, one entry per day. Published rates never change,
/// so stored days are valid forever and survive restarts.
class RatesStore {
  final Map<String, ({RatesDay day, DateTime savedAt})> _days = {};
  final Set<String> _empty = {};

  Future<void> load() async {}

  RatesDay? day(DateTime date) => _days[dayKey(date)]?.day;

  DateTime? savedAt(DateTime date) => _days[dayKey(date)]?.savedAt;

  /// True when the source said "nothing published" for a past date (a holiday).
  bool isKnownEmpty(DateTime date) => _empty.contains(dayKey(date));

  int get dayCount => _days.length;

  DateTime? get lastUpdated => _days.values.isEmpty
      ? null
      : _days.values.map((e) => e.savedAt).reduce((a, b) => a.isAfter(b) ? a : b);

  /// The newest stored day not later than [date].
  RatesDay? latestOnOrBefore(DateTime date) {
    final limit = dayKey(date);
    final keys = _days.keys.where((k) => k.compareTo(limit) <= 0).toList()..sort();
    return keys.isEmpty ? null : _days[keys.last]!.day;
  }

  Future<void> putAll(Iterable<RatesDay> days, DateTime savedAt) async {
    var changed = false;
    for (final day in days) {
      _days[dayKey(day.date)] = (day: day, savedAt: savedAt);
      _empty.remove(dayKey(day.date));
      changed = true;
    }
    if (changed) await persist();
  }

  Future<void> putDay(RatesDay day, DateTime savedAt) => putAll([day], savedAt);

  Future<void> markEmpty(Iterable<DateTime> dates) async {
    final before = _empty.length;
    _empty.addAll(dates.map(dayKey));
    if (_empty.length != before) await persist();
  }

  Future<void> clear() async {
    _days.clear();
    _empty.clear();
    await persist();
  }

  Future<void> persist() async {}

  Map<String, Object> toJson() => {
        'schema': 1,
        'days': {
          for (final entry in _days.entries)
            entry.key: {
              'savedAt': entry.value.savedAt.toIso8601String(),
              'rates': entry.value.day.toJson()['rates']!,
            },
        },
        'empty': _empty.toList()..sort(),
      };

  void restoreFromJson(Map<String, dynamic> json) {
    _days.clear();
    _empty.clear();
    if (json['schema'] != 1) return;
    final days = json['days'] as Map<String, dynamic>;
    for (final entry in days.entries) {
      final value = entry.value as Map<String, dynamic>;
      final day = RatesDay.fromJson({'date': entry.key, 'rates': value['rates']});
      _days[entry.key] = (day: day, savedAt: DateTime.parse(value['savedAt'] as String));
    }
    _empty.addAll((json['empty'] as List).cast<String>());
  }
}

/// [RatesStore] persisted as one JSON file in the app's documents folder.
/// Writes go to a temporary file first and then replace the old one, so a crash never
/// leaves a half-written database; an unreadable file is ignored instead of crashing.
class FileRatesStore extends RatesStore {
  FileRatesStore(this.file);

  final File file;

  @override
  Future<void> load() async {
    try {
      if (!await file.exists()) return;
      restoreFromJson(jsonDecode(await file.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      // Corrupted or foreign file: start with an empty database rather than crash.
      restoreFromJson(const {});
    }
  }

  @override
  Future<void> persist() async {
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(toJson()), flush: true);
    await temp.rename(file.path);
  }
}
