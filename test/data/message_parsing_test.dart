import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/data/models/alert_message.dart';
import 'package:likita_monitor/data/models/monitor_snapshot.dart';
import 'package:likita_monitor/data/models/vitals_message.dart';
import 'package:likita_monitor/domain/entities/vital_parameter.dart';

import '../fixtures/messages.dart';

void main() {
  group('VitalsMessage', () {
    test('parses a real simulator message', () {
      final m = VitalsMessage.fromJson(jsonDecode(vitalsJson));
      expect(m.deviceId, 'MON-001');
      expect(m.patientId, 'PAT-0001');
      expect(m.sequence, 6735);
      expect(m.timestamp, DateTime.utc(2026, 12, 17, 21, 47, 57, 141));
      expect(m.scenario, 'normal');
      expect(m.spo2, const Measurement(value: 97, unit: '%'));
      expect(m.temperature, const Measurement(value: 36.8, unit: '°C'));
    });

    test('keeps a null measurement as null, never 0', () {
      final m = VitalsMessage.fromJson(jsonDecode(vitalsProbeOffJson));
      expect(m.spo2, isNull);
      expect(m.temperature?.value, 37.1);
    });

    test('rejects a message without the measurement fields', () {
      final json = jsonDecode(vitalsJson) as Map<String, Object?>
        ..remove('spo2');
      expect(() => VitalsMessage.fromJson(json), throwsFormatException);
    });

    test('rejects wrong types', () {
      final json = jsonDecode(vitalsJson) as Map<String, Object?>
        ..['sequence'] = '12';
      expect(() => VitalsMessage.fromJson(json), throwsFormatException);
    });
  });

  group('AlertMessage', () {
    test('parses a threshold alert', () {
      final a = AlertMessage.fromJson(jsonDecode(alertRaisedJson));
      expect(a.alertId, '2989915f-fe91-406b-ae92-6ad8cc952b6c');
      expect(a.type, AlertType.threshold);
      expect(a.state, AlertState.raised);
      expect(a.severity, AlertSeverity.critical);
      expect(a.parameter, VitalParameter.spo2);
      expect(a.operator, ThresholdOperator.lt);
      expect(a.threshold, 90);
      expect(a.value, 89);
    });

    test('parses a technical alert without operator/threshold', () {
      final a = AlertMessage.fromJson(jsonDecode(technicalRaisedJson));
      expect(a.type, AlertType.technical);
      expect(a.severity, AlertSeverity.warning);
      expect(a.operator, isNull);
      expect(a.threshold, isNull);
      expect(a.value, isNull);
    });

    test('rejects an unknown state', () {
      final json = jsonDecode(alertRaisedJson) as Map<String, Object?>
        ..['state'] = 'acknowledged';
      expect(() => AlertMessage.fromJson(json), throwsFormatException);
    });
  });

  test('MonitorSnapshot parses GET /monitors entries', () {
    final s = MonitorSnapshot.fromJson(jsonDecode(snapshotJson));
    expect(s.running, isTrue);
    expect(s.thresholds, hasLength(3));
    expect(
      s.threshold(VitalParameter.temperature, ThresholdOperator.gt)?.value,
      38.5,
    );
    expect(s.activeAlarmKeys, {'spo2:lt'});
  });
}
