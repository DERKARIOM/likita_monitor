import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/alarm.dart';
import '../models/alarm_json.dart';

/// Keeps the latest alarms on the device so they can be read offline.
abstract interface class AlarmHistoryStorage {
  /// Most recent first. Never throws: unreadable data gives an empty list.
  Future<List<Alarm>> load();

  Future<void> save(List<Alarm> alarms);
}

/// [AlarmHistoryStorage] backed by `shared_preferences` (one JSON string).
///
/// A few dozen small records: a database would be overkill here.
class SharedPrefsAlarmHistoryStorage implements AlarmHistoryStorage {
  SharedPrefsAlarmHistoryStorage({SharedPreferencesAsync? prefs})
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const _key = 'alarm_history';
  final SharedPreferencesAsync _prefs;

  @override
  Future<List<Alarm>> load() async {
    try {
      final raw = await _prefs.getString(_key);
      if (raw == null) return const [];
      return decodeHistory(raw);
    } on Exception catch (e) {
      debugPrint('Alarm history unreadable, ignored: $e');
      return const [];
    }
  }

  @override
  Future<void> save(List<Alarm> alarms) async {
    try {
      await _prefs.setString(_key, encodeHistory(alarms));
    } on Exception catch (e) {
      // Losing the offline copy must never break live monitoring.
      debugPrint('Alarm history not saved: $e');
    }
  }
}

String encodeHistory(List<Alarm> alarms) => jsonEncode({
  'version': AlarmJson.version,
  'alarms': [for (final a in alarms) AlarmJson.encode(a)],
});

/// Skips individual invalid records instead of dropping the whole history.
List<Alarm> decodeHistory(String raw) {
  final json = jsonDecode(raw);
  if (json is! Map || json['version'] != AlarmJson.version) return const [];
  final list = json['alarms'];
  if (list is! List) return const [];
  final out = <Alarm>[];
  for (final item in list) {
    try {
      out.add(AlarmJson.decode(item));
    } on FormatException catch (e) {
      debugPrint('Stored alarm skipped: $e');
    }
  }
  return out;
}
