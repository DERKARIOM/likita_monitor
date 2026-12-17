import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ticker_builder.dart';
import '../../../domain/entities/alarm.dart';
import '../../../domain/entities/vital_parameter.dart';
import '../../alarms/cubit/alarm_sound_cubit.dart';
import '../../alarms/cubit/alarms_cubit.dart';
import '../../alarms/widgets/alarm_banner.dart';
import '../cubit/monitors_cubit.dart';
import 'monitor_status.dart';
import 'vital_value.dart';

/// One monitor in the overview list.
///
/// Rebuilds only when *its* monitor or *its* alarms change, thanks to the
/// two `BlocSelector`s keyed on [deviceId].
class MonitorCard extends StatelessWidget {
  const MonitorCard({super.key, required this.deviceId, this.onTap});

  final String deviceId;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<AlarmsCubit, AlarmsState, List<Alarm>>(
      selector: (s) => sortByImportance(s.activeFor(deviceId)),
      builder: (context, alarms) {
        return BlocSelector<MonitorsCubit, MonitorsState, MonitorView?>(
          selector: (s) => s.monitors[deviceId],
          builder: (context, view) => _CardBody(
            deviceId: deviceId,
            view: view,
            alarms: alarms,
            onTap: onTap,
          ),
        );
      },
    );
  }
}

class _CardBody extends StatelessWidget {
  const _CardBody({
    required this.deviceId,
    required this.view,
    required this.alarms,
    this.onTap,
  });

  final String deviceId;
  final MonitorView? view;
  final List<Alarm> alarms;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final top = alarms.isEmpty ? null : alarms.first;
    final borderColor = top == null
        ? AppColors.border
        : top.isCritical
        ? AppColors.critical
        : AppColors.technical;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor, width: top == null ? 1 : 2),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final a in alarms) AlarmBanner(alarm: a, compact: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Patient ${view?.patientId ?? '—'}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Moniteur $deviceId',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TickerBuilder(
                        builder: (_) => MonitorHealthBadge(
                          health: healthOf(view, alarms),
                          alarms: alarms,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final p in VitalParameter.values) ...[
                        if (p != VitalParameter.values.first)
                          const SizedBox(width: 10),
                        Expanded(
                          child: VitalValue(
                            parameter: p,
                            value: p == VitalParameter.spo2
                                ? view?.spo2
                                : view?.temperature,
                            inAlarm: parameterInAlarm(p, alarms),
                            missingReason: missingReason(p, view, alarms),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  TickerBuilder(builder: (_) => _Footer(view: view)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.view});
  final MonitorView? view;

  @override
  Widget build(BuildContext context) {
    final v = view;
    final received = v?.receivedAt;
    final parts = <String>[
      if (received == null)
        'Aucune donnée reçue'
      else
        'Dernière donnée ${Fmt.ago(clock.now().difference(received))} '
            '(${Fmt.clockTime(v!.deviceTimestamp ?? received)})',
      if (v?.sequence != null) 'séq. ${v!.sequence}',
      if ((v?.missedMessages ?? 0) > 0) '${v!.missedMessages} perdus',
    ];
    return Text(
      parts.join(' · '),
      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
    );
  }
}
