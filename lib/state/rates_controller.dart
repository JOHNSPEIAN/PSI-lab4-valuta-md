import 'package:flutter/foundation.dart';

import '../data/rates_repository.dart';
import '../domain/calendar.dart';
import '../domain/errors.dart';
import '../domain/models.dart';

/// Today's (or the chosen date's) rates for the whole app, plus the previous day for daily changes.
class RatesController extends ChangeNotifier {
  RatesController(this.repository);

  final RatesRepository repository;

  RatesSnapshot? snapshot;
  RatesDay? previous;
  RatesException? error;
  bool loading = false;

  /// null = "today".
  DateTime? selectedDate;

  RatesDay? get day => snapshot?.day;
  bool get isOffline => snapshot?.origin == DataOrigin.offline;
  bool get isToday => selectedDate == null || selectedDate == dayOf(DateTime.now());

  Future<void> load({bool refresh = false}) async {
    loading = true;
    notifyListeners();
    try {
      snapshot = await repository.latest(on: selectedDate, refresh: refresh);
      error = null;
    } on RatesException catch (e) {
      error = e;
    } catch (e) {
      // Never let an unexpected problem take the app down.
      error = NetworkFailure(e.toString());
    } finally {
      loading = false;
      notifyListeners();
    }
    final current = snapshot?.day;
    if (current != null) {
      previous = await repository.previousDay(current);
      notifyListeners();
    }
  }

  Future<void> selectDate(DateTime? date) async {
    selectedDate = date == null ? null : dayOf(date);
    await load();
  }
}
