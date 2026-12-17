import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../domain/entities/threshold_rule.dart';
import '../../../domain/entities/vital_parameter.dart';
import '../../../domain/logic/vitals_history.dart';
import '../../alarms/widgets/alarm_texts.dart';
import '../cubit/vitals_chart_cubit.dart';

/// Line chart of one parameter with threshold lines.
///
/// Long-press (and drag) on the curve shows the exact time and value of the
/// nearest point, as specified by the mockup.
class VitalChart extends StatefulWidget {
  const VitalChart({
    super.key,
    required this.parameter,
    required this.points,
    required this.period,
    required this.end,
    required this.thresholds,
  });

  final VitalParameter parameter;
  final List<ChartPoint> points;
  final ChartPeriod period;
  final DateTime? end;
  final List<ThresholdRule> thresholds;

  @override
  State<VitalChart> createState() => _VitalChartState();
}

class _VitalChartState extends State<VitalChart> {
  /// X (seconds from the right edge) held under the finger, if any.
  double? _heldX;

  bool get _isSpo2 => widget.parameter == VitalParameter.spo2;
  Color get _color => _isSpo2 ? AppColors.spo2 : AppColors.temperature;

  @override
  Widget build(BuildContext context) {
    final spots = [
      for (final p in widget.points)
        p.y == null ? FlSpot.nullSpot : FlSpot(p.x, p.y!),
    ];
    if (spots.every((s) => s.isNull())) {
      return const SizedBox(
        height: 160,
        child: Center(child: Text('Aucune mesure sur la période')),
      );
    }
    final (minY, maxY) = _range(spots);
    final bar = LineChartBarData(
      spots: spots,
      color: _color,
      barWidth: 2,
      isCurved: false,
      dotData: const FlDotData(show: false),
      showingIndicators: [?_heldIndex(spots)],
    );
    final held = _heldIndex(spots);
    final seconds = widget.period.duration.inSeconds.toDouble();

    return Semantics(
      label:
          'Courbe ${AlarmTexts.parameter(widget.parameter)} sur ${widget.period.label}. '
          'Appui long pour lire une valeur.',
      child: SizedBox(
        height: 180,
        child: LineChart(
          duration: Duration.zero, // live data: no implicit animation
          LineChartData(
            minX: -seconds,
            maxX: 0,
            minY: minY,
            maxY: maxY,
            clipData: const FlClipData.all(),
            lineBarsData: [bar],
            showingTooltipIndicators: held == null
                ? const []
                : [
                    ShowingTooltipIndicators([
                      LineBarSpot(bar, 0, spots[held]),
                    ]),
                  ],
            extraLinesData: ExtraLinesData(
              horizontalLines: [
                for (final t in widget.thresholds)
                  if (t.parameter == widget.parameter)
                    HorizontalLine(
                      y: t.value,
                      color: AppColors.critical.withValues(alpha: 0.8),
                      strokeWidth: 1.2,
                      dashArray: [6, 4],
                      label: HorizontalLineLabel(
                        show: true,
                        alignment: Alignment.topLeft,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.critical,
                        ),
                        labelResolver: (_) =>
                            'seuil ${t.operator.symbol} ${AlarmTexts.value(t.parameter, t.value)}',
                      ),
                    ),
              ],
            ),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: _isSpo2 ? 5 : 0.5,
              getDrawingHorizontalLine: (_) =>
                  const FlLine(color: AppColors.border, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 36,
                  interval: _isSpo2 ? 5 : 1,
                  getTitlesWidget: (v, meta) => SideTitleWidget(
                    meta: meta,
                    child: Text(
                      _isSpo2 ? v.toStringAsFixed(0) : v.toStringAsFixed(0),
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  interval: seconds / 4,
                  getTitlesWidget: (v, meta) => SideTitleWidget(
                    meta: meta,
                    child: Text(
                      _timeLabel(v),
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              handleBuiltInTouches: false,
              longPressDuration: const Duration(milliseconds: 300),
              touchCallback: _onTouch,
              getTouchedSpotIndicator: (barData, indexes) => [
                for (final _ in indexes)
                  TouchedSpotIndicatorData(
                    const FlLine(color: AppColors.navy, strokeWidth: 1),
                    FlDotData(
                      getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                        radius: 4,
                        color: _color,
                        strokeColor: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
              ],
              touchTooltipData: LineTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipColor: (_) => AppColors.navy,
                getTooltipItems: (touched) => [
                  for (final s in touched)
                    LineTooltipItem(
                      '${_clock(s.x, withSeconds: true)}\n'
                      '${AlarmTexts.parameter(widget.parameter)} '
                      '${AlarmTexts.value(widget.parameter, s.y)}'
                      '${_breachText(s.y)}',
                      const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _onTouch(FlTouchEvent event, LineTouchResponse? response) {
    if (event is FlLongPressStart || event is FlLongPressMoveUpdate) {
      final spot = response?.lineBarSpots?.firstOrNull;
      if (spot != null) setState(() => _heldX = spot.x);
    } else if (event is FlLongPressEnd ||
        event is FlPanEndEvent ||
        event is FlTapUpEvent) {
      if (_heldX != null) setState(() => _heldX = null);
    }
  }

  int? _heldIndex(List<FlSpot> spots) {
    final x = _heldX;
    if (x == null) return null;
    int? best;
    var bestDist = double.infinity;
    for (var i = 0; i < spots.length; i++) {
      if (spots[i].isNull()) continue;
      final d = (spots[i].x - x).abs();
      if (d < bestDist) {
        bestDist = d;
        best = i;
      }
    }
    return best;
  }

  String _breachText(double y) {
    for (final t in widget.thresholds) {
      if (t.parameter == widget.parameter && t.isBreachedBy(y)) {
        return '\nseuil ${t.operator.symbol} ${AlarmTexts.value(t.parameter, t.value)} franchi';
      }
    }
    return '';
  }

  (double, double) _range(List<FlSpot> spots) {
    var lo = double.infinity, hi = double.negativeInfinity;
    for (final s in spots) {
      if (s.isNull()) continue;
      lo = math.min(lo, s.y);
      hi = math.max(hi, s.y);
    }
    for (final t in widget.thresholds) {
      if (t.parameter != widget.parameter) continue;
      lo = math.min(lo, t.value);
      hi = math.max(hi, t.value);
    }
    if (_isSpo2) {
      return (((lo - 3) / 5).floorToDouble() * 5, 100);
    }
    return ((lo - 0.5).floorToDouble(), (hi + 0.5).ceilToDouble());
  }

  String _timeLabel(double x) {
    if (x.abs() < 0.001) return 'maint.';
    return _clock(x, withSeconds: widget.period == ChartPeriod.oneMinute);
  }

  String _clock(double x, {required bool withSeconds}) {
    final end = widget.end;
    if (end == null) return '${x.round()} s';
    final t = end.add(Duration(milliseconds: (x * 1000).round())).toLocal();
    return DateFormat(withSeconds ? 'HH:mm:ss' : 'HH:mm').format(t);
  }
}
