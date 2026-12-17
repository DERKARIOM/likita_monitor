import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/entities/connection_status.dart';
import '../../alarms/cubit/alarms_cubit.dart';
import '../../alarms/pages/alarms_page.dart';
import '../../patient_detail/pages/patient_detail_page.dart';
import '../cubit/connection_cubit.dart';
import '../cubit/monitors_cubit.dart';
import '../widgets/connection_pill.dart';
import '../widgets/monitor_card.dart';
import '../widgets/summary_tiles.dart';

enum MonitorFilter { all, alarm, stable, stopped }

/// Screen 1: every monitor, patients in alarm first.
class OverviewPage extends StatefulWidget {
  const OverviewPage({super.key});

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  MonitorFilter _filter = MonitorFilter.all;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Vue d’ensemble'),
            Text(
              '${AppStrings.appTitle} · ${AppStrings.simulatedData}',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: ConnectionPill(),
          ),
          BlocSelector<AlarmsCubit, AlarmsState, int>(
            selector: (s) => s.active.length,
            builder: (context, count) => IconButton(
              tooltip: 'Alarmes et historique',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AlarmsPage()),
              ),
              icon: Badge(
                isLabelVisible: count > 0,
                label: Text('$count'),
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const ConnectionBanner(),
          Expanded(child: _content()),
        ],
      ),
    );
  }

  Widget _content() {
    return BlocSelector<MonitorsCubit, MonitorsState, bool>(
      selector: (s) => s.ids.isEmpty,
      builder: (context, empty) {
        if (empty) return const _EmptyState();
        return BlocBuilder<AlarmsCubit, AlarmsState>(
          builder: (context, alarms) =>
              BlocSelector<MonitorsCubit, MonitorsState, _ListKey>(
                selector: (s) => _ListKey(s.ids, {
                  for (final m in s.monitors.values)
                    if (!m.isRunning) m.deviceId,
                }),
                builder: (context, key) => _list(context, key, alarms),
              ),
        );
      },
    );
  }

  Widget _list(BuildContext context, _ListKey key, AlarmsState alarms) {
    int rank(String id) {
      final active = alarms.activeFor(id);
      if (active.any((a) => a.isCritical)) return 0;
      if (active.isNotEmpty) return 1;
      if (key.stopped.contains(id)) return 3;
      return 2;
    }

    final ordered = [...key.ids]
      ..sort((a, b) {
        final r = rank(a).compareTo(rank(b));
        return r != 0 ? r : a.compareTo(b);
      });
    final counts = {
      MonitorFilter.all: ordered.length,
      MonitorFilter.alarm: ordered.where((id) => rank(id) < 2).length,
      MonitorFilter.stable: ordered.where((id) => rank(id) == 2).length,
      MonitorFilter.stopped: ordered.where((id) => rank(id) == 3).length,
    };
    final visible = ordered.where((id) {
      return switch (_filter) {
        MonitorFilter.all => true,
        MonitorFilter.alarm => rank(id) < 2,
        MonitorFilter.stable => rank(id) == 2,
        MonitorFilter.stopped => rank(id) == 3,
      };
    }).toList();

    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: SummaryTiles()),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                for (final f in MonitorFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${_filterLabel(f)} · ${counts[f]}'),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (visible.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: Text('Aucun moniteur dans cette catégorie.'),
              ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverList.separated(
            itemCount: visible.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) => MonitorCard(
              key: ValueKey(visible[i]),
              deviceId: visible[i],
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PatientDetailPage(deviceId: visible[i]),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _filterLabel(MonitorFilter f) => switch (f) {
    MonitorFilter.all => 'Tous',
    MonitorFilter.alarm => 'En alarme',
    MonitorFilter.stable => 'Stables',
    MonitorFilter.stopped => 'Arrêtés',
  };
}

/// What the list order depends on, excluding live values.
class _ListKey extends Equatable {
  const _ListKey(this.ids, this.stopped);
  final List<String> ids;
  final Set<String> stopped;
  @override
  List<Object?> get props => [ids, stopped];
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConnectionCubit, ConnectionStatus>(
      builder: (context, status) {
        final loading =
            status == ConnectionStatus.connecting ||
            status == ConnectionStatus.reconnecting;
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading)
                  const CircularProgressIndicator()
                else
                  Icon(
                    status.isConnected
                        ? Icons.monitor_heart_outlined
                        : Icons.cloud_off,
                    size: 48,
                    color: AppColors.neutral,
                  ),
                const SizedBox(height: 16),
                Text(switch (status) {
                  ConnectionStatus.connecting =>
                    'Connexion au serveur de surveillance…',
                  ConnectionStatus.reconnecting => 'Reconnexion en cours…',
                  ConnectionStatus.connected =>
                    'Aucune donnée disponible pour le moment.',
                  _ => AppStrings.genericError,
                }, textAlign: TextAlign.center),
              ],
            ),
          ),
        );
      },
    );
  }
}
