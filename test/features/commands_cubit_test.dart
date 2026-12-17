import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/data/models/monitor_snapshot.dart';
import 'package:likita_monitor/data/repositories/monitoring_repository.dart';
import 'package:likita_monitor/domain/entities/monitor_command.dart';
import 'package:likita_monitor/domain/logic/vitals_history.dart';
import 'package:likita_monitor/features/alarms/cubit/alarms_cubit.dart';
import 'package:likita_monitor/features/monitoring/cubit/monitors_cubit.dart';
import 'package:likita_monitor/features/monitoring/simulator_sync.dart';
import 'package:likita_monitor/features/patient_detail/cubit/commands_cubit.dart';

import 'package:likita_monitor/domain/entities/connection_status.dart';

import '../fixtures/fakes.dart';
import '../fixtures/messages.dart';

MonitorSnapshot snap({bool running = true}) => MonitorSnapshot.fromJson(
  (jsonDecode(snapshotJson) as Map<String, Object?>)..['running'] = running,
);

void main() {
  late FakeMqttDataSource mqtt;
  late FakeStatusApi api;
  late CommandsCubit cubit;

  setUp(() {
    mqtt = FakeMqttDataSource();
    api = FakeStatusApi();
    final repo = MonitoringRepository(mqtt: mqtt, statusApi: api);
    final sync = SimulatorSync(
      repository: repo,
      monitors: MonitorsCubit(
        vitals: repo.vitals,
        history: VitalsHistoryStore(),
      ),
      alarms: AlarmsCubit(alerts: repo.alerts),
    );
    cubit = CommandsCubit(
      deviceId: 'MON-002',
      repository: repo,
      sync: sync,
      checkDelays: const [Duration.zero, Duration.zero],
    );
  });

  test('fails explicitly when not connected', () async {
    await cubit.send(const StopCommand());
    expect(cubit.state.records.single.status, CommandStatus.failed);
  });

  test('is confirmed only when the simulator shows the new state', () async {
    mqtt.emitStatus(ConnectionStatus.connected);
    api.snapshots = [snap(running: false)];
    await cubit.send(const StopCommand());
    expect(cubit.state.records.single.status, CommandStatus.confirmed);
  });

  test('stays "not confirmed" when the state did not change', () async {
    mqtt.emitStatus(ConnectionStatus.connected);
    api.snapshots = [snap(running: true)];
    await cubit.send(const StopCommand());
    expect(cubit.state.records.single.status, CommandStatus.notConfirmed);
  });

  test('is "unverifiable" when the status endpoint is unreachable', () async {
    mqtt.emitStatus(ConnectionStatus.connected);
    await cubit.send(const StartCommand());
    expect(cubit.state.records.single.status, CommandStatus.unverifiable);
  });
}
