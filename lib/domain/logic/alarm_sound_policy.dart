import '../entities/alarm.dart';

/// The sound that should be heard. Order matters: higher index wins.
enum AlarmSound { none, technical, critical }

/// Pure rule deciding which single track must play for a set of alarms.
///
/// - An active, unacknowledged critical alarm requires the critical sound.
/// - Otherwise an active, unacknowledged technical alarm requires the
///   technical sound.
/// - Critical always wins, and only one track is ever selected.
///
/// Muting is applied on top of this by the sound controller; acknowledging
/// is modelled here because it is a clinical decision attached to the alarm.
AlarmSound requiredSound(Iterable<Alarm> alarms) {
  var result = AlarmSound.none;
  for (final alarm in alarms) {
    final sound = soundFor(alarm);
    if (sound.index > result.index) {
      result = sound;
      if (result == AlarmSound.critical) break;
    }
  }
  return result;
}

/// Sound a single alarm asks for, ignoring every other alarm.
AlarmSound soundFor(Alarm alarm) {
  if (!alarm.isActive || alarm.isAcknowledged) return AlarmSound.none;
  if (alarm.isCritical) return AlarmSound.critical;
  if (alarm.isTechnical) return AlarmSound.technical;
  return AlarmSound.none;
}
