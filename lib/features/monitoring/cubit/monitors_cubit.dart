import 'dart:async';

import 'package:clock/clock.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/monitor_snapshot.dart';
import '../../../data/models/vitals_message.dart';
import '../../../domain/logic/sequence_tracker.dart';
import '../../../domain/logic/vitals_history.dart';

/// Live view of one monitor.
class MonitorView extends Equatable {
  const MonitorView({
    required this.deviceId,
    required this.patientId,
    this.spo2,
    this.temperature,
    this.sequence,
    this.deviceTimestamp,
    this.receivedAt,
    this.missedMessages = 0,
    this.scenario,
    this.snapshot,
  });

  final String deviceId;
  final String patientId;

  /// Last SpO2 in %, null when not measured (probe off or disabled).
  final double? spo2;

  /// Last temperature in °C, null when not measured.
  final double? temperature;
  final int? sequence;

  /// Timestamp written by the monitor in the message.
  final DateTime? deviceTimestamp;

  /// Local time at which the last message arrived (used for staleness, so a
  /// clock offset between phone and simulator does not matter).
  final DateTime? receivedAt;
  final int missedMessages;
  final String? scenario;

  /// Last confirmed state from the simulator status endpoint, if any.
  final MonitorSnapshot? snapshot;

  bool get hasData => receivedAt != null;

  /// False only when the simulator confirmed the monitor is stopped.
  bool get isRunning => snapshot?.running ?? true;

  MonitorView copyWith({
    String? patientId,
    double? Function()? spo2,
    double? Function()? temperature,
    int? sequence,
    DateTime? deviceTimestamp,
    DateTime? receivedAt,
    int? missedMessages,
    String? scenario,
    MonitorSnapshot? snapshot,
  }) => MonitorView(
    deviceId: deviceId,
    patientId: patientId ?? this.patientId,
    spo2: spo2 != null ? spo2() : this.spo2,
    temperature: temperature != null ? temperature() : this.temperature,
    sequence: sequence ?? this.sequence,
    deviceTimestamp: deviceTimestamp ?? this.deviceTimestamp,
    receivedAt: receivedAt ?? this.receivedAt,
    missedMessages: missedMessages ?? this.missedMessages,
    scenario: scenario ?? this.scenario,
    snapshot: snapshot ?? this.snapshot,
  );

  @override
  List<Object?> get props => [
    deviceId,
    patientId,
    spo2,
    temperature,
    sequence,
    deviceTimestamp,
    receivedAt,
    missedMessages,
    scenario,
    snapshot,
  ];
}

class MonitorsState extends Equatable {
  const MonitorsState({this.monitors = const {}, this.ids = const []});

  final Map<String, MonitorView> monitors;

  /// Device ids in stable alphabetical order. Only changes when a monitor
  /// appears, so the list itself is not rebuilt on every measurement.
  final List<String> ids;

  int get totalMissed =>
      monitors.values.fold(0, (sum, m) => sum + m.missedMessages);

  @override
  List<Object?> get props => [monitors, ids];
}

/// Holds the latest values of every monitor and feeds the history.
///
/// Each vitals message replaces a single [MonitorView]; widgets use
/// `BlocSelector` on their own device id so only that card rebuilds.
class MonitorsCubit extends Cubit<MonitorsState> {
  MonitorsCubit({
    required Stream<VitalsMessage> vitals,
    required this.history,
  }) : super(const MonitorsState()) {
    _sub = vitals.listen(onVitals);
  }

  final VitalsHistoryStore history;
  late final StreamSubscription<VitalsMessage> _sub;
  final _trackers = <String, SequenceTracker>{};

  void onVitals(VitalsMessage msg) {
    final tracker = _trackers.putIfAbsent(msg.deviceId, SequenceTracker.new);
    if (tracker.record(msg.sequence) == SequenceEvent.duplicate) return;

    history
        .of(msg.deviceId)
        .add(msg.timestamp, msg.spo2?.value, msg.temperature?.value);

    final previous =
        state.monitors[msg.deviceId] ??
        MonitorView(deviceId: msg.deviceId, patientId: msg.patientId);
    final updated = previous.copyWith(
      patientId: msg.patientId,
      spo2: () => msg.spo2?.value,
      temperature: () => msg.temperature?.value,
      sequence: msg.sequence,
      deviceTimestamp: msg.timestamp,
      receivedAt: clock.now(),
      missedMessages: tracker.missedCount,
      scenario: msg.scenario,
    );
    _emitMonitor(updated);
  }

  /// Applies the simulator's confirmed state (running, thresholds...).
  void applySnapshots(List<MonitorSnapshot> snapshots) {
    var monitors = state.monitors;
    for (final s in snapshots) {
      final previous =
          monitors[s.deviceId] ??
          MonitorView(deviceId: s.deviceId, patientId: s.patientId);
      monitors = {...monitors, s.deviceId: previous.copyWith(snapshot: s)};
    }
    _emitAll(monitors);
  }

  void _emitMonitor(MonitorView view) =>
      _emitAll({...state.monitors, view.deviceId: view});

  void _emitAll(Map<String, MonitorView> monitors) {
    final ids = monitors.length == state.ids.length
        ? state.ids
        : (monitors.keys.toList()..sort());
    emit(MonitorsState(monitors: monitors, ids: ids));
  }

  @override
  Future<void> close() async {
    await _sub.cancel();
    return super.close();
  }
}
