import 'package:equatable/equatable.dart';

import 'vital_parameter.dart';

/// An alarm threshold as configured on a monitor, e.g. `spo2 lt 90`.
class ThresholdRule extends Equatable {
  const ThresholdRule({
    required this.parameter,
    required this.operator,
    required this.value,
  });

  final VitalParameter parameter;
  final ThresholdOperator operator;
  final double value;

  /// Same key format as the simulator uses internally (`spo2:lt`), which is
  /// also what `GET /monitors` reports in `activeAlarms`.
  String get key => keyOf(parameter, operator);

  static String keyOf(VitalParameter p, ThresholdOperator o) =>
      '${p.wire}:${o.wire}';

  bool isBreachedBy(double v) =>
      operator == ThresholdOperator.lt ? v < value : v > value;

  @override
  List<Object?> get props => [parameter, operator, value];
}
