import 'dart:async';

import 'package:clock/clock.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/monitor_snapshot.dart';
import '../../../data/repositories/monitoring_repository.dart';
import '../../../domain/entities/monitor_command.dart';
import '../../monitoring/simulator_sync.dart';

/// Lifecycle of a command. "Sent" and "confirmed" are deliberately distinct:
/// MQTT has no application-level acknowledgement, so success is only claimed
/// once the simulator's status endpoint shows the expected state.
enum CommandStatus {
  /// Handed to the MQTT client, waiting to check the effect.
  sent,

  /// The simulator state reflects the command.
  confirmed,

  /// Sent, but the expected state was not observed in time.
  notConfirmed,

  /// Sent, but the status endpoint could not be reached to check it.
  unverifiable,

  /// Not sent: no broker connection.
  failed,
}

class CommandRecord extends Equatable {
  const CommandRecord({
    required this.id,
    required this.command,
    required this.sentAt,
    required this.status,
  });

  final int id;
  final MonitorCommand command;
  final DateTime sentAt;
  final CommandStatus status;

  bool get isPending => status == CommandStatus.sent;

  CommandRecord withStatus(CommandStatus s) =>
      CommandRecord(id: id, command: command, sentAt: sentAt, status: s);

  @override
  List<Object?> get props => [id, command, sentAt, status];
}

class CommandsState extends Equatable {
  const CommandsState({this.records = const []});

  /// Most recent first.
  final List<CommandRecord> records;

  bool get hasPending => records.any((r) => r.isPending);

  @override
  List<Object?> get props => [records];
}

/// Sends commands for one monitor and tracks their confirmation.
class CommandsCubit extends Cubit<CommandsState> {
  CommandsCubit({
    required this.deviceId,
    required this._repository,
    required this._sync,
    this.checkDelays = const [
      Duration(milliseconds: 400),
      Duration(seconds: 1),
      Duration(seconds: 2),
    ],
  }) : super(const CommandsState());

  final String deviceId;
  final MonitoringRepository _repository;
  final SimulatorSync _sync;

  /// Delays between successive checks of the simulator state.
  final List<Duration> checkDelays;
  int _nextId = 0;

  Future<void> send(MonitorCommand command) async {
    final id = _nextId++;
    final result = _repository.sendCommand(deviceId, command);
    final record = CommandRecord(
      id: id,
      command: command,
      sentAt: clock.now(),
      status: result == PublishResult.published
          ? CommandStatus.sent
          : CommandStatus.failed,
    );
    emit(CommandsState(records: [record, ...state.records].take(20).toList()));
    if (record.status == CommandStatus.failed) return;

    var reachable = false;
    for (final delay in checkDelays) {
      await Future<void>.delayed(delay);
      if (isClosed) return;
      final startedAt = clock.now();
      final snapshots = await _repository.fetchSnapshots();
      if (isClosed) return;
      if (snapshots == null) continue;
      reachable = true;
      _sync.apply(snapshots, startedAt);
      final snap = snapshots.where((s) => s.deviceId == deviceId).firstOrNull;
      if (snap != null && isApplied(command, snap)) {
        _update(id, CommandStatus.confirmed);
        return;
      }
    }
    _update(
      id,
      reachable ? CommandStatus.notConfirmed : CommandStatus.unverifiable,
    );
  }

  void _update(int id, CommandStatus status) {
    emit(
      CommandsState(
        records: [
          for (final r in state.records) r.id == id ? r.withStatus(status) : r,
        ],
      ),
    );
  }
}

/// True when [snap] shows the effect of [command].
bool isApplied(MonitorCommand command, MonitorSnapshot snap) =>
    switch (command) {
      StartCommand() => snap.running,
      StopCommand() => !snap.running,
      SetParametersCommand(:final spo2, :final temperature) =>
        (spo2 == null || snap.spo2Enabled == spo2) &&
            (temperature == null || snap.temperatureEnabled == temperature),
      SetThresholdCommand(:final rule) =>
        snap.threshold(rule.parameter, rule.operator)?.value == rule.value,
      RemoveThresholdCommand(:final parameter, :final operator) =>
        snap.threshold(parameter, operator) == null,
      SetScenarioCommand(:final scenario) => snap.scenario == scenario.wire,
    };
