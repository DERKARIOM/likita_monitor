import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ticker_builder.dart';
import '../../../data/models/monitor_snapshot.dart';
import '../../../data/repositories/monitoring_repository.dart';
import '../../../domain/entities/alarm.dart';
import '../../../domain/entities/threshold_rule.dart';
import '../../../domain/entities/vital_parameter.dart';
import '../../../domain/logic/vitals_history.dart';
import '../../alarms/cubit/alarm_sound_cubit.dart';
import '../../alarms/cubit/alarms_cubit.dart';
import '../../alarms/widgets/alarm_banner.dart';
import '../../alarms/widgets/alarm_texts.dart';
import '../../monitoring/cubit/monitors_cubit.dart';
import '../../monitoring/simulator_sync.dart';
import '../../monitoring/widgets/connection_pill.dart';
import '../../monitoring/widgets/monitor_status.dart';
import '../../monitoring/widgets/vital_value.dart';
import '../cubit/commands_cubit.dart';
import '../cubit/vitals_chart_cubit.dart';
import '../widgets/command_panels.dart';
import '../widgets/vital_chart.dart';

/// Screen 2: one patient, big values, charts, alarms and commands.
class PatientDetailPage extends StatelessWidget {
  const PatientDetailPage({super.key, required this.deviceId});

