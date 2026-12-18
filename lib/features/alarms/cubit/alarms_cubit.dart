import 'dart:async';

import 'package:clock/clock.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/alert_message.dart';
import '../../../data/models/monitor_snapshot.dart';
import '../../../domain/entities/alarm.dart';
import '../../../domain/entities/vital_parameter.dart';

class AlarmsState extends Equatable {
  const AlarmsState({
    this.active = const {},
    this.ended = const [],
    this.previous = const [],
  });

  /// Active alarms by alertId.
  final Map<String, Alarm> active;

  /// Ended alarms, most recent first (bounded).
  final List<Alarm> ended;

  /// Alarms of earlier app sessions, loaded from the device (read-only).
  /// Their status is the last one known when the app was closed: they never
  /// drive the sound and cannot be acknowledged.
  final List<Alarm> previous;

  /// Every alarm of this session, most important / recent first.
  List<Alarm> get session => [
    ...active.values.toList()..sort((a, b) => b.raisedAt.compareTo(a.raisedAt)),
    ...ended,
  ];

  List<Alarm> activeFor(String deviceId) => [
    for (final a in active.values)
      if (a.deviceId == deviceId) a,
  ];

  List<Alarm> endedFor(String deviceId) => [
    for (final a in ended)
      if (a.deviceId == deviceId) a,
  ];

  int get criticalCount => active.values.where((a) => a.isCritical).length;
  int get technicalCount => active.values.where((a) => a.isTechnical).length;

  @override
  List<Object?> get props => [active, ended, previous];
}

/// Owns the alarm list: pairs `raised`/`cleared` by alertId, keeps local
/// acknowledgements, and reconciles with the simulator after (re)connection.
class AlarmsCubit extends Cubit<AlarmsState> {
  AlarmsCubit({required Stream<AlertMessage> alerts})
    : super(const AlarmsState()) {
    _sub = alerts.listen(onAlert);
  }

  static const maxEnded = 200;

  late final StreamSubscription<AlertMessage> _sub;

  /// Last time an alert event was seen for `deviceId|conditionKey`, to avoid
  /// overriding a fresh MQTT event with an older HTTP snapshot.
  final _lastEventAt = <String, DateTime>{};

  void onAlert(AlertMessage msg) {
    final key = Alarm.conditionKeyOf(msg.type, msg.parameter, msg.operator);
    _lastEventAt['${msg.deviceId}|$key'] = clock.now();
    switch (msg.state) {
      case AlertState.raised:
        _raise(msg, key);
      case AlertState.cleared:
        _clear(msg, key);
    }
  }

  void _raise(AlertMessage msg, String key) {
    if (state.active.containsKey(msg.alertId)) return; // duplicate (QoS 1)
    final active = Map.of(state.active);
    // A recovered alarm for the same condition is the same episode: replace
    // it with the real one (real alertId, real values).
    active.removeWhere(
      (_, a) =>
          a.origin == AlarmOrigin.recovered &&
          a.deviceId == msg.deviceId &&
          a.conditionKey == key,
    );
    active[msg.alertId] = Alarm(
      alertId: msg.alertId,
      deviceId: msg.deviceId,
      patientId: msg.patientId,
      type: msg.type,
      severity: msg.severity,
      parameter: msg.parameter,
      operator: msg.operator,
      threshold: msg.threshold,
      value: msg.value,
      message: msg.message,
      raisedAt: msg.timestamp,
    );
    emit(
      AlarmsState(active: active, ended: state.ended, previous: state.previous),
    );
  }

  void _clear(AlertMessage msg, String key) {
    var alarm = state.active[msg.alertId];
    // Fallback for alarms rebuilt from a snapshot (their alertId is unknown).
    alarm ??= state.active.values
        .where((a) => a.deviceId == msg.deviceId && a.conditionKey == key)
        .firstOrNull;
    if (alarm == null) return;
    _end([alarm], msg.timestamp);
  }

