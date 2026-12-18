import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/data/models/alert_message.dart';
import 'package:likita_monitor/data/models/monitor_snapshot.dart';
import 'package:likita_monitor/features/alarms/cubit/alarms_cubit.dart';
import 'package:likita_monitor/features/alarms/services/background_alarm_notifications.dart';

import '../fixtures/fakes.dart';
import '../fixtures/messages.dart';

AlertMessage alert(String json) => AlertMessage.fromJson(jsonDecode(json));

void main() {
  late StreamController<AlertMessage> alerts;
  late AlarmsCubit cubit;
  late FakeAlarmNotifier notifier;
  late BackgroundAlarmNotifications notifications;

  setUp(() {
    alerts = StreamController<AlertMessage>(sync: true);
    cubit = AlarmsCubit(alerts: alerts.stream);
    notifier = FakeAlarmNotifier();
    notifications = BackgroundAlarmNotifications(
      alarms: cubit,
      notifier: notifier,
      initialState: AppLifecycleState.resumed,
    );
  });

  tearDown(() async {
    await notifications.dispose();
    await cubit.close();
    await alerts.close();
  });

  // Bloc delivers state changes asynchronously.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('no notification while the app is in the foreground', () async {
    alerts.add(alert(alertRaisedJson));
    await settle();
    expect(notifier.shown, isEmpty);
  });

  test('an alarm starting in the background is notified once', () async {
    notifications.onLifecycleChanged(AppLifecycleState.paused);
    alerts
      ..add(alert(alertRaisedJson))
      ..add(alert(alertRaisedJson)); // QoS 1 redelivery
    await settle();
    expect(
      notifier.shown.single.alertId,
      '2989915f-fe91-406b-ae92-6ad8cc952b6c',
    );
  });

  test('the notification is removed when the alarm clears', () async {
    notifications.onLifecycleChanged(AppLifecycleState.paused);
    alerts.add(alert(alertRaisedJson));
    await settle();
    alerts.add(alert(alertClearedJson));
    await settle();
    expect(notifier.cancelled.single.alertId, notifier.shown.single.alertId);
  });

  test('returning to the app removes the notifications', () async {
    notifications.onLifecycleChanged(AppLifecycleState.paused);
    alerts.add(alert(alertRaisedJson));
    await settle();
    notifications.onLifecycleChanged(AppLifecycleState.resumed);
    expect(notifier.cancelAllCalls, 1);
  });

  test('an alarm already active before going to the background is not '
      'notified again', () async {
    alerts.add(alert(alertRaisedJson));
    await settle();
    notifications.onLifecycleChanged(AppLifecycleState.paused);
    alerts.add(alert(technicalRaisedJson)); // a new one, on MON-004
    await settle();
    expect(notifier.shown.map((a) => a.deviceId), ['MON-004']);
  });

  test(
    'a recovered alarm replaced by the live one is not notified twice',
    () async {
      notifications.onLifecycleChanged(AppLifecycleState.paused);
      // Found active via GET /monitors (e.g. after a reconnection)...
      final snap = MonitorSnapshot.fromJson(
        jsonDecode(snapshotJson) as Map<String, Object?>,
      );
      cubit.reconcile([snap], DateTime.utc(2000));
      await settle();
      final first = notifier.shown.length;
      expect(first, greaterThan(0));
      // ...then the live `raised` for the same condition arrives.
      alerts.add(alert(alertRaisedJson));
      await settle();
      expect(notifier.shown, hasLength(first));
    },
  );
}
