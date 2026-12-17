import 'package:equatable/equatable.dart';

import 'threshold_rule.dart';
import 'vital_parameter.dart';

/// Where an alarm came from.
enum AlarmOrigin {
  /// Received as a `raised` message on `monitors/{id}/alerts`.
  live,

  /// Was already active in the simulator when we (re)connected, so no
  /// `raised` message was ever received. Rebuilt from `GET /monitors`.
  recovered,
}

/// Local acknowledgement by a caregiver. The simulator has no notion of
/// acknowledgement, so this lives only in the app.
class Acknowledgement extends Equatable {
  const Acknowledgement({required this.at, required this.reason, this.comment});
  final DateTime at;
  final String reason;
  final String? comment;

  @override
  List<Object?> get props => [at, reason, comment];
}

/// An alarm episode, from `raised` to `cleared`.
class Alarm extends Equatable {
  const Alarm({
    required this.alertId,
    required this.deviceId,
    required this.patientId,
    required this.type,
    required this.severity,
    required this.parameter,
    required this.raisedAt,
    required this.message,
    this.operator,
    this.threshold,
    this.value,
    this.clearedAt,
    this.acknowledgement,
    this.origin = AlarmOrigin.live,
  });

  final String alertId;
  final String deviceId;
  final String patientId;
  final AlertType type;
  final AlertSeverity severity;
  final VitalParameter parameter;
  final ThresholdOperator? operator;
  final double? threshold;

  /// Value at the time the alarm was raised (null for technical alarms).
  final double? value;
  final String message;
  final DateTime raisedAt;
  final DateTime? clearedAt;
  final Acknowledgement? acknowledgement;
  final AlarmOrigin origin;

  bool get isActive => clearedAt == null;
  bool get isAcknowledged => acknowledgement != null;
  bool get isCritical => severity == AlertSeverity.critical;
  bool get isTechnical => type == AlertType.technical;

  /// Identifies "the same condition" on a device independently of alertId,
  /// using the simulator's own keys (`spo2:lt`, `spo2:sensor`...).
  String get conditionKey => conditionKeyOf(type, parameter, operator);

  static String conditionKeyOf(
    AlertType type,
    VitalParameter parameter,
    ThresholdOperator? operator,
  ) {
    if (type == AlertType.technical || operator == null) {
      return '${parameter.wire}:sensor';
    }
    return ThresholdRule.keyOf(parameter, operator);
  }

  Alarm copyWith({
    String? alertId,
    DateTime? clearedAt,
    Acknowledgement? acknowledgement,
  }) => Alarm(
    alertId: alertId ?? this.alertId,
    deviceId: deviceId,
    patientId: patientId,
    type: type,
    severity: severity,
    parameter: parameter,
    operator: operator,
    threshold: threshold,
    value: value,
    message: message,
    raisedAt: raisedAt,
    clearedAt: clearedAt ?? this.clearedAt,
    acknowledgement: acknowledgement ?? this.acknowledgement,
    origin: origin,
  );

  @override
  List<Object?> get props => [
    alertId,
    deviceId,
    type,
    severity,
    parameter,
    operator,
    threshold,
    value,
    message,
    raisedAt,
    clearedAt,
    acknowledgement,
    origin,
  ];
}
