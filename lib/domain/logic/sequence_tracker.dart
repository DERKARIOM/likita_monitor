/// Outcome of recording one sequence number.
enum SequenceEvent {
  /// First message seen for this monitor.
  first,

  /// Exactly the next expected number.
  inOrder,

  /// One or more numbers were skipped: messages were lost.
  gap,

  /// Same number as the previous message: a duplicate to ignore.
  duplicate,

  /// Lower than the previous number: the simulator was restarted.
  reset,
}

/// Detects lost messages from the per-monitor `sequence` counter.
///
/// The simulator increments `sequence` only when it actually publishes
/// (a stopped monitor does not advance it), so a jump really means loss.
class SequenceTracker {
  int? _last;
  int _missed = 0;
  int _lastGap = 0;

  int? get lastSequence => _last;

  /// Total messages missed since tracking started (or since the last reset).
  int get missedCount => _missed;

  /// Size of the most recent gap (0 if the last event was not a gap).
  int get lastGap => _lastGap;

  SequenceEvent record(int sequence) {
    final last = _last;
    _lastGap = 0;
    if (last == null) {
      _last = sequence;
      return SequenceEvent.first;
    }
    if (sequence == last) return SequenceEvent.duplicate;
    if (sequence < last) {
      _last = sequence;
      _missed = 0;
      return SequenceEvent.reset;
    }
    _last = sequence;
    if (sequence == last + 1) return SequenceEvent.inOrder;
    _lastGap = sequence - last - 1;
    _missed += _lastGap;
    return SequenceEvent.gap;
  }
}
