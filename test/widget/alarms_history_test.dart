import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:likita_monitor/data/models/alert_message.dart';
import 'package:likita_monitor/data/repositories/monitoring_repository.dart';
import 'package:likita_monitor/domain/entities/alarm.dart';
import 'package:likita_monitor/domain/entities/vital_parameter.dart';
import 'package:likita_monitor/features/alarms/cubit/alarm_sound_cubit.dart';
import 'package:likita_monitor/features/alarms/cubit/alarms_cubit.dart';
import 'package:likita_monitor/features/alarms/pages/alarms_page.dart';
import 'package:likita_monitor/features/alarms/services/alarm_history_recorder.dart';
import 'package:likita_monitor/features/monitoring/cubit/connection_cubit.dart';

import '../fixtures/fakes.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets('alarms saved by an earlier session are readable offline', (
    tester,
  ) async {
    final mqtt = FakeMqttDataSource(); // never connects: offline
    final repo = MonitoringRepository(mqtt: mqtt, statusApi: FakeStatusApi());
    final alerts = StreamController<AlertMessage>();
    final alarms = AlarmsCubit(alerts: alerts.stream);
    final sound = AlarmSoundCubit(alarms: alarms, player: FakeSoundPlayer());
    final connection = ConnectionCubit(repo);
    final storage = FakeAlarmHistoryStorage([
      Alarm(
        alertId: 'old-1',
        deviceId: 'MON-002',
        patientId: 'PAT-0002',
        type: AlertType.threshold,
        severity: AlertSeverity.critical,
        parameter: VitalParameter.spo2,
        operator: ThresholdOperator.lt,
        threshold: 90,
        value: 86,
        message: 'SpO2 below threshold',
        raisedAt: DateTime.utc(2026, 12, 17, 20),
        clearedAt: DateTime.utc(2026, 12, 17, 20, 3),
      ),
    ]);
    await AlarmHistoryRecorder(alarms: alarms, storage: storage).start();

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: alarms),
          BlocProvider.value(value: sound),
          BlocProvider.value(value: connection),
        ],
        child: const MaterialApp(home: AlarmsPage()),
      ),
    );
    await tester.pump();

    expect(find.text('Sessions précédentes · 1'), findsOneWidget);
    expect(find.text('Alarme critique · SpO2 86 % < 90 %'), findsOneWidget);
    expect(find.textContaining('Terminée à'), findsOneWidget);
    // Read-only: an old alarm cannot be acknowledged.
    expect(find.text('Acquitter'), findsNothing);
  });
}
