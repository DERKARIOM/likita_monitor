import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/domain/logic/sequence_tracker.dart';

void main() {
  test('detects gaps and counts missed messages', () {
    final t = SequenceTracker();
    expect(t.record(10), SequenceEvent.first);
    expect(t.record(11), SequenceEvent.inOrder);
    expect(t.record(15), SequenceEvent.gap);
    expect(t.lastGap, 3);
    expect(t.record(16), SequenceEvent.inOrder);
    expect(t.record(18), SequenceEvent.gap);
    expect(t.missedCount, 4);
  });

  test('ignores duplicates', () {
    final t = SequenceTracker()..record(5);
    expect(t.record(5), SequenceEvent.duplicate);
    expect(t.missedCount, 0);
  });

  test('a lower sequence means the simulator restarted', () {
    final t = SequenceTracker()
      ..record(100)
      ..record(103);
    expect(t.record(1), SequenceEvent.reset);
    expect(t.missedCount, 0);
    expect(t.record(2), SequenceEvent.inOrder);
  });
}
