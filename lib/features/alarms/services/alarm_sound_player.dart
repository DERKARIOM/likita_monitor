import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../domain/logic/alarm_sound_policy.dart';

/// Plays at most one looping alarm track at a time.
abstract interface class AlarmSoundPlayer {
  /// Switches to [sound] (stopping whatever was playing). `none` stops.
  Future<void> play(AlarmSound sound);

  /// Sounds whose audio file is missing from the app bundle.
  Future<Set<AlarmSound>> missingSounds();

  Future<void> dispose();
}

/// Asset paths of the two files provided with the brief (`sons/`).
abstract final class AlarmSoundAssets {
  static const critical = 'sounds/alarm-critical.wav';
  static const technical = 'sounds/alarm-technical.wav';

  static String? of(AlarmSound s) => switch (s) {
    AlarmSound.critical => critical,
    AlarmSound.technical => technical,
    AlarmSound.none => null,
  };
}

/// [AlarmSoundPlayer] using a single `audioplayers` instance.
///
/// All operations go through a queue so that fast alarm changes can never
/// start two tracks concurrently.
class AudioplayersAlarmSoundPlayer implements AlarmSoundPlayer {
  AudioplayersAlarmSoundPlayer() {
    // Use the alarm audio stream on Android so the volume of alarms (not
    // media) applies, and request focus so other audio is interrupted.
    unawaited(
      _player
          .setAudioContext(
            AudioContext(
              android: const AudioContextAndroid(
                contentType: AndroidContentType.sonification,
                usageType: AndroidUsageType.alarm,
                audioFocus: AndroidAudioFocus.gainTransient,
              ),
            ),
          )
          .catchError((Object e) => debugPrint('Audio context error: $e')),
    );
  }

  final AudioPlayer _player = AudioPlayer(playerId: 'likita-alarm');
  Future<void> _queue = Future.value();
  AlarmSound _current = AlarmSound.none;

  @override
  Future<void> play(AlarmSound sound) {
    _queue = _queue.then((_) => _switchTo(sound)).catchError((Object e) {
      debugPrint('Alarm sound error: $e');
      _current = AlarmSound.none;
    });
    return _queue;
  }

  Future<void> _switchTo(AlarmSound sound) async {
    if (sound == _current) return;
    await _player.stop();
    _current = AlarmSound.none;
    final asset = AlarmSoundAssets.of(sound);
    if (asset == null) return;
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.play(AssetSource(asset));
    _current = sound;
  }

  @override
  Future<Set<AlarmSound>> missingSounds() async {
    final missing = <AlarmSound>{};
    for (final s in [AlarmSound.critical, AlarmSound.technical]) {
      try {
        await rootBundle.load('assets/${AlarmSoundAssets.of(s)}');
      } catch (_) {
        missing.add(s);
      }
    }
    return missing;
  }

  @override
  Future<void> dispose() async {
    await _queue;
    await _player.dispose();
  }
}
