import '../../domain/entities/alarm.dart';
import '../../domain/entities/vital_parameter.dart';
import 'json_reader.dart';

/// Local storage format of an [Alarm] (app-owned, not a simulator format).
///
/// Enums use their simulator wire values; dates are ISO-8601 UTC.
abstract final class AlarmJson {
  /// Bump when the shape changes; older payloads are then ignored.
  static const version = 1;

  static Map<String, Object?> encode(Alarm a) => {
    'alertId': a.alertId,
    'deviceId': a.deviceId,
    'patientId': a.patientId,
    'type': a.type.wire,
    'severity': a.severity.wire,
    'parameter': a.parameter.wire,
    'operator': a.operator?.wire,
    'threshold': a.threshold,
    'value': a.value,
    'message': a.message,
    'raisedAt': a.raisedAt.toUtc().toIso8601String(),
    'clearedAt': a.clearedAt?.toUtc().toIso8601String(),
    'origin': a.origin.name,
    if (a.acknowledgement case final ack?)
      'acknowledgement': {
        'at': ack.at.toUtc().toIso8601String(),
        'reason': ack.reason,
        'comment': ack.comment,
      },
  };

  /// Throws [FormatException] on any invalid field.
  static Alarm decode(Object? raw) {
    final json = asJsonObject(raw);
    final op = json['operator'];
    final ackRaw = json['acknowledgement'];
    Acknowledgement? ack;
    if (ackRaw != null) {
      final a = asJsonObject(ackRaw);
      final comment = a['comment'];
      ack = Acknowledgement(
        at: readTimestamp(a, 'at'),
        reason: readString(a, 'reason'),
        comment: comment is String ? comment : null,
      );
    }
    final message = json['message'];
    return Alarm(
      alertId: readString(json, 'alertId'),
      deviceId: readString(json, 'deviceId'),
      patientId: readString(json, 'patientId'),
      type: AlertType.fromWire(json['type']),
      severity: AlertSeverity.fromWire(json['severity']),
      parameter: VitalParameter.fromWire(json['parameter']),
      operator: op == null ? null : ThresholdOperator.fromWire(op),
      threshold: readNullableDouble(json, 'threshold'),
      value: readNullableDouble(json, 'value'),
      message: message is String ? message : '',
      raisedAt: readTimestamp(json, 'raisedAt'),
      clearedAt: json['clearedAt'] == null
          ? null
          : readTimestamp(json, 'clearedAt'),
      acknowledgement: ack,
      origin: AlarmOrigin.values.firstWhere(
        (o) => o.name == json['origin'],
        orElse: () => throw const FormatException('"origin" is invalid'),
      ),
    );
  }
}
