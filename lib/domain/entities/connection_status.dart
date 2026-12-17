/// State of the MQTT link to the simulator's broker.
enum ConnectionStatus {
  /// First connection attempt in progress, no data received yet.
  connecting,

  /// Connected and subscribed.
  connected,

  /// The link dropped after having been up; reconnection is in progress.
  reconnecting,

  /// The last attempt failed; a new attempt is scheduled automatically.
  error,

  /// Closed on purpose (app shutting down).
  disconnected;

  bool get isConnected => this == ConnectionStatus.connected;
}
