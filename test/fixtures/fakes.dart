import 'dart:async';

import 'package:likita_monitor/data/datasources/mqtt_datasource.dart';
import 'package:likita_monitor/data/datasources/simulator_status_api.dart';
import 'package:likita_monitor/data/models/monitor_snapshot.dart';
import 'package:likita_monitor/data/repositories/alarm_history_storage.dart';
import 'package:likita_monitor/domain/entities/alarm.dart';
import 'package:likita_monitor/domain/entities/connection_status.dart';
import 'package:likita_monitor/domain/logic/alarm_sound_policy.dart';
import 'package:likita_monitor/features/alarms/services/alarm_notifier.dart';
import 'package:likita_monitor/features/alarms/services/alarm_sound_player.dart';

/// In-memory broker link: tests push raw messages and read published ones.
class FakeMqttDataSource implements MqttDataSource {
  final _status = StreamController<ConnectionStatus>.broadcast(sync: true);
  final _messages = StreamController<RawMqttMessage>.broadcast(sync: true);
  final published = <(String, String)>[];
  ConnectionStatus _current = ConnectionStatus.connecting;

  void emitStatus(ConnectionStatus s) {
    _current = s;
    _status.add(s);
  }

  void receive(String topic, String payload) =>
      _messages.add(RawMqttMessage(topic, payload));

  @override
  Stream<ConnectionStatus> get statusStream => _status.stream;
  @override
  ConnectionStatus get status => _current;
  @override
  Stream<RawMqttMessage> get messages => _messages.stream;
  @override
  Future<void> connect() async => emitStatus(ConnectionStatus.connected);
  @override
  void retryNow() {}
  @override
  bool publish(String topic, String payload) {
    if (!_current.isConnected) return false;
    published.add((topic, payload));
    return true;
  }

  @override
  Future<void> dispose() async {
    await _status.close();
    await _messages.close();
  }
}

class FakeStatusApi implements SimulatorStatusApi {
  List<MonitorSnapshot>? snapshots;
  @override
  Future<List<MonitorSnapshot>> fetchMonitors() async {
    final s = snapshots;
    if (s == null) throw Exception('unreachable');
    return s;
  }
}

/// Records every track switch instead of playing audio.
class FakeSoundPlayer implements AlarmSoundPlayer {
  final played = <AlarmSound>[];
  AlarmSound get current => played.isEmpty ? AlarmSound.none : played.last;

  @override
  Future<void> play(AlarmSound sound) async => played.add(sound);
  @override
  Future<Set<AlarmSound>> missingSounds() async => {};
  @override
  Future<void> dispose() async {}
}

class FakeAlarmHistoryStorage implements AlarmHistoryStorage {
  FakeAlarmHistoryStorage([this.stored = const []]);
  List<Alarm> stored;
  int saves = 0;

  @override
  Future<List<Alarm>> load() async => stored;

  @override
  Future<void> save(List<Alarm> alarms) async {
    saves++;
    stored = alarms;
  }
}

class FakeAlarmNotifier implements AlarmNotifier {
  final shown = <Alarm>[];
  final cancelled = <Alarm>[];
  int cancelAllCalls = 0;

  @override
  Future<void> init() async {}
  @override
  Future<void> show(Alarm alarm) async => shown.add(alarm);
  @override
  Future<void> cancel(Alarm alarm) async => cancelled.add(alarm);
  @override
  Future<void> cancelAll() async => cancelAllCalls++;
}
