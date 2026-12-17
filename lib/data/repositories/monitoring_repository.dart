import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart' show MqttQos;

import '../../domain/entities/connection_status.dart';
import '../../domain/entities/monitor_command.dart';
import '../datasources/mqtt_datasource.dart';
import '../datasources/simulator_status_api.dart';
import '../models/alert_message.dart';
import '../models/monitor_snapshot.dart';
import '../models/vitals_message.dart';

/// MQTT topics, exactly as defined by the simulator (`messages.js`).
abstract final class MonitorTopics {
  static const prefix = 'monitors';
  static const allVitals = '$prefix/+/vitals';
  static const allAlerts = '$prefix/+/alerts';
  static String commands(String deviceId) => '$prefix/$deviceId/commands';

  /// Vitals: QoS 0 is enough (a lost sample is detected via `sequence` and
  /// the next one arrives 200 ms later). Alerts: QoS 1, they must not be lost.
  static const subscriptions = [
    TopicSubscription(allVitals, MqttQos.atMostOnce),
    TopicSubscription(allAlerts, MqttQos.atLeastOnce),
  ];

  static final _incoming = RegExp('^$prefix/([^/]+)/(vitals|alerts)\$');
}

/// Result of handing a command to the broker.
enum PublishResult { published, notConnected }

/// Single entry point for monitoring data.
///
/// Turns raw MQTT strings into typed messages, rejects malformed payloads
/// without crashing, and publishes commands on the right topic.
class MonitoringRepository {
  MonitoringRepository({
    required this._mqtt,
    required this._statusApi,
  }) {
    _rawSub = _mqtt.messages.listen(handleRawMessage);
  }

  final MqttDataSource _mqtt;
  final SimulatorStatusApi _statusApi;
  late final StreamSubscription<RawMqttMessage> _rawSub;

  final _vitals = StreamController<VitalsMessage>.broadcast(sync: true);
  final _alerts = StreamController<AlertMessage>.broadcast(sync: true);
  int _invalidMessages = 0;

  Stream<VitalsMessage> get vitals => _vitals.stream;
  Stream<AlertMessage> get alerts => _alerts.stream;
  Stream<ConnectionStatus> get connectionStatus => _mqtt.statusStream;
  ConnectionStatus get currentConnectionStatus => _mqtt.status;

  /// Messages dropped because they were not valid JSON or did not match the
  /// simulator's schema.
  int get invalidMessageCount => _invalidMessages;

  Future<void> connect() => _mqtt.connect();
  void retryNow() => _mqtt.retryNow();

  /// Parses and dispatches one raw message. Public for tests.
  @visibleForTesting
  void handleRawMessage(RawMqttMessage raw) {
    final match = MonitorTopics._incoming.firstMatch(raw.topic);
    if (match == null) return;
    final topicDevice = match.group(1)!;
    try {
      final json = jsonDecode(raw.payload);
      if (match.group(2) == 'vitals') {
        final msg = VitalsMessage.fromJson(json);
        _checkDevice(topicDevice, msg.deviceId);
        _vitals.add(msg);
      } else {
        final msg = AlertMessage.fromJson(json);
        _checkDevice(topicDevice, msg.deviceId);
        _alerts.add(msg);
      }
    } on FormatException catch (e) {
      _invalidMessages++;
      debugPrint('Dropped invalid message on ${raw.topic}: ${e.message}');
    }
  }

  void _checkDevice(String fromTopic, String fromPayload) {
    if (fromTopic != fromPayload) {
      throw FormatException('deviceId $fromPayload does not match topic');
    }
  }

  /// Publishes [command] on `monitors/{deviceId}/commands`.
  PublishResult sendCommand(String deviceId, MonitorCommand command) {
    final ok = _mqtt.publish(
      MonitorTopics.commands(deviceId),
      jsonEncode(command.toJson()),
    );
    return ok ? PublishResult.published : PublishResult.notConnected;
  }

  /// Current simulator state, or null if the status endpoint is unreachable.
  Future<List<MonitorSnapshot>?> fetchSnapshots() async {
    try {
      return await _statusApi.fetchMonitors();
    } catch (e) {
      debugPrint('Status endpoint unavailable: $e');
      return null;
    }
  }

  Future<void> dispose() async {
    await _rawSub.cancel();
    await _mqtt.dispose();
    await _vitals.close();
    await _alerts.close();
  }
}
