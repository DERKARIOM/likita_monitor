import 'package:equatable/equatable.dart';

import '../../domain/entities/vital_parameter.dart';
import 'json_reader.dart';

/// Message published on `monitors/{deviceId}/alerts`.
///
/// The same `alertId` is used for the `raised` and the `cleared` event of
/// one episode, which is how the app pairs them.
class AlertMessage extends Equatable {
  const AlertMessage({
    required this.alertId,
    required this.deviceId,
    required this.patientId,
    required this.timestamp,
    required this.type,
    required this.state,
    required this.severity,
    required this.parameter,
    required this.message,
    this.operator,
    this.threshold,
    this.value,
  });

  factory AlertMessage.fromJson(Object? raw) {
    final json = asJsonObject(raw);
    final operatorRaw = json['operator'];
    return AlertMessage(
      alertId: readString(json, 'alertId'),
      deviceId: readString(json, 'deviceId'),
      patientId: readString(json, 'patientId'),
      timestamp: readTimestamp(json, 'timestamp'),
      type: AlertType.fromWire(json['type']),
      state: AlertState.fromWire(json['state']),
      severity: AlertSeverity.fromWire(json['severity']),
      parameter: VitalParameter.fromWire(json['parameter']),
      operator: operatorRaw == null
          ? null
          : ThresholdOperator.fromWire(operatorRaw),
      threshold: readNullableDouble(json, 'threshold'),
      value: readNullableDouble(json, 'value'),
      message: json['message'] is String ? json['message']! as String : '',
    );
  }

  final String alertId;
  final String deviceId;
  final String patientId;
  final DateTime timestamp;
  final AlertType type;
  final AlertState state;
  final AlertSeverity severity;
  final VitalParameter parameter;
  final ThresholdOperator? operator;
  final double? threshold;
  final double? value;
  final String message;

  @override
  List<Object?> get props => [
    alertId,
    deviceId,
    patientId,
    timestamp,
    type,
    state,
    severity,
    parameter,
    operator,
    threshold,
    value,
    message,
  ];
}
