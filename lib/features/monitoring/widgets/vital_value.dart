import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/entities/vital_parameter.dart';

/// A vital sign value with its label and unit. A null value is shown as
/// "—" with an explicit reason, never as 0.
class VitalValue extends StatelessWidget {
  const VitalValue({
    super.key,
    required this.parameter,
    required this.value,
    this.inAlarm = false,
    this.missingReason,
    this.large = false,
  });

  final VitalParameter parameter;
  final double? value;
  final bool inAlarm;

  /// Why there is no value, e.g. "Capteur débranché".
  final String? missingReason;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final isSpo2 = parameter == VitalParameter.spo2;
    final color = value == null
        ? AppColors.neutral
        : inAlarm
        ? AppColors.critical
        : (isSpo2 ? AppColors.spo2 : AppColors.temperature);
    final text = isSpo2 ? Fmt.spo2(value) : Fmt.temperature(value);
    final unit = isSpo2 ? '%' : '°C';
    return Container(
      padding: EdgeInsets.all(large ? 16 : 10),
      decoration: BoxDecoration(
        color: inAlarm ? AppColors.criticalSurface : AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: inAlarm
            ? Border.all(color: AppColors.critical, width: 1.5)
            : null,
      ),
      child: Semantics(
        label:
            '${isSpo2 ? 'SpO2' : 'Température'} : ${value == null ? (missingReason ?? 'non mesurée') : '$text $unit'}'
            '${inAlarm ? ', en alarme' : ''}',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  isSpo2 ? 'SpO2' : 'Température',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (inAlarm) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 14,
                    color: AppColors.critical,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    text,
                    style: TextStyle(
                      fontSize: large ? 48 : 32,
                      fontWeight: FontWeight.w700,
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    unit,
                    style: TextStyle(fontSize: large ? 18 : 14, color: color),
                  ),
                ],
              ),
            ),
            if (value == null)
              Text(
                missingReason ?? 'Non mesurée',
                style: const TextStyle(fontSize: 12, color: AppColors.neutral),
              ),
          ],
        ),
      ),
    );
  }
}
