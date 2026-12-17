import 'package:clock/clock.dart';
import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../domain/entities/alarm.dart';
import '../../alarms/widgets/alarm_texts.dart';
import '../../../domain/entities/vital_parameter.dart';
import '../cubit/monitors_cubit.dart';

/// Overall state of a monitor, from most to least urgent.
enum MonitorHealth { critical, technical, stopped, noData, stable }

MonitorHealth healthOf(MonitorView? view, List<Alarm> active) {
  if (active.any((a) => a.isCritical)) return MonitorHealth.critical;
  if (active.isNotEmpty) return MonitorHealth.technical;
  if (view != null && !view.isRunning) return MonitorHealth.stopped;
  final received = view?.receivedAt;
  if (received == null ||
      clock.now().difference(received) > AppConfig.staleAfter) {
    return MonitorHealth.noData;
  }
  return MonitorHealth.stable;
}

/// Badge for a monitor's health. Text is always present.
class MonitorHealthBadge extends StatelessWidget {
  const MonitorHealthBadge({
    super.key,
    required this.health,
    this.alarms = const [],
  });

  final MonitorHealth health;
  final List<Alarm> alarms;

  @override
  Widget build(BuildContext context) {
    final acknowledged =
        alarms.isNotEmpty && alarms.every((a) => a.isAcknowledged);
    return switch (health) {
      MonitorHealth.critical => StatusBadge(
        label: acknowledged ? 'Alarme acquittée' : 'Alarme',
        color: AppColors.critical,
        background: AppColors.criticalSurface,
        icon: Icons.warning_amber_rounded,
      ),
      MonitorHealth.technical => StatusBadge(
        label: alarms.isEmpty
            ? 'Alerte technique'
            : alarms.first.isTechnical
            ? 'Capteur débranché'
            : AlarmTexts.kind(alarms.first),
        color: AppColors.technical,
        background: AppColors.technicalSurface,
        icon: Icons.sensors_off,
      ),
      MonitorHealth.stopped => const StatusBadge(
        label: 'Envoi arrêté',
        color: AppColors.neutral,
        background: AppColors.neutralSurface,
        icon: Icons.pause_circle_outline,
      ),
      MonitorHealth.noData => const StatusBadge(
        label: 'Sans données',
        color: AppColors.neutral,
        background: AppColors.neutralSurface,
        icon: Icons.portable_wifi_off,
      ),
      MonitorHealth.stable => const StatusBadge(
        label: 'Stable',
        color: AppColors.stable,
        background: AppColors.stableSurface,
      ),
    };
  }
}

/// Explains why [p] has no value.
String missingReason(VitalParameter p, MonitorView? view, List<Alarm> active) {
  if (active.any((a) => a.isTechnical && a.parameter == p)) {
    return 'Capteur débranché';
  }
  final snap = view?.snapshot;
  if (snap != null) {
    if (!snap.running) return 'Envoi arrêté';
    final enabled = p == VitalParameter.spo2
        ? snap.spo2Enabled
        : snap.temperatureEnabled;
    if (!enabled) return 'Mesure désactivée';
  }
  return 'Non mesurée';
}

/// True when an active threshold alarm concerns [p].
bool parameterInAlarm(VitalParameter p, List<Alarm> active) =>
    active.any((a) => !a.isTechnical && a.parameter == p);
