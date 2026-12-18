import 'dart:async';

import '../../../data/repositories/alarm_history_storage.dart';
import '../../../domain/entities/alarm.dart';
import '../cubit/alarms_cubit.dart';

/// Saves the latest alarms on the device and shows those of earlier
/// sessions at startup, so they can be read without a connection.
class AlarmHistoryRecorder {
  AlarmHistoryRecorder({
    required this._alarms,
    required this._storage,
    this.debounce = const Duration(seconds: 1),
  });

  /// How many alarms are kept on the device (all sessions together).
  static const maxStored = 50;

  final AlarmsCubit _alarms;
  final AlarmHistoryStorage _storage;
  final Duration debounce;
  StreamSubscription<AlarmsState>? _sub;
  Timer? _pending;
  bool _dirty = false;

  /// Loads the saved alarms, then records every change. Saving only starts
  /// after loading, so an early save cannot erase the stored history.
  Future<void> start() async {
    _alarms.restorePrevious(await _storage.load());
    _sub = _alarms.stream.listen((_) {
      _dirty = true;
      _pending?.cancel();
      _pending = Timer(debounce, flush);
    });
  }

  /// What is written: this session first, then earlier sessions, most
  /// recent first, without duplicates, capped to [maxStored].
  static List<Alarm> toStore(AlarmsState state) {
    final seen = <String>{};
    return [
      for (final a in [...state.session, ...state.previous])
        if (seen.add(a.alertId)) a,
    ].take(maxStored).toList();
  }

  /// Writes now (also called when the app goes to the background, where
  /// Android may kill the process without notice).
  Future<void> flush() async {
    _pending?.cancel();
    if (!_dirty) return;
    _dirty = false;
    await _storage.save(toStore(_alarms.state));
  }

  Future<void> dispose() async {
    _pending?.cancel(); // synchronously, before any await
    await _sub?.cancel();
    await flush();
  }
}
