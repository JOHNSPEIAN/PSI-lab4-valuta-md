import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/settings_store.dart';
import '../domain/amount_input.dart';
import '../domain/conversion.dart';
import 'rates_controller.dart';

/// The converter: typed amount, currency pair, result and a short history.
class ConverterController extends ChangeNotifier {
  ConverterController(this._settings, this.rates)
    : from = _settings.fromCode,
      to = _settings.toCode,
      history = _settings.history {
    rates.addListener(notifyListeners);
  }

  final SettingsStore _settings;
  final RatesController rates;

  String amountText = '100';
  String from;
  String to;
  List<HistoryEntry> history;
  Timer? _historyTimer;

  AmountParseResult get parsed => parseAmount(amountText);

  Conversion? get conversion {
    final day = rates.day;
    final value = parsed.value;
    if (day == null || value == null) return null;
    return convert(value, from, to, day);
  }

  void press(String key) {
    final next = applyKey(amountText, key);
    if (next == amountText) return;
    amountText = next;
    _changed();
  }

  void clear() {
    amountText = '';
    _changed();
  }

  void setAmount(double value) {
    amountText = Fmt2.toInput(value);
    _changed();
  }

  /// Validates text from the clipboard; returns the error or null when it was accepted.
  AmountError? paste(String text) {
    final result = parseAmount(text);
    if (!result.isValid) return result.error;
    setAmount(result.value!);
    return null;
  }

  void setFrom(String code) {
    if (code == to) to = from; // picking the other side's currency swaps the pair
    from = code;
    _pairChanged();
  }

  void setTo(String code) {
    if (code == from) from = to;
    to = code;
    _pairChanged();
  }

  void swap() {
    final old = from;
    from = to;
    to = old;
    _pairChanged();
  }

  void setPair(String newFrom, String newTo) {
    from = newFrom;
    to = newTo;
    _pairChanged();
  }

  void repeat(HistoryEntry entry) {
    from = entry.from;
    to = entry.to;
    amountText = Fmt2.toInput(entry.amount);
    _pairChanged();
  }

  Future<void> clearHistory() async {
    history = [];
    await _settings.setHistory(history);
    notifyListeners();
  }

  void _pairChanged() {
    unawaited(_settings.setPair(from, to));
    _changed();
  }

  /// A conversion lands in the history once the user stops typing for a moment.
  void _changed() {
    notifyListeners();
    _historyTimer?.cancel();
    _historyTimer = Timer(const Duration(milliseconds: 1500), _remember);
  }

  void _remember() {
    final c = conversion;
    if (c == null || from == to) return;
    final last = history.isEmpty ? null : history.first;
    if (last != null && last.from == from && last.to == to && last.amount == c.amount) return;
    history = [
      HistoryEntry(
        from: from,
        to: to,
        amount: c.amount,
        result: c.result,
        rateDate: c.date,
        at: DateTime.now(),
      ),
      ...history,
    ].take(SettingsStore.historyLimit).toList();
    unawaited(_settings.setHistory(history));
    notifyListeners();
  }

  @override
  void dispose() {
    _historyTimer?.cancel();
    rates.removeListener(notifyListeners);
    super.dispose();
  }
}

/// Amount ↔ keypad text (comma as the decimal separator, at most 2 decimals).
abstract final class Fmt2 {
  static String toInput(double value) {
    final fixed = value.toStringAsFixed(maxFractionDigits);
    final trimmed = fixed.contains('.') ? fixed.replaceFirst(RegExp(r'\.?0+$'), '') : fixed;
    return trimmed.replaceAll('.', ',');
  }
}