  final String deviceId;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => VitalsChartCubit(
            deviceId: deviceId,
            history: context.read<VitalsHistoryStore>(),
            monitors: context.read<MonitorsCubit>(),
          ),
        ),
        BlocProvider(
          create: (context) => CommandsCubit(
            deviceId: deviceId,
            repository: context.read<MonitoringRepository>(),
            sync: context.read<SimulatorSync>(),
          ),
        ),
      ],
      child: _DetailView(deviceId: deviceId),
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.deviceId});
  final String deviceId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: BlocSelector<MonitorsCubit, MonitorsState, String?>(
          selector: (s) => s.monitors[deviceId]?.patientId,
          builder: (_, patientId) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Patient ${patientId ?? '—'}'),
              Text(
                'Moniteur $deviceId · données simulées',
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12, top: 14, bottom: 14),
            child: ConnectionPill(),
          ),
        ],
      ),
      body: Column(
        children: [
          const ConnectionBanner(),
          Expanded(
            child: BlocSelector<AlarmsCubit, AlarmsState, List<Alarm>>(
              selector: (s) => sortByImportance(s.activeFor(deviceId)),
              builder: (context, alarms) => ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  for (final a in alarms) AlarmBanner(alarm: a),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _LiveValues(deviceId: deviceId, alarms: alarms),
                        const SizedBox(height: 16),
                        _Charts(deviceId: deviceId),
                        const SizedBox(height: 16),
                        _Commands(deviceId: deviceId),
                        const SizedBox(height: 16),
                        _AlarmJournal(deviceId: deviceId),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveValues extends StatelessWidget {
  const _LiveValues({required this.deviceId, required this.alarms});
  final String deviceId;
  final List<Alarm> alarms;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<MonitorsCubit, MonitorsState, MonitorView?>(
      selector: (s) => s.monitors[deviceId],
      builder: (context, view) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TickerBuilder(
                builder: (_) => MonitorHealthBadge(
                  health: healthOf(view, alarms),
                  alarms: alarms,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TickerBuilder(
                  builder: (_) {
                    final r = view?.receivedAt;
                    return Text(
                      r == null
                          ? 'Aucune donnée reçue'
                          : 'Dernière donnée ${Fmt.ago(clock.now().difference(r))}'
                                ' · séq. ${view?.sequence ?? '—'}'
                                '${(view?.missedMessages ?? 0) > 0 ? ' · ${view!.missedMessages} perdus' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final p in VitalParameter.values) ...[
                if (p != VitalParameter.values.first) const SizedBox(width: 12),
                Expanded(
                  child: VitalValue(
                    large: true,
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
        ],
      ),
    );
  }
}

class _Charts extends StatelessWidget {
  const _Charts({required this.deviceId});
  final String deviceId;

  @override
  Widget build(BuildContext context) {
    final thresholds = context.select<MonitorsCubit, List<ThresholdRule>>(
      (c) => c.state.monitors[deviceId]?.snapshot?.thresholds ?? const [],
    );
    return BlocBuilder<VitalsChartCubit, VitalsChartState>(
      builder: (context, chart) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Text(
                  'Période',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SegmentedButton<ChartPeriod>(
                    segments: [
                      for (final p in ChartPeriod.values)
                        ButtonSegment(value: p, label: Text(p.label)),
                    ],
                    selected: {chart.period},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) =>
                        context.read<VitalsChartCubit>().selectPeriod(s.first),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Appui long sur une courbe pour lire une valeur précise.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            for (final p in VitalParameter.values) ...[
              SectionCard(
                title: AlarmTexts.parameter(p),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Stats(
                      parameter: p,
                      data: chart.of(p),
                      period: chart.period,
                    ),
                    const SizedBox(height: 8),
                    VitalChart(
                      parameter: p,
                      points: chart.of(p).points,
                      period: chart.period,
                      end: chart.end,
                      thresholds: thresholds,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({
    required this.parameter,
    required this.data,
    required this.period,
  });
  final VitalParameter parameter;
  final SeriesData data;
  final ChartPeriod period;

  @override
  Widget build(BuildContext context) {
    final s = data.stats;
    String v(double? x) => AlarmTexts.value(parameter, x);
    final mean = s.mean == null
        ? '—'
        : parameter == VitalParameter.spo2
        ? '${s.mean!.toStringAsFixed(0)} %'
        : v(s.mean);
    return Wrap(
      spacing: 18,
      runSpacing: 6,
      children: [
        _stat('Min ${period.label}', v(s.min)),
        _stat('Max', v(s.max)),
        _stat('Moyenne', mean),
        _stat('Hors seuils', Fmt.elapsed(data.breachTime)),
      ],
    );
  }

  Widget _stat(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
    ],
  );
}

class _Commands extends StatelessWidget {
  const _Commands({required this.deviceId});
  final String deviceId;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<MonitorsCubit, MonitorsState, MonitorSnapshot?>(
      selector: (s) => s.monitors[deviceId]?.snapshot,
      builder: (context, snapshot) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            title: "Seuils d'alarme",
            child: ThresholdsEditor(snapshot: snapshot),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Commandes du moniteur',
            child: MonitorControls(snapshot: snapshot),
          ),
          const SizedBox(height: 12),
          const SectionCard(
            title: 'Commandes envoyées',
            child: CommandJournal(),
          ),
        ],
      ),
    );
  }
}

class _AlarmJournal extends StatelessWidget {
  const _AlarmJournal({required this.deviceId});
  final String deviceId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AlarmsCubit, AlarmsState>(
      builder: (context, state) {
        final items = [
          ...state.activeFor(deviceId),
          ...state.endedFor(deviceId),
        ];
        return SectionCard(
          title: 'Dernières alarmes',
          child: items.isEmpty
              ? const Text(
                  'Aucune alarme depuis l’ouverture de l’application.',
                  style: TextStyle(color: AppColors.textSecondary),
                )
              : Column(
                  children: [
                    for (final a in items.take(10))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          a.isActive
                              ? AlarmTexts.icon(a)
                              : Icons.check_circle_outline,
                          color: a.isActive
                              ? AlarmTexts.color(a)
                              : AppColors.stable,
                        ),
                        title: Text(AlarmTexts.title(a)),
                        subtitle: Text(
                          [
                            '${AlarmTexts.kind(a)} · ${Fmt.clockTime(a.raisedAt)}',
                            if (a.clearedAt != null)
                              'terminée ${Fmt.clockTime(a.clearedAt!)} '
                                  '(${Fmt.elapsed(a.clearedAt!.difference(a.raisedAt))})'
                            else
                              'en cours',
                            if (a.acknowledgement != null)
                              'acquittée : ${a.acknowledgement!.reason}',
                          ].join(' · '),
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}
