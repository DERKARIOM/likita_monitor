import 'threshold_rule.dart';
import 'vital_parameter.dart';

/// The six commands accepted by the simulator on `monitors/{id}/commands`.
///
/// Payloads mirror the simulator's `parseCommand` exactly; nothing is added.
sealed class MonitorCommand {
  const MonitorCommand();

  Map<String, Object?> toJson();

  /// Short French label shown in the command journal.
  String get label;
}

class StartCommand extends MonitorCommand {
  const StartCommand();
  @override
  Map<String, Object?> toJson() => {'command': 'start'};
  @override
  String get label => "Démarrer l'envoi";
}

class StopCommand extends MonitorCommand {
  const StopCommand();
  @override
  Map<String, Object?> toJson() => {'command': 'stop'};
  @override
  String get label => "Arrêter l'envoi";
}

/// Enables or disables a measured parameter. A null field is left unchanged.
class SetParametersCommand extends MonitorCommand {
  const SetParametersCommand({this.spo2, this.temperature});
  final bool? spo2;
  final bool? temperature;

  @override
  Map<String, Object?> toJson() => {
    'command': 'set-parameters',
    'spo2': ?spo2,
    'temperature': ?temperature,
  };

  @override
  String get label {
    final parts = <String>[
      if (spo2 != null) 'SpO2 ${spo2! ? 'activée' : 'désactivée'}',
      if (temperature != null)
        'température ${temperature! ? 'activée' : 'désactivée'}',
    ];
    return parts.join(', ');
  }
}

class SetThresholdCommand extends MonitorCommand {
  const SetThresholdCommand(this.rule);
  final ThresholdRule rule;

  @override
  Map<String, Object?> toJson() => {
    'command': 'set-threshold',
    'parameter': rule.parameter.wire,
    'operator': rule.operator.wire,
    'value': rule.value,
  };

  @override
  String get label =>
      'Seuil ${parameterLabel(rule.parameter)} ${rule.operator.symbol} '
      '${formatThresholdValue(rule.parameter, rule.value)}';
}

class RemoveThresholdCommand extends MonitorCommand {
  const RemoveThresholdCommand(this.parameter, this.operator);
  final VitalParameter parameter;
  final ThresholdOperator operator;

  @override
  Map<String, Object?> toJson() => {
    'command': 'remove-threshold',
    'parameter': parameter.wire,
    'operator': operator.wire,
  };

  @override
  String get label =>
      'Seuil ${parameterLabel(parameter)} ${operator.symbol} supprimé';
}

class SetScenarioCommand extends MonitorCommand {
  const SetScenarioCommand(this.scenario);
  final Scenario scenario;

  @override
  Map<String, Object?> toJson() => {
    'command': 'set-scenario',
    'scenario': scenario.wire,
  };

  @override
  String get label => 'Scénario : ${scenario.wire}';
}

String parameterLabel(VitalParameter p) =>
    p == VitalParameter.spo2 ? 'SpO2' : 'température';

String formatThresholdValue(VitalParameter p, double v) =>
    p == VitalParameter.spo2
        ? '${v.round()} %'
        : '${v.toStringAsFixed(1).replaceAll('.', ',')} °C';
