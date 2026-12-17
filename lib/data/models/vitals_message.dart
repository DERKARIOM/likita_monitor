import 'package:equatable/equatable.dart';

import 'json_reader.dart';

/// `{ "value": 97, "unit": "%" }`
class Measurement extends Equatable {
  const Measurement({required this.value, required this.unit});

  factory Measurement.fromJson(Object? raw) {
    final json = asJsonObject(raw);
    return Measurement(
      value: readDouble(json, 'value'),
      unit: readString(json, 'unit'),
    );
  }

  final double value;
  final String unit;

  @override
  List<Object?> get props => [value, unit];
}

/// Message published every 200 ms on `monitors/{deviceId}/vitals`.
///
/// `spo2` or `temperature` is null when the parameter is disabled or the
/// probe is disconnected. A null value means "no measurement", never 0.
class VitalsMessage extends Equatable {
  const VitalsMessage({
    required this.deviceId,
    required this.patientId,
    required this.sequence,
    required this.timestamp,
    required this.scenario,
    required this.spo2,
    required this.temperature,
  });

  factory VitalsMessage.fromJson(Object? raw) {
    final json = asJsonObject(raw);
    return VitalsMessage(
      deviceId: readString(json, 'deviceId'),
      patientId: readString(json, 'patientId'),
      sequence: readInt(json, 'sequence'),
      timestamp: readTimestamp(json, 'timestamp'),
      // Kept as a string: it is display-only here and a new simulator
      // scenario must not make every vitals message invalid.
      scenario: readString(json, 'scenario'),
      spo2: _measurement(json, 'spo2'),
      temperature: _measurement(json, 'temperature'),
    );
  }

  static Measurement? _measurement(Map<String, Object?> json, String key) {
    if (!json.containsKey(key)) {
      throw FormatException('"$key" is missing');
    }
    final v = json[key];
    return v == null ? null : Measurement.fromJson(v);
  }

  final String deviceId;
  final String patientId;
  final int sequence;
  final DateTime timestamp;
  final String scenario;
  final Measurement? spo2;
  final Measurement? temperature;

  @override
  List<Object?> get props => [
    deviceId,
    patientId,
    sequence,
    timestamp,
    scenario,
    spo2,
    temperature,
  ];
}
