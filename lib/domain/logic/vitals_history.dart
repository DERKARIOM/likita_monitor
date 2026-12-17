import 'dart:math' as math;
import 'dart:typed_data';

import '../entities/vital_parameter.dart';

/// One point of a chart: [x] in seconds relative to the window's right edge
/// (so it is <= 0), [y] null for a gap (no measurement).
class ChartPoint {
  const ChartPoint(this.x, this.y);
  final double x;
  final double? y;
}

/// Summary of one parameter over a window.
class SeriesStats {
  const SeriesStats({this.min, this.max, this.mean, this.samples = 0});
  final double? min;
  final double? max;
  final double? mean;
  final int samples;
}

/// Fixed-capacity in-memory history of one monitor.
///
/// Stored in typed arrays used as a ring buffer: constant memory, no
/// per-sample allocation, O(1) append. A null measurement is stored as NaN
/// and comes back as a gap, never as 0.
class VitalsHistory {
  VitalsHistory({this.capacity = defaultCapacity})
    : _time = Int64List(capacity),
      _spo2 = Float64List(capacity),
      _temp = Float64List(capacity);

  /// One hour at the simulator's 5 samples per second.
  static const defaultCapacity = 3600 * 5;

  final int capacity;
  final Int64List _time;
  final Float64List _spo2;
  final Float64List _temp;
  int _start = 0;
  int _length = 0;

  int get length => _length;
  bool get isEmpty => _length == 0;

  DateTime? get lastTimestamp => _length == 0
      ? null
      : DateTime.fromMillisecondsSinceEpoch(
          _time[_index(_length - 1)],
          isUtc: true,
        );

  int _index(int i) => (_start + i) % capacity;

  void add(DateTime timestamp, double? spo2, double? temperature) {
    final ms = timestamp.millisecondsSinceEpoch;
    // Ignore out-of-order samples: the buffer must stay sorted by time.
    if (_length > 0 && ms < _time[_index(_length - 1)]) return;
    final int slot;
    if (_length < capacity) {
      slot = _index(_length);
      _length++;
    } else {
      slot = _start;
      _start = (_start + 1) % capacity;
    }
    _time[slot] = ms;
    _spo2[slot] = spo2 ?? double.nan;
    _temp[slot] = temperature ?? double.nan;
  }

  Float64List _values(VitalParameter p) =>
      p == VitalParameter.spo2 ? _spo2 : _temp;

  /// First logical index whose time is >= [ms] (binary search).
  int _lowerBound(int ms) {
    var lo = 0, hi = _length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_time[_index(mid)] < ms) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// Points of [parameter] between `end - window` and [end].
  ///
  /// When there are more samples than [maxPoints], samples are grouped in
  /// buckets and each bucket keeps its min and its max, so short dips and
  /// peaks (the clinically relevant part) stay visible.
  /// A gap longer than [gapThreshold] between samples breaks the line.
  List<ChartPoint> window(
    VitalParameter parameter, {
    required DateTime end,
    required Duration window,
    int maxPoints = 300,
    Duration gapThreshold = const Duration(seconds: 2),
  }) {
    final endMs = end.millisecondsSinceEpoch;
    final startMs = endMs - window.inMilliseconds;
    final from = _lowerBound(startMs);
    final count = _length - from;
    if (count <= 0) return const [];
    final values = _values(parameter);
    double x(int ms) => (ms - endMs) / 1000.0;

    final points = <ChartPoint>[];
    final gapMs = gapThreshold.inMilliseconds;
    int? previousMs;

    void push(int ms, double v) {
      if (previousMs != null && ms - previousMs! > gapMs) {
        points.add(ChartPoint(x(previousMs! + 1), null));
      }
      points.add(ChartPoint(x(ms), v.isNaN ? null : v));
      previousMs = ms;
    }

    if (count <= maxPoints) {
      for (var i = from; i < _length; i++) {
        final k = _index(i);
        push(_time[k], values[k]);
      }
      return points;
    }

    final buckets = math.max(1, maxPoints ~/ 2);
    final perBucket = count / buckets;
    for (var b = 0; b < buckets; b++) {
      final s = from + (b * perBucket).floor();
      final e = math.min(_length, from + ((b + 1) * perBucket).floor());
      if (s >= e) continue;
      var minV = double.infinity, maxV = double.negativeInfinity;
      var minMs = 0, maxMs = 0;
      var any = false;
      for (var i = s; i < e; i++) {
        final k = _index(i);
        final v = values[k];
        if (v.isNaN) continue;
        any = true;
        if (v < minV) {
          minV = v;
          minMs = _time[k];
        }
        if (v > maxV) {
          maxV = v;
          maxMs = _time[k];
        }
      }
      if (!any) {
        push(_time[_index(s)], double.nan);
        continue;
      }
      if (minMs <= maxMs) {
        push(minMs, minV);
        if (maxMs != minMs) push(maxMs, maxV);
      } else {
        push(maxMs, maxV);
        push(minMs, minV);
      }
    }
    return points;
  }

  /// Statistics and time spent breaching [isBreach] over the window.
  ({SeriesStats stats, Duration breachTime}) statistics(
    VitalParameter parameter, {
    required DateTime end,
    required Duration window,
    bool Function(double value)? isBreach,
  }) {
    final endMs = end.millisecondsSinceEpoch;
    final from = _lowerBound(endMs - window.inMilliseconds);
    final values = _values(parameter);
    var n = 0;
    var sum = 0.0;
    var minV = double.infinity, maxV = double.negativeInfinity;
    var breachMs = 0;
    for (var i = from; i < _length; i++) {
      final k = _index(i);
      final v = values[k];
      if (v.isNaN) continue;
      n++;
      sum += v;
      minV = math.min(minV, v);
      maxV = math.max(maxV, v);
      if (isBreach != null && isBreach(v) && i + 1 < _length) {
        // Credit the interval until the next sample, capped at 1 s.
        final dt = _time[_index(i + 1)] - _time[k];
        breachMs += math.min(dt, 1000);
      }
    }
    return (
      stats: n == 0
          ? const SeriesStats()
          : SeriesStats(min: minV, max: maxV, mean: sum / n, samples: n),
      breachTime: Duration(milliseconds: breachMs),
    );
  }
}

/// Histories of all monitors, created lazily.
class VitalsHistoryStore {
  final _byDevice = <String, VitalsHistory>{};

  VitalsHistory of(String deviceId) =>
      _byDevice.putIfAbsent(deviceId, VitalsHistory.new);
}
