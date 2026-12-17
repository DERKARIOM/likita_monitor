import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/domain/entities/vital_parameter.dart';
import 'package:likita_monitor/domain/logic/vitals_history.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 17, 22);
  DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

  test('ring buffer keeps only the most recent samples', () {
    final h = VitalsHistory(capacity: 3);
    for (var i = 0; i < 5; i++) {
      h.add(at(i * 200), 90.0 + i, 37);
    }
    expect(h.length, 3);
    final pts = h.window(
      VitalParameter.spo2,
      end: at(800),
      window: const Duration(seconds: 10),
    );
    expect(pts.map((p) => p.y), [92, 93, 94]);
  });

  test('null measurements become gaps, not zeros', () {
    final h = VitalsHistory()
      ..add(at(0), 97, 37)
      ..add(at(200), null, 37)
      ..add(at(400), 96, 37);
    final pts = h.window(
      VitalParameter.spo2,
      end: at(400),
      window: const Duration(minutes: 1),
    );
    expect(pts.map((p) => p.y), [97, null, 96]);
    final stats = h.statistics(
      VitalParameter.spo2,
      end: at(400),
      window: const Duration(minutes: 1),
    );
    expect(stats.stats.min, 96);
    expect(stats.stats.samples, 2);
  });

  test('downsampling keeps the extremes', () {
    final h = VitalsHistory();
    for (var i = 0; i < 1000; i++) {
      h.add(at(i * 200), i == 500 ? 80 : 97, 37);
    }
    final pts = h.window(
      VitalParameter.spo2,
      end: at(999 * 200),
      window: const Duration(hours: 1),
      maxPoints: 100,
    );
    expect(pts.length, lessThanOrEqualTo(100));
    expect(pts.map((p) => p.y), contains(80));
  });

  test('only the requested window is returned, x relative to the end', () {
    final h = VitalsHistory();
    for (var i = 0; i < 600; i++) {
      h.add(at(i * 200), 97, 37); // 2 minutes of data
    }
    final pts = h.window(
      VitalParameter.spo2,
      end: at(599 * 200),
      window: const Duration(minutes: 1),
      maxPoints: 1000,
    );
    expect(pts.first.x, greaterThanOrEqualTo(-60));
    expect(pts.last.x, 0);
    expect(pts, hasLength(301)); // 60 s at 5 Hz, both ends included
  });
}
