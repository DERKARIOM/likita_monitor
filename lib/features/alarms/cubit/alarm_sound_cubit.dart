import 'dart:async';

import 'package:clock/clock.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/alarm.dart';
import '../../../domain/logic/alarm_sound_policy.dart';
import '../services/alarm_sound_player.dart';
import 'alarms_cubit.dart';

class AlarmSoundState extends Equatable {
  const AlarmSoundState({
    this.required = AlarmSound.none,
    this.mutedUntil,
    this.remaining = Duration.zero,
    this.missing = const {},
  });

  /// What the alarms ask for, before muting.
  final AlarmSound required;

  /// Set while the 2-minute mute is running.
  final DateTime? mutedUntil;
  final Duration remaining;

  /// Sounds whose file is not bundled (shown as a warning).
  final Set<AlarmSound> missing;

  bool get isMuted => mutedUntil != null;

  /// What is actually playing.
  AlarmSound get audible => isMuted ? AlarmSound.none : required;

  @override
  List<Object?> get props => [required, mutedUntil, remaining, missing];
}

/// Drives the alarm sound from the alarm list and the mute button.
///
/// Rules (from the brief):
/// - one track at a time, critical before technical;
/// - "Couper le son 2 min" stops the sound but not the alarms;
/// - a new alarm needing sound cancels the mute immediately;
/// - when the mute expires the sound resumes if still needed;
/// - when every alarm is cleared (or acknowledged) the sound stops.
class AlarmSoundCubit extends Cubit<AlarmSoundState> {
  AlarmSoundCubit({
    required AlarmsCubit alarms,
    required AlarmSoundPlayer player,
  }) : _player = player,
       super(const AlarmSoundState()) {
    _onAlarms(alarms.state);
    _sub = alarms.stream.listen(_onAlarms);
    unawaited(
      player.missingSounds().then((m) {
        if (!isClosed) emit(_copy(missing: m));
      }),
    );
  }

  static const muteDuration = Duration(minutes: 2);

  final AlarmSoundPlayer _player;
  late final StreamSubscription<AlarmsState> _sub;
  Timer? _ticker;

  /// Alarms that were already asking for sound, to detect *new* ones.
  Set<String> _sounding = {};
  AlarmSound _lastAudible = AlarmSound.none;

  void _onAlarms(AlarmsState alarms) {
    final sounding = <String>{
      for (final a in alarms.active.values)
        if (soundFor(a) != AlarmSound.none) a.alertId,
    };
    final hasNew = sounding.difference(_sounding).isNotEmpty;
    _sounding = sounding;
    final required = requiredSound(alarms.active.values);

    if (state.isMuted && hasNew) {
      _ticker?.cancel();
      emit(_copy(required: required, unmute: true));
    } else {
      emit(_copy(required: required));
    }
    _sync();
  }

  /// Starts (or restarts) the 2-minute mute.
  void mute() {
    final until = clock.now().add(muteDuration);
    emit(_copy(mutedUntil: until, remaining: muteDuration));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _sync();
  }

  /// Ends the mute early.
  void unmute() {
    _ticker?.cancel();
    emit(_copy(unmute: true));
    _sync();
  }

  void _tick() {
    final until = state.mutedUntil;
    if (until == null) return;
    final left = until.difference(clock.now());
    if (left <= Duration.zero) {
      unmute();
    } else {
      emit(_copy(remaining: left));
    }
  }

  void _sync() {
    final audible = state.audible;
    if (audible == _lastAudible) return;
    _lastAudible = audible;
    unawaited(_player.play(audible));
  }

  AlarmSoundState _copy({
    AlarmSound? required,
    DateTime? mutedUntil,
    Duration? remaining,
    Set<AlarmSound>? missing,
    bool unmute = false,
  }) => AlarmSoundState(
    required: required ?? state.required,
    mutedUntil: unmute ? null : (mutedUntil ?? state.mutedUntil),
    remaining: unmute ? Duration.zero : (remaining ?? state.remaining),
    missing: missing ?? state.missing,
  );

  @override
  Future<void> close() async {
    _ticker?.cancel();
    await _sub.cancel();
    await _player.play(AlarmSound.none);
    return super.close();
  }
}

/// Convenience for UI: alarms of one device sorted by importance.
List<Alarm> sortByImportance(Iterable<Alarm> alarms) =>
    alarms.toList()..sort((a, b) {
      final s = soundFor(b).index.compareTo(soundFor(a).index);
      if (s != 0) return s;
      final c = (b.isCritical ? 1 : 0).compareTo(a.isCritical ? 1 : 0);
      if (c != 0) return c;
      return b.raisedAt.compareTo(a.raisedAt);
    });
