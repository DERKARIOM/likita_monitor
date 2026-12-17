import 'package:equatable/equatable.dart';

import '../../domain/entities/threshold_rule.dart';
import '../../domain/entities/vital_parameter.dart';
import 'json_reader.dart';

/// One entry of the simulator's `GET /monitors` status endpoint.
///
/// MQTT carries no command acknowledgement and alerts are not retained, so
/// this read-only endpoint is used to (1) confirm that a command changed the
/// monitor's state and (2) recover alarms that were already active before
/// the app connected.
class MonitorSnapshot extends Equatable {
  const MonitorSnapshot({
    required this.deviceId,
    required this.patientId,
    required this.running,
    required this.scenario,
    required this.spo2Enabled,
    required this.temperatureEnabled,
    required this.thresholds,
    required this.activeAlarmKeys,
    required this.sequence,
  });

  factory MonitorSnapshot.fromJson(Object? raw) {
    final json = asJsonObject(raw);
    final enabled = asJsonObject(json['enabled']);
    final thresholds = json['thresholds'];
    final active = json['activeAlarms'];
    if (thresholds is! List || active is! List) {
      throw const FormatException('"thresholds"/"activeAlarms" must be lists');
    }
    return MonitorSnapshot(
      deviceId: readString(json, 'deviceId'),
      patientId: readString(json, 'patientId'),
      running: readBool(json, 'running'),
      scenario: readString(json, 'scenario'),
      spo2Enabled: readBool(enabled, 'spo2'),
      temperatureEnabled: readBool(enabled, 'temperature'),
      thresholds: [
        for (final t in thresholds)
          () {
            final m = asJsonObject(t);
            return ThresholdRule(
              parameter: VitalParameter.fromWire(m['parameter']),
              operator: ThresholdOperator.fromWire(m['operator']),
              value: readDouble(m, 'value'),
            );
          }(),
      ],
      activeAlarmKeys: {for (final k in active) k.toString()},
      sequence: readInt(json, 'sequence'),
    );
  }

  final String deviceId;
  final String patientId;
  final bool running;
  final String scenario;
  final bool spo2Enabled;
  final bool temperatureEnabled;
  final List<ThresholdRule> thresholds;

  /// Keys such as `spo2:lt` or `spo2:sensor`.
  final Set<String> activeAlarmKeys;
  final int sequence;

  ThresholdRule? threshold(VitalParameter p, ThresholdOperator o) {
    for (final t in thresholds) {
      if (t.parameter == p && t.operator == o) return t;
    }
    return null;
  }

  @override
  List<Object?> get props => [
    deviceId,
    patientId,
    running,
    scenario,
    spo2Enabled,
    temperatureEnabled,
    thresholds,
    activeAlarmKeys,
    sequence,
  ];
}
