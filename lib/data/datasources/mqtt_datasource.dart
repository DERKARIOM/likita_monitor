import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../../domain/entities/connection_status.dart';

/// A message as received from the broker, before any parsing.
class RawMqttMessage {
  const RawMqttMessage(this.topic, this.payload);
  final String topic;
  final String payload;
}

/// One topic filter to subscribe to, with its QoS.
class TopicSubscription {
  const TopicSubscription(this.filter, this.qos);
  final String filter;
  final MqttQos qos;
}

/// Transport-only contract: connect, receive raw strings, publish strings.
///
/// Parsing lives in the repository, so message handling is testable with a
/// fake implementation and no broker.
abstract interface class MqttDataSource {
  Stream<ConnectionStatus> get statusStream;
  ConnectionStatus get status;
  Stream<RawMqttMessage> get messages;

  /// Starts connecting. Never throws: failures are reported on
  /// [statusStream] and retried automatically.
  Future<void> connect();

  /// Forces an immediate retry when waiting between attempts.
  void retryNow();

  /// Publishes [payload] on [topic]. Returns false when not connected.
  bool publish(String topic, String payload);

  Future<void> dispose();
}

/// [MqttDataSource] backed by `mqtt_client` over plain TCP.
///
/// Reconnection strategy:
/// - Until the first successful connection, attempts are retried by this
///   class with an exponential backoff (1 s, 2 s, 4 s ... capped at 15 s),
///   using a fresh client each time.
/// - Once connected, `mqtt_client`'s auto-reconnect takes over and
///   re-subscribes by itself, keeping the same `updates` stream. We listen to
///   that stream exactly once per client, so there are no duplicate
///   subscriptions or listeners.
class MqttClientDataSource implements MqttDataSource {
  MqttClientDataSource({
    required this.host,
    required this.port,
    required this.subscriptions,
    String? clientId,
  }) : clientId =
           clientId ??
           'likita-monitor-${Random().nextInt(1 << 32).toRadixString(16)}';

  final String host;
  final int port;
  final String clientId;
  final List<TopicSubscription> subscriptions;

  final _statusController = StreamController<ConnectionStatus>.broadcast();
  final _messageController = StreamController<RawMqttMessage>.broadcast();

  MqttServerClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _updatesSub;
  Timer? _retryTimer;
  ConnectionStatus _status = ConnectionStatus.connecting;
  bool _connecting = false;
  bool _everConnected = false;
  bool _disposed = false;
  int _failedAttempts = 0;

  @override
  Stream<ConnectionStatus> get statusStream => _statusController.stream;

  @override
  ConnectionStatus get status => _status;

  @override
  Stream<RawMqttMessage> get messages => _messageController.stream;

  @override
  Future<void> connect() async {
    if (_disposed || _connecting || _client != null) return;
    _connecting = true;
    _retryTimer?.cancel();
    _setStatus(
      _everConnected
          ? ConnectionStatus.reconnecting
          : ConnectionStatus.connecting,
    );

    final client = _buildClient();
    try {
      final result = await client.connect();
      if (result?.state != MqttConnectionState.connected) {
        throw StateError('Broker refused connection: ${result?.returnCode}');
      }
      if (_disposed) {
        client.disconnect();
        return;
      }
      _client = client;
      _updatesSub = client.updates?.listen(_onUpdates);
      for (final s in subscriptions) {
        client.subscribe(s.filter, s.qos);
      }
      _everConnected = true;
      _failedAttempts = 0;
      _setStatus(ConnectionStatus.connected);
    } catch (e) {
      debugPrint('MQTT connect failed: $e');
      try {
        client.disconnect();
      } catch (_) {}
      if (!_disposed) {
        _setStatus(ConnectionStatus.error);
        _scheduleRetry();
      }
    } finally {
      _connecting = false;
    }
  }

  MqttServerClient _buildClient() {
    final client = MqttServerClient.withPort(host, clientId, port)
      ..setProtocolV311()
      ..logging(on: false)
      ..keepAlivePeriod = 10
      // Drop a half-open link if the broker stops answering pings.
      ..disconnectOnNoResponsePeriod = 5
      ..connectTimeoutPeriod = 3000
      ..autoReconnect = true
      ..resubscribeOnAutoReconnect = true
      ..onAutoReconnect = (() => _setStatus(ConnectionStatus.reconnecting))
      ..onAutoReconnected = (() => _setStatus(ConnectionStatus.connected))
      ..connectionMessage = MqttConnectMessage()
          .withClientIdentifier(clientId)
          .startClean();
    return client;
  }

  void _scheduleRetry() {
    final seconds = min(15, 1 << min(_failedAttempts, 4));
    _failedAttempts++;
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: seconds), connect);
  }

  @override
  void retryNow() {
    if (_client != null || _connecting) return;
    _retryTimer?.cancel();
    connect();
  }

  void _onUpdates(List<MqttReceivedMessage<MqttMessage>> batch) {
    for (final received in batch) {
      final message = received.payload;
      if (message is! MqttPublishMessage) continue;
      try {
        // Payloads contain non-ASCII characters ("°C"): decode as UTF-8.
        final text = utf8.decode(message.payload.message);
        _messageController.add(RawMqttMessage(received.topic, text));
      } on FormatException {
        // Not UTF-8: counted as invalid upstream would need the text, so
        // forward an empty payload that will fail JSON parsing.
        _messageController.add(RawMqttMessage(received.topic, ''));
      }
    }
  }

  @override
  bool publish(String topic, String payload) {
    final client = _client;
    if (client == null ||
        client.connectionStatus?.state != MqttConnectionState.connected) {
      return false;
    }
    final builder = MqttClientPayloadBuilder()..addUTF8String(payload);
    try {
      // QoS 1: the broker acknowledges reception (PUBACK). This proves the
      // broker got it, not that the monitor applied it.
      client.publishMessage(topic, MqttQos.atLeastOnce, builder.payload!);
      return true;
    } catch (e) {
      debugPrint('MQTT publish failed: $e');
      return false;
    }
  }

  void _setStatus(ConnectionStatus status) {
    if (_disposed || status == _status) return;
    _status = status;
    _statusController.add(status);
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _retryTimer?.cancel();
    await _updatesSub?.cancel();
    final client = _client;
    _client = null;
    if (client != null) {
      client.autoReconnect = false;
      try {
        for (final s in subscriptions) {
          client.unsubscribe(s.filter);
        }
        client.disconnect();
      } catch (_) {}
    }
    _status = ConnectionStatus.disconnected;
    _statusController.add(ConnectionStatus.disconnected);
    _disposed = true;
    await _statusController.close();
    await _messageController.close();
  }
}
