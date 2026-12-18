import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/ticker_builder.dart';
import '../../../domain/entities/alarm.dart';
import '../../monitoring/widgets/connection_pill.dart';
import '../cubit/alarm_sound_cubit.dart';
import '../cubit/alarms_cubit.dart';
import '../widgets/acknowledge_dialog.dart';
import '../widgets/alarm_texts.dart';

enum _AlarmFilter { all, active, critical, technical }

/// Screen 3 (bonus): every alarm of the session, active first.
class AlarmsPage extends StatefulWidget {
  const AlarmsPage({super.key});

  @override
  State<AlarmsPage> createState() => _AlarmsPageState();
}

class _AlarmsPageState extends State<AlarmsPage> {
  _AlarmFilter _filter = _AlarmFilter.active;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alarmes'),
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
            child: BlocBuilder<AlarmsCubit, AlarmsState>(
              builder: (context, state) {
                final all = [
                  ...sortByImportance(state.active.values),
                  ...state.ended,
                ];
                bool keep(Alarm a) => switch (_filter) {
                  _AlarmFilter.all => true,
                  _AlarmFilter.active => a.isActive,
                  _AlarmFilter.critical => a.isCritical,
                  _AlarmFilter.technical => a.isTechnical,
                };
                final visible = all.where(keep).toList();
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final f in _AlarmFilter.values)
                          ChoiceChip(
                            label: Text(
                              '${_label(f)} · ${all.where((a) => _match(f, a)).length}',
                            ),
                            selected: f == _filter,
                            onSelected: (_) => setState(() => _filter = f),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Historique de la session en cours (non conservé après fermeture).',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (visible.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: Text('Aucune alarme.')),
                      ),
                    for (final a in visible) ...[
                      _AlarmTile(alarm: a),
                      const SizedBox(height: 8),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static bool _match(_AlarmFilter f, Alarm a) => switch (f) {
    _AlarmFilter.all => true,
    _AlarmFilter.active => a.isActive,
    _AlarmFilter.critical => a.isCritical,
    _AlarmFilter.technical => a.isTechnical,
  };

  static String _label(_AlarmFilter f) => switch (f) {
    _AlarmFilter.all => 'Toutes',
    _AlarmFilter.active => 'Actives',
    _AlarmFilter.critical => 'Critiques',
    _AlarmFilter.technical => 'Techniques',
  };
}

class _AlarmTile extends StatelessWidget {
  const _AlarmTile({required this.alarm});
  final Alarm alarm;

  @override
  Widget build(BuildContext context) {
    final a = alarm;
    return Card(
      color: a.isActive && a.isCritical ? AppColors.criticalSurface : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusBadge(
                  label: a.isActive
                      ? 'Active · ${a.isCritical ? 'critique' : 'technique'}'
                      : 'Terminée',
                  color: a.isActive ? AlarmTexts.color(a) : AppColors.neutral,
                  background: a.isActive
                      ? AlarmTexts.surface(a)
                      : AppColors.neutralSurface,
                  icon: a.isActive ? AlarmTexts.icon(a) : Icons.check,
                ),
                const Spacer(),
                Text(
                  // Recovered alarms: we only know when we saw them.
                  a.origin == AlarmOrigin.recovered
                      ? 'vue à ${Fmt.clockTime(a.raisedAt)}'
                      : Fmt.clockTime(a.raisedAt),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              AlarmTexts.title(a),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            Text('Patient ${a.patientId} · Moniteur ${a.deviceId}'),
            TickerBuilder(
              builder: (_) {
                final end = a.clearedAt ?? clock.now();
                return Text(
                  [
                    'Durée ${AlarmTexts.duration(a, end)}',
                    if (a.origin == AlarmOrigin.recovered)
                      'active avant la connexion',
                    if (a.acknowledgement != null)
                      'Acquittée à ${Fmt.clockTime(a.acknowledgement!.at)} : ${a.acknowledgement!.reason}'
                    else if (!a.isActive)
                      'Non acquittée',
                  ].join(' · '),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                );
              },
            ),
            if (a.isActive && !a.isAcknowledged)
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: a.isCritical
                        ? AppColors.critical
                        : AppColors.technical,
                  ),
                  onPressed: () => showAcknowledgeDialog(context, a),
                  child: const Text('Acquitter'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
