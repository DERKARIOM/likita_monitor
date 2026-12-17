import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/data/models/alert_message.dart';
import 'package:likita_monitor/data/models/vitals_message.dart';
import 'package:likita_monitor/data/repositories/monitoring_repository.dart';
import 'package:likita_monitor/domain/entities/monitor_command.dart';
import 'package:likita_monitor/domain/entities/threshold_rule.dart';
import 'package:likita_monitor/domain/entities/vital_parameter.dart';

import '../fixtures/fakes.dart';
import '../fixtures/messages.dart';

void main() {
  late FakeMqttDataSource mqtt;
  late MonitoringRepository repo;
  late List<VitalsMessage> vitals;
  late List<AlertMessage> alerts;

  setUp(() {
    mqtt = FakeMqttDataSource();
    repo = MonitoringRepository(mqtt: mqtt, statusApi: FakeStatusApi());
    vitals = [];
    alerts = [];
    repo.vitals.listen(vitals.add);
    repo.alerts.listen(alerts.add);
  });

  test('routes messages by topic', () {
    mqtt.receive('monitors/MON-001/vitals', vitalsJson);
    mqtt.receive('monitors/MON-002/alerts', alertRaisedJson);
    expect(vitals.single.deviceId, 'MON-001');
    expect(alerts.single.state, AlertState.raised);
  });

  test('drops invalid JSON without throwing and counts it', () {
    mqtt.receive('monitors/MON-001/vitals', '{not json');
    mqtt.receive('monitors/MON-001/vitals', '[]');
    mqtt.receive('monitors/MON-001/vitals', vitalsJson);
    expect(vitals, hasLength(1));
    expect(repo.invalidMessageCount, 2);
  });

  test('rejects a payload whose deviceId does not match the topic', () {
    mqtt.receive('monitors/MON-009/vitals', vitalsJson);
    expect(vitals, isEmpty);
    expect(repo.invalidMessageCount, 1);
  });

  test(
    'publishes commands on the monitor topic with the exact payload',
    () async {
      await repo.connect();
      final result = repo.sendCommand(
        'MON-001',
        const SetThresholdCommand(
          ThresholdRule(
            parameter: VitalParameter.temperature,
            operator: ThresholdOperator.lt,
            value: 30,
          ),
        ),
      );
      expect(result, PublishResult.published);
      final (topic, payload) = mqtt.published.single;
      expect(topic, 'monitors/MON-001/commands');
      expect(jsonDecode(payload), {
        'command': 'set-threshold',
        'parameter': 'temperature',
        'operator': 'lt',
        'value': 30,
      });
    },
  );

  test('reports notConnected instead of pretending to send', () {
    expect(
      repo.sendCommand('MON-001', const StopCommand()),
      PublishResult.notConnected,
    );
    expect(mqtt.published, isEmpty);
  });

  test('set-parameters only sends the fields that change', () {
    expect(const SetParametersCommand(spo2: false).toJson(), {
      'command': 'set-parameters',
      'spo2': false,
    });
  });
}
