/// Enumerations shared by messages, alarms and commands.
///
/// Every enum carries its exact wire value as used by the Likita simulator
/// (see `monitors/+/alerts` payloads and the command parser in the
/// simulator image). Parsing an unknown value throws a [FormatException]
/// so that malformed messages are rejected instead of silently guessed.
library;

/// A measured vital sign.
enum VitalParameter {
  spo2('spo2'),
  temperature('temperature');

  const VitalParameter(this.wire);
  final String wire;

  static VitalParameter fromWire(Object? value) =>
      _byWire(values, value, (e) => e.wire, 'parameter');
}

/// Comparison operator of a threshold rule: `lt` (below) or `gt` (above).
enum ThresholdOperator {
  lt('lt', '<'),
  gt('gt', '>');

  const ThresholdOperator(this.wire, this.symbol);
  final String wire;
  final String symbol;

  static ThresholdOperator fromWire(Object? value) =>
      _byWire(values, value, (e) => e.wire, 'operator');
}

/// `threshold` (a value crossed a limit) or `technical` (probe problem).
enum AlertType {
  threshold('threshold'),
  technical('technical');

  const AlertType(this.wire);
  final String wire;

  static AlertType fromWire(Object? value) =>
      _byWire(values, value, (e) => e.wire, 'type');
}

/// Lifecycle event carried by an alert message.
enum AlertState {
  raised('raised'),
  cleared('cleared');

  const AlertState(this.wire);
  final String wire;

  static AlertState fromWire(Object? value) =>
      _byWire(values, value, (e) => e.wire, 'state');
}

/// Severity as published by the simulator.
enum AlertSeverity {
  critical('critical'),
  warning('warning');

  const AlertSeverity(this.wire);
  final String wire;

  static AlertSeverity fromWire(Object? value) =>
      _byWire(values, value, (e) => e.wire, 'severity');
}

/// Simulation scenarios accepted by the `set-scenario` command.
enum Scenario {
  normal('normal'),
  desaturation('desaturation'),
  fever('fever'),
  hypothermia('hypothermia'),
  sensorDisconnected('sensor-disconnected');

  const Scenario(this.wire);
  final String wire;

  static Scenario fromWire(Object? value) =>
      _byWire(values, value, (e) => e.wire, 'scenario');
}

T _byWire<T>(
  List<T> values,
  Object? raw,
  String Function(T) wireOf,
  String field,
) {
  for (final v in values) {
    if (wireOf(v) == raw) return v;
  }
  throw FormatException('Invalid "$field": $raw');
}
