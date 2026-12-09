import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One conversion the user made (shown in "History").
class HistoryEntry {
  const HistoryEntry({
    required this.from,
    required this.to,
    required this.amount,
    required this.result,
    required this.rateDate,
    required this.at,
  });

  final String from;
  final String to;
  final double amount;
  final double result;
  final DateTime rateDate;
  final DateTime at;

  Map<String, Object> toJson() => {
        'from': from,
        'to': to,
        'amount': amount,
        'result': result,
        'rateDate': rateDate.toIso8601String(),
        'at': at.toIso8601String(),
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> json) => HistoryEntry(
        from: json['from'] as String,
        to: json['to'] as String,
        amount: (json['amount'] as num).toDouble(),
        result: (json['result'] as num).toDouble(),
        rateDate: DateTime.parse(json['rateDate'] as String),
        at: DateTime.parse(json['at'] as String),
      );
}

/// Small user preferences: theme, chosen pair, favourite currencies, conversion history.
class SettingsStore {
  SettingsStore(this._prefs);

  final SharedPreferences _prefs;

  static const historyLimit = 20;

  ThemeMode get themeMode => ThemeMode.values.firstWhere(
        (m) => m.name == _prefs.getString('themeMode'),
        orElse: () => ThemeMode.system,
      );
  Future<void> setThemeMode(ThemeMode mode) => _prefs.setString('themeMode', mode.name);

  String get fromCode => _prefs.getString('from') ?? 'USD';
  String get toCode => _prefs.getString('to') ?? 'MDL';
  Future<void> setPair(String from, String to) async {
    await _prefs.setString('from', from);
    await _prefs.setString('to', to);
  }

  Set<String> get favorites =>
      (_prefs.getStringList('favorites') ?? const ['EUR', 'USD', 'RON', 'UAH']).toSet();
  Future<void> setFavorites(Set<String> codes) =>
      _prefs.setStringList('favorites', codes.toList()..sort());

  List<HistoryEntry> get history {
    final raw = _prefs.getStringList('history') ?? const [];
    final entries = <HistoryEntry>[];
    for (final item in raw) {
      try {
        entries.add(HistoryEntry.fromJson(jsonDecode(item) as Map<String, dynamic>));
      } catch (_) {
        // skip a damaged entry instead of losing the whole history
      }
    }
    return entries;
  }

  Future<void> setHistory(List<HistoryEntry> entries) => _prefs.setStringList(
      'history', entries.take(historyLimit).map((e) => jsonEncode(e.toJson())).toList());
}
