import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/monitoring_repository.dart';
import '../../../domain/entities/connection_status.dart';

/// Exposes the broker connection state to the UI.
class ConnectionCubit extends Cubit<ConnectionStatus> {
  ConnectionCubit(this._repository)
    : super(_repository.currentConnectionStatus) {
    _sub = _repository.connectionStatus.listen(emit);
  }

  final MonitoringRepository _repository;
  late final StreamSubscription<ConnectionStatus> _sub;

  void retry() => _repository.retryNow();

  @override
  Future<void> close() async {
    await _sub.cancel();
    return super.close();
  }
}
