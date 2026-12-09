/// Calendar helpers. Days are represented as UTC midnight [DateTime]s so that
/// comparisons and map keys never depend on the device time zone.
library;

DateTime dayOf(DateTime value) => DateTime.utc(value.year, value.month, value.day);

DateTime addDays(DateTime day, int days) =>
    DateTime.utc(day.year, day.month, day.day + days);

bool isWeekend(DateTime day) =>
    day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;

/// The same day if it is a business day, otherwise the preceding Friday.
DateTime businessDayOnOrBefore(DateTime day) {
  var current = dayOf(day);
  while (isWeekend(current)) {
    current = addDays(current, -1);
  }
  return current;
}

DateTime previousBusinessDay(DateTime day) => businessDayOnOrBefore(addDays(day, -1));

/// Business days in the closed range [from, to], oldest first.
List<DateTime> businessDaysBetween(DateTime from, DateTime to) {
  final result = <DateTime>[];
  for (var day = dayOf(from); !day.isAfter(dayOf(to)); day = addDays(day, 1)) {
    if (!isWeekend(day)) result.add(day);
  }
  return result;
}

/// `2026-12-09` — stable key for storage.
String dayKey(DateTime day) {
  final d = dayOf(day);
  return '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

DateTime parseDayKey(String key) => dayOf(DateTime.parse(key));
