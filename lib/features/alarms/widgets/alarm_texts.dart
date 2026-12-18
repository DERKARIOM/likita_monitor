import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/entities/alarm.dart';
import '../../../domain/entities/vital_parameter.dart';

/// French wording and colors for alarms, shared by every screen.
abstract final class AlarmTexts {
  static String parameter(VitalParameter p) =>
      p == VitalParameter.spo2 ? 'SpO2' : 'Température';

  static String value(VitalParameter p, double? v) => v == null
      ? '—'
      : p == VitalParameter.spo2
      ? '${Fmt.spo2(v)} %'
      : '${Fmt.temperature(v)} °C';

  /// `< 90 %`, `> 38,5 °C`, or `débranché` for a probe alarm.
  static String condition(Alarm a) {
    if (a.isTechnical || a.operator == null) return 'débranché';
    return '${a.operator!.symbol} ${value(a.parameter, a.threshold)}';
  }

  /// Main line, e.g. "SpO2 86 % < 90 %" or "Capteur SpO2 débranché".
  static String title(Alarm a) {
    if (a.isTechnical) return 'Capteur ${parameter(a.parameter)} débranché';
    final v = a.value == null ? '' : ' ${value(a.parameter, a.value)}';
    return '${parameter(a.parameter)}$v ${condition(a)}';
  }

  /// Start time, or "avant la connexion" for a recovered alarm: the
  /// simulator does not say when it started, only that it is active.
  static String started(Alarm a) => a.origin == AlarmOrigin.recovered
      ? 'avant la connexion'
      : Fmt.clockTime(a.raisedAt);

  /// Duration up to [end]; a lower bound ("≥") for a recovered alarm.
  static String duration(Alarm a, DateTime end) =>
      '${a.origin == AlarmOrigin.recovered ? '≥ ' : ''}'
      '${Fmt.elapsed(end.difference(a.raisedAt))}';

  static String kind(Alarm a) => a.isCritical
      ? 'Alarme critique'
      : a.isTechnical
      ? 'Alerte technique'
      : 'Avertissement';

  static Color color(Alarm a) =>
      a.isCritical ? AppColors.critical : AppColors.technical;

  static Color surface(Alarm a) =>
      a.isCritical ? AppColors.criticalSurface : AppColors.technicalSurface;

  static IconData icon(Alarm a) =>
      a.isCritical ? Icons.warning_amber_rounded : Icons.sensors_off;
}
