/// Runtime configuration, overridable at build time with `--dart-define`.
///
/// Defaults target the Android emulator, where the host machine running the
/// Docker simulator is reachable at `10.0.2.2`. On a physical phone, pass
/// the computer's LAN address: `--dart-define=MQTT_HOST=192.168.1.20`.
abstract final class AppConfig {
  static const mqttHost = String.fromEnvironment(
    'MQTT_HOST',
    defaultValue: '10.0.2.2',
  );
  static const mqttPort = int.fromEnvironment('MQTT_PORT', defaultValue: 1883);

  /// Simulator HTTP status port (read-only `GET /monitors`).
  static const statusPort = int.fromEnvironment(
    'STATUS_PORT',
    defaultValue: 8080,
  );

  static Uri get statusBaseUri =>
      Uri(scheme: 'http', host: mqttHost, port: statusPort);

  /// After this long without data a monitor is shown as "no data".
  static const staleAfter = Duration(seconds: 3);
}
