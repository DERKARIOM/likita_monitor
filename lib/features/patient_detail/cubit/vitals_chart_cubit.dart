import 'dart:async';

import 'package:clock/clock.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/threshold_rule.dart';
import '../../../domain/entities/vital_parameter.dart';
import '../../../domain/logic/vitals_history.dart';
import '../../monitoring/cubit/monitors_cubit.dart';

/// Period selector values (from the mockup: 1 min, 15 min, 1 h).
enum ChartPeriod {
  oneMinute(Duration(minutes: 1), '1 min'),
  fifteenMinutes(Duration(minutes: 15), '15 min'),
  oneHour(Duration(hours: 1), '1 h');

  const ChartPeriod(this.duration, this.label);
  final Duration duration;
  final String label;
}

class SeriesData extends Equatable {
  const SeriesData({
    this.points = const [],
    this.stats = const SeriesStats(),
    this.breachTime = Duration.zero,
  });

  final List<ChartPoint> points;
  final SeriesStats stats;
  final Duration breachTime;

  @override
  List<Object?> get props => [
    points,
    stats.samples,
    stats.min,
    stats.max,
    breachTime,
  ];
}

class VitalsChartState extends Equatable {
  const VitalsChartState({
    this.period = ChartPeriod.oneMinute,
    this.spo2 = const SeriesData(),
    this.temperature = const SeriesData(),
    this.end,
    this.revision = 0,
  });

  final ChartPeriod period;
  final SeriesData spo2;
  final SeriesData temperature;

  /// Right edge of the window (device time).
  final DateTime? end;
  final int revision;

  SeriesData of(VitalParameter p) =>
      p == VitalParameter.spo2 ? spo2 : temperature;

  @override
  List<Object?> get props => [period, revision];
}

/// Prepares chart series for one monitor.
///
/// Recomputes on a fixed 500 ms cadence rather than on every message: the
/// chart refreshes at most twice per second whatever the message rate, and
/// all windowing / downsampling happens here, outside `build()`.
class VitalsChartCubit extends Cubit<VitalsChartState> {
  VitalsChartCubit({
    required this.deviceId,
    required VitalsHistoryStore history,
    required this._monitors,
    Duration refreshEvery = const Duration(milliseconds: 500),
  }) : _history = history.of(deviceId),
       super(const VitalsChartState()) {
    recompute();
    _timer = Timer.periodic(refreshEvery, (_) => recompute());
  }

  final String deviceId;
  final VitalsHistory _history;
  final MonitorsCubit _monitors;
  late final Timer _timer;

  void selectPeriod(ChartPeriod period) {
    if (period == state.period) return;
    emit(_compute(period));
  }

  void recompute() {
    if (!isClosed) emit(_compute(state.period));
  }

  VitalsChartState _compute(ChartPeriod period) {
    final view = _monitors.state.monitors[deviceId];
    final last = view?.deviceTimestamp ?? _history.lastTimestamp;
    final received = view?.receivedAt;
    // Device time "now": last device timestamp plus the local time elapsed
    // since it arrived. Immune to clock offset between phone and simulator.
    final end = last == null
        ? null
        : received == null
        ? last
        : last.add(clock.now().difference(received));
    if (end == null) {
      return VitalsChartState(period: period, revision: state.revision + 1);
    }
    final thresholds = view?.snapshot?.thresholds ?? const <ThresholdRule>[];
    SeriesData series(VitalParameter p) {
      final rules = thresholds.where((t) => t.parameter == p).toList();
      final s = _history.statistics(
        p,
        end: end,
        window: period.duration,
        isBreach: rules.isEmpty
            ? null
            : (v) => rules.any((r) => r.isBreachedBy(v)),
      );
      return SeriesData(
        points: _history.window(p, end: end, window: period.duration),
        stats: s.stats,
        breachTime: s.breachTime,
      );
    }

    return VitalsChartState(
      period: period,
      spo2: series(VitalParameter.spo2),
      temperature: series(VitalParameter.temperature),
      end: end,
      revision: state.revision + 1,
    );
  }

  @override
  Future<void> close() {
    _timer.cancel();
    return super.close();
  }
}
