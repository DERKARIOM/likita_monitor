import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/data/models/monitor_snapshot.dart';
import 'package:likita_monitor/data/repositories/monitoring_repository.dart';
import 'package:likita_monitor/domain/entities/connection_status.dart';
import 'package:likita_monitor/domain/logic/vitals_history.dart';
import 'package:likita_monitor/features/alarms/cubit/alarms_cubit.dart';
import 'package:likita_monitor/features/monitoring/cubit/monitors_cubit.dart';
import 'package:likita_monitor/features/monitoring/simulator_sync.dart';
import 'package:likita_monitor/features/patient_detail/cubit/commands_cubit.dart';
import 'package:likita_monitor/features/patient_detail/widgets/command_panels.dart';

import '../fixtures/fakes.dart';
import '../fixtures/messages.dart';

void main() {
  testWidgets(
    'a threshold can be typed on the keyboard and is sent as set-threshold',
    (tester) async {
      final mqtt = FakeMqttDataSource()..emitStatus(ConnectionStatus.connected);
      final repo = MonitoringRepository(mqtt: mqtt, statusApi: FakeStatusApi());
      final sync = SimulatorSync(
        repository: repo,
        monitors: MonitorsCubit(
          vitals: repo.vitals,
          history: VitalsHistoryStore(),
        ),
        alarms: AlarmsCubit(alerts: repo.alerts),
      );
      final commands = CommandsCubit(
        deviceId: 'MON-002',
        repository: repo,
        sync: sync,
        checkDelays: const [],
      );
      final snapshot = MonitorSnapshot.fromJson(
        jsonDecode(snapshotJson) as Map<String, Object?>,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocProvider.value(
              value: commands,
              child: ThresholdsEditor(snapshot: snapshot),
            ),
          ),
        ),
      );

      // Default "temperature < 35" rule: tap its value to type a new one.
      await tester.tap(find.text('35,0 °C').last);
      await tester.pumpAndSettle();

      // Out-of-range input is refused with a French message.
      await tester.enterText(find.byType(TextField), '10');
      await tester.tap(find.text('Valider'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Entrez une valeur entre'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '30');
      await tester.tap(find.text('Valider'));
      await tester.pumpAndSettle();
      expect(find.text('30,0 °C'), findsOneWidget);

      await tester.tap(find.text('Appliquer'));
      await tester.pumpAndSettle();

      final (topic, payload) = mqtt.published.single;
      expect(topic, 'monitors/MON-002/commands');
      expect(jsonDecode(payload), {
        'command': 'set-threshold',
        'parameter': 'temperature',
        'operator': 'lt',
        'value': 30,
      });

      // Stops the 15 s refresh timer (cancelled synchronously).
      unawaited(sync.dispose());
    },
  );
}
