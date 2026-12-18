import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/app.dart';
import 'package:likita_monitor/data/repositories/monitoring_repository.dart';
import 'package:likita_monitor/domain/logic/alarm_sound_policy.dart';

import '../fixtures/fakes.dart';
import '../fixtures/messages.dart';

const _desaturatingVitals = '''
{"deviceId":"MON-002","patientId":"PAT-0002","sequence":42,
 "timestamp":"2026-12-17T21:52:25.351Z","scenario":"desaturation",
 "spo2":{"value":86,"unit":"%"},"temperature":{"value":36.9,"unit":"°C"}}
''';

/// Bloc streams deliver asynchronously: one pump flushes the events, the
/// second renders the rebuilt widgets.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets(
    'a critical alarm is shown with a text label in the list, plays the '
    'critical sound, and can be muted for 2 minutes',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);

      final mqtt = FakeMqttDataSource();
      final player = FakeSoundPlayer();
      final repo = MonitoringRepository(mqtt: mqtt, statusApi: FakeStatusApi());

      await tester.pumpWidget(
        LikitaMonitorApp(
          repository: repo,
          soundPlayer: player,
          historyStorage: FakeAlarmHistoryStorage(),
          notifier: FakeAlarmNotifier(),
        ),
      );
      await settle(tester);

      // Live data arrives for two monitors.
      mqtt.receive('monitors/MON-001/vitals', vitalsJson);
      mqtt.receive('monitors/MON-002/vitals', _desaturatingVitals);
      await settle(tester);

      expect(find.text('Patient PAT-0001'), findsOneWidget);
      expect(find.text('Patient PAT-0002'), findsOneWidget);
      expect(find.text('86'), findsOneWidget);
      expect(find.text('Son actif · aucune alarme sonore'), findsOneWidget);

      // The simulator raises a critical alarm on MON-002.
      mqtt.receive('monitors/MON-002/alerts', alertRaisedJson);
      await settle(tester);

      // Visible by text, not only by color.
      expect(find.text('Alarme'), findsOneWidget);
      expect(find.text('SpO2 89 % < 90 %'), findsOneWidget);
      expect(find.text('Son actif · alarme critique'), findsOneWidget);
      expect(player.current, AlarmSound.critical);

      // Patients in alarm come first in the list.
      final alarmCardY = tester.getTopLeft(find.text('Patient PAT-0002')).dy;
      final stableCardY = tester.getTopLeft(find.text('Patient PAT-0001')).dy;
      expect(alarmCardY, lessThan(stableCardY));

      // Mute: sound stops, alarm stays on screen, countdown is visible.
      await tester.tap(find.text('Couper le son 2 min'));
      await settle(tester);
      expect(player.current, AlarmSound.none);
      expect(
        find.textContaining('Son coupé · reprise dans 2:00'),
        findsOneWidget,
      );
      expect(find.text('Alarme'), findsOneWidget);

      // The end of the alarm removes it.
      mqtt.receive('monitors/MON-002/alerts', alertClearedJson);
      await settle(tester);
      expect(find.text('Alarme'), findsNothing);

      // Dispose the tree so every timer is cancelled.
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