  void _end(List<Alarm> alarms, DateTime at) {
    if (alarms.isEmpty) return;
    final active = Map.of(state.active);
    final ended = [...state.ended];
    for (final a in alarms) {
      active.remove(a.alertId);
      ended.insert(0, a.copyWith(clearedAt: at));
    }
    if (ended.length > maxEnded) ended.removeRange(maxEnded, ended.length);
    emit(AlarmsState(active: active, ended: ended, previous: state.previous));
  }

  /// Local acknowledgement: silences the alarm, which stays displayed while
  /// it is active.
  void acknowledge(String alertId, {required String reason, String? comment}) {
    final alarm = state.active[alertId];
    if (alarm == null || alarm.isAcknowledged) return;
    final ack = Acknowledgement(
      at: clock.now(),
      reason: reason,
      comment: (comment?.trim().isEmpty ?? true) ? null : comment!.trim(),
    );
    emit(
      AlarmsState(
        active: {
          ...state.active,
          alertId: alarm.copyWith(acknowledgement: ack),
        },
        ended: state.ended,
        previous: state.previous,
      ),
    );
  }

  /// Shows the alarms saved by earlier sessions. Alarms of this session
  /// (same alertId) are not duplicated.
  void restorePrevious(List<Alarm> alarms) {
    final current = {for (final a in state.session) a.alertId};
    emit(
      AlarmsState(
        active: state.active,
        ended: state.ended,
        previous: [
          for (final a in alarms)
            if (!current.contains(a.alertId)) a,
        ],
      ),
    );
  }

  /// Aligns local alarms with `GET /monitors`.
  ///
  /// Alerts are not retained by the broker, so alarms raised before the app
  /// connected (or while offline) are never received; likewise a `cleared`
  /// can be missed while offline. [fetchStartedAt] protects conditions that
  /// had a live MQTT event since the request was sent.
  void reconcile(List<MonitorSnapshot> snapshots, DateTime fetchStartedAt) {
    final now = clock.now();
    final active = Map.of(state.active);
    final toEnd = <Alarm>[];
    for (final snap in snapshots) {
      bool fresh(String key) =>
          !(_lastEventAt['${snap.deviceId}|$key']?.isBefore(fetchStartedAt) ??
              true);

      final local = active.values.where((a) => a.deviceId == snap.deviceId);
      for (final a in local.toList()) {
        if (!snap.activeAlarmKeys.contains(a.conditionKey) &&
            !fresh(a.conditionKey)) {
          toEnd.add(a);
        }
      }
      for (final key in snap.activeAlarmKeys) {
        final known = local.any((a) => a.conditionKey == key);
        if (known || fresh(key)) continue;
        final recovered = _recovered(snap, key, now);
        if (recovered != null) active[recovered.alertId] = recovered;
      }
    }
    emit(
      AlarmsState(active: active, ended: state.ended, previous: state.previous),
    );
    _end(toEnd, now);
  }

  Alarm? _recovered(MonitorSnapshot snap, String key, DateTime now) {
    final parts = key.split(':');
    if (parts.length != 2) return null;
    try {
      final parameter = VitalParameter.fromWire(parts[0]);
      final isSensor = parts[1] == 'sensor';
      final operator = isSensor ? null : ThresholdOperator.fromWire(parts[1]);
      return Alarm(
        alertId: 'recovered:${snap.deviceId}:$key',
        deviceId: snap.deviceId,
        patientId: snap.patientId,
        type: isSensor ? AlertType.technical : AlertType.threshold,
        severity: isSensor ? AlertSeverity.warning : AlertSeverity.critical,
        parameter: parameter,
        operator: operator,
        threshold: operator == null
            ? null
            : snap.threshold(parameter, operator)?.value,
        message: isSensor
            ? 'SpO2 probe disconnected'
            : 'Already active when the app connected',
        raisedAt: now,
        origin: AlarmOrigin.recovered,
      );
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> close() async {
    await _sub.cancel();
    return super.close();
  }
}
