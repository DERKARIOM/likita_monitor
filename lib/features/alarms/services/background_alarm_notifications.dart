import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../domain/entities/alarm.dart';
import '../cubit/alarms_cubit.dart';
import 'alarm_notifier.dart';

/// Posts a system notification when an alarm starts while the app is in
/// the background, and removes it when the alarm ends or the app returns
/// to the foreground (the alarm is then visible on screen).
///
/// Limitation: this runs in the app process. Without a foreground service,
/// Android may stop the process (and the MQTT connection) after some time
/// in the background; nothing is notified after that.
class BackgroundAlarmNotifications {
  BackgroundAlarmNotifications({
    required AlarmsCubit alarms,
    required this._notifier,
    AppLifecycleState? initialState,
  }) : _inBackground = _isBackground(initialState),
       _known = {for (final a in alarms.state.active.values) _episode(a)} {
    _sub = alarms.stream.listen(_onAlarms);
  }

  final AlarmNotifier _notifier;
  late final StreamSubscription<AlarmsState> _sub;
  bool _inBackground;

  /// Episodes already active (`device|condition`), so a recovered alarm
  /// replaced by the live one for the same condition is not notified twice.
  Set<String> _known;

  /// Notifications currently displayed, by episode.
  final Map<String, Alarm> _shown = {};

  bool get inBackground => _inBackground;

  static bool _isBackground(AppLifecycleState? s) =>
      s != null && s != AppLifecycleState.resumed;

  static String _episode(Alarm a) => '${a.deviceId}|${a.conditionKey}';

  void onLifecycleChanged(AppLifecycleState state) {
    _inBackground = _isBackground(state);
    if (!_inBackground && _shown.isNotEmpty) {
      _shown.clear();
      unawaited(_notifier.cancelAll());
    }
  }

  void _onAlarms(AlarmsState state) {
    final active = {for (final a in state.active.values) _episode(a): a};
    for (final MapEntry(key: episode, value: alarm) in active.entries) {
      if (_known.contains(episode)) continue;
      if (_inBackground) {
        _shown[episode] = alarm;
        unawaited(_notifier.show(alarm));
      }
    }
    for (final episode in _shown.keys.toList()) {
      if (!active.containsKey(episode)) {
        unawaited(_notifier.cancel(_shown.remove(episode)!));
      }
    }
    _known = active.keys.toSet();
  }

  Future<void> dispose() => _sub.cancel();
}
