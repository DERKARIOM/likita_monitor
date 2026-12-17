import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ticker_builder.dart';
import '../../alarms/cubit/alarms_cubit.dart';
import '../cubit/monitors_cubit.dart';

/// KPI row of the overview (mockup: active monitors, alarms, technical
/// alerts, last data received). Refreshed once per second, not per message.
class SummaryTiles extends StatelessWidget {
  const SummaryTiles({super.key});

  @override
  Widget build(BuildContext context) {
    return TickerBuilder(
      builder: (context) {
        final monitors = context.read<MonitorsCubit>().state;
        final alarms = context.watch<AlarmsCubit>().state;
        final now = clock.now();
        final total = monitors.ids.length;
        final live = monitors.monitors.values.where((m) {
          final r = m.receivedAt;
          return m.isRunning &&
              r != null &&
              now.difference(r) <= AppConfig.staleAfter;
        }).length;
        final lastReceived = monitors.monitors.values
            .map((m) => m.receivedAt)
            .whereType<DateTime>()
            .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
        final missed = monitors.totalMissed;
        // A Row in a horizontal scroll view (not a fixed-height ListView) so
        // the tiles grow with the user's font size instead of overflowing.
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Tile(
                label: 'Moniteurs actifs',
                value: '$live / $total',
                hint: total - live > 0
                    ? '${total - live} inactif(s)'
                    : 'tous actifs',
              ),
              _Tile(
                label: 'Alarmes critiques',
                value: '${alarms.criticalCount}',
                hint: 'en cours',
                color: alarms.criticalCount > 0 ? AppColors.critical : null,
              ),
              _Tile(
                label: 'Alertes techniques',
                value: '${alarms.technicalCount}',
                hint: 'capteur débranché',
                color: alarms.technicalCount > 0 ? AppColors.technical : null,
              ),
              _Tile(
                label: 'Dernière donnée',
                value: lastReceived == null
                    ? '—'
                    : Fmt.ago(now.difference(lastReceived)),
                hint: missed == 0
                    ? 'aucune perte détectée'
                    : '$missed messages perdus',
                color: missed > 0 ? AppColors.technical : null,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.value,
    required this.hint,
    this.color,
  });

  final String label;
  final String value;
  final String hint;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: color ?? AppColors.textPrimary,
            ),
          ),
          Text(
            hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
