import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/data/models/alert_message.dart';
import 'package:likita_monitor/data/models/monitor_snapshot.dart';
import 'package:likita_monitor/domain/entities/alarm.dart';
import 'package:likita_monitor/features/alarms/cubit/alarms_cubit.dart';

import '../fixtures/messages.dart';

AlertMessage alert(String json) => AlertMessage.fromJson(jsonDecode(json));

void main() {
  late StreamController<AlertMessage> alerts;
  late AlarmsCubit cubit;

  setUp(() {
    alerts = StreamController<AlertMessage>(sync: true);
    cubit = AlarmsCubit(alerts: alerts.stream);
  });

  tearDown(() async {
    await cubit.close();
    await alerts.close();
  });

  test('raised activates an alarm', () {
    alerts.add(alert(alertRaisedJson));
    final a = cubit.state.active.values.single;
    expect(a.alertId, '2989915f-fe91-406b-ae92-6ad8cc952b6c');
    expect(a.isActive, isTrue);
    expect(a.isCritical, isTrue);
    expect(cubit.state.criticalCount, 1);
  });

  test('a duplicate raised (QoS 1 redelivery) is ignored', () {
    alerts
      ..add(alert(alertRaisedJson))
      ..add(alert(alertRaisedJson));
    expect(cubit.state.active, hasLength(1));
  });

  test('cleared resolves the same alarm by alertId, without creating one', () {
    alerts.add(alert(alertRaisedJson));
    alerts.add(alert(alertClearedJson));
    expect(cubit.state.active, isEmpty);
    final ended = cubit.state.ended.single;
    expect(ended.alertId, '2989915f-fe91-406b-ae92-6ad8cc952b6c');
    expect(ended.clearedAt, DateTime.utc(2026, 12, 17, 21, 55, 10));
  });

  test('a cleared for an unknown alarm is ignored', () {
    alerts.add(alert(alertClearedJson));
    expect(cubit.state.active, isEmpty);
    expect(cubit.state.ended, isEmpty);
  });

  test('acknowledging keeps the alarm active', () {
    alerts.add(alert(alertRaisedJson));
    final id = cubit.state.active.keys.single;
    cubit.acknowledge(id, reason: 'Patiente examinée', comment: '  ');
    final a = cubit.state.active[id]!;
    expect(a.isActive, isTrue);
    expect(a.isAcknowledged, isTrue);
    expect(a.acknowledgement!.comment, isNull);
  });

  group('reconcile with GET /monitors', () {
    final snapshot = MonitorSnapshot.fromJson(jsonDecode(snapshotJson));

    test('recovers an alarm raised before the app connected', () {
      cubit.reconcile([snapshot], DateTime.now());
      final a = cubit.state.active.values.single;
      expect(a.origin, AlarmOrigin.recovered);
      expect(a.conditionKey, 'spo2:lt');
      expect(a.threshold, 90);
    });

    test('the live raised replaces the recovered alarm', () {
      cubit.reconcile([snapshot], DateTime.now());
      alerts.add(alert(alertRaisedJson));
      expect(cubit.state.active.values.single.origin, AlarmOrigin.live);
    });

    test('a cleared matches a recovered alarm by condition', () {
      cubit.reconcile([snapshot], DateTime.now());
      alerts.add(alert(alertClearedJson));
      expect(cubit.state.active, isEmpty);
    });

    test('ends local alarms no longer active in the simulator', () {
      final before = DateTime.now();
      alerts.add(alert(alertRaisedJson));
      final cleared = MonitorSnapshot.fromJson(
        (jsonDecode(snapshotJson) as Map<String, Object?>)
          ..['activeAlarms'] = [],
      );
      // The raise happened after the fetch started: keep it (fresher).
      cubit.reconcile([cleared], before);
      expect(cubit.state.active, hasLength(1));
      // A fetch started later shows it is gone: end it.
      cubit.reconcile([
        cleared,
      ], DateTime.now().add(const Duration(seconds: 1)));
      expect(cubit.state.active, isEmpty);
      expect(cubit.state.ended, hasLength(1));
    });
  });
}
