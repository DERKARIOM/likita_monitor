import 'dart:async';

import 'package:clock/clock.dart';

import '../../data/models/monitor_snapshot.dart';
import '../../data/repositories/monitoring_repository.dart';
import '../../domain/entities/connection_status.dart';
import '../alarms/cubit/alarms_cubit.dart';
import 'cubit/monitors_cubit.dart';

/// Keeps cubits aligned with the simulator's confirmed state.
///
/// Fetches `GET /monitors` on every (re)connection, every [period] while
/// connected, and on demand after a command. The result updates monitor
/// state (running, thresholds) and reconciles alarms that MQTT alone cannot
/// recover (alerts are not retained by the broker).
class SimulatorSync {
  SimulatorSync({
    required MonitoringRepository repository,
    required this._monitors,
    required this._alarms,
    this.period = const Duration(seconds: 15),
  }) : _repository = repository {
    _statusSub = repository.connectionStatus.listen(_onStatus);
    if (repository.currentConnectionStatus.isConnected) {
      _onStatus(ConnectionStatus.connected);
    }
  }

  final MonitoringRepository _repository;
  final MonitorsCubit _monitors;
  final AlarmsCubit _alarms;
  final Duration period;
  late final StreamSubscription<ConnectionStatus> _statusSub;
  Timer? _timer;
  Future<List<MonitorSnapshot>?>? _inFlight;

  void _onStatus(ConnectionStatus status) {
    _timer?.cancel();
    if (!status.isConnected) return;
    unawaited(refresh());
    _timer = Timer.periodic(period, (_) => refresh());
  }

  /// Fetches and applies the current state. Returns null when unreachable.
  /// Concurrent calls share the same request.
  Future<List<MonitorSnapshot>?> refresh() =>
      _inFlight ??= _doRefresh().whenComplete(() => _inFlight = null);

  Future<List<MonitorSnapshot>?> _doRefresh() async {
    final startedAt = clock.now();
    final snapshots = await _repository.fetchSnapshots();
    if (snapshots != null) apply(snapshots, startedAt);
    return snapshots;
  }

  /// Applies snapshots fetched elsewhere (e.g. to confirm a command).
  void apply(List<MonitorSnapshot> snapshots, DateTime fetchStartedAt) {
    if (_monitors.isClosed || _alarms.isClosed) return;
    _monitors.applySnapshots(snapshots);
    _alarms.reconcile(snapshots, fetchStartedAt);
  }

  Future<void> dispose() async {
    _timer?.cancel();
    await _statusSub.cancel();
  }
}
