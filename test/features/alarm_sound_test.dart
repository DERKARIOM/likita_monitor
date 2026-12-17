import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/data/models/alert_message.dart';
import 'package:likita_monitor/domain/entities/alarm.dart';
import 'package:likita_monitor/domain/entities/vital_parameter.dart';
import 'package:likita_monitor/domain/logic/alarm_sound_policy.dart';
import 'package:likita_monitor/features/alarms/cubit/alarm_sound_cubit.dart';
import 'package:likita_monitor/features/alarms/cubit/alarms_cubit.dart';

import '../fixtures/fakes.dart';
import '../fixtures/messages.dart';

Alarm alarm({
  required String id,
  AlertType type = AlertType.threshold,
  AlertSeverity severity = AlertSeverity.critical,
  bool cleared = false,
  bool acknowledged = false,
}) => Alarm(
  alertId: id,
  deviceId: 'MON-001',
  patientId: 'PAT-0001',
  type: type,
  severity: severity,
  parameter: VitalParameter.spo2,
  operator: type == AlertType.threshold ? ThresholdOperator.lt : null,
  raisedAt: DateTime.utc(2026),
  message: '',
  clearedAt: cleared ? DateTime.utc(2026) : null,
  acknowledgement: acknowledged
      ? Acknowledgement(at: DateTime.utc(2026), reason: 'test')
      : null,
);

AlertMessage msg(String json, {String? id, String? state}) {
  final map = jsonDecode(json) as Map<String, Object?>;
  if (id != null) map['alertId'] = id;
  if (state != null) map['state'] = state;
  return AlertMessage.fromJson(map);
}

void main() {
  group('requiredSound (priority policy)', () {
    final critical = alarm(id: 'c');
    final technical = alarm(
      id: 't',
      type: AlertType.technical,
      severity: AlertSeverity.warning,
    );

    test(
      'no alarm, no sound',
      () => expect(requiredSound([]), AlarmSound.none),
    );
    test('technical alone plays technical', () {
      expect(requiredSound([technical]), AlarmSound.technical);
    });
    test('critical wins over technical, whatever the order', () {
      expect(requiredSound([technical, critical]), AlarmSound.critical);
      expect(requiredSound([critical, technical]), AlarmSound.critical);
    });
    test('acknowledged or cleared alarms are silent', () {
      expect(
        requiredSound([alarm(id: 'a', acknowledged: true), technical]),
        AlarmSound.technical,
      );
      expect(requiredSound([alarm(id: 'b', cleared: true)]), AlarmSound.none);
    });
  });

  group('AlarmSoundCubit', () {
    late StreamController<AlertMessage> alerts;
    late AlarmsCubit alarms;
    late FakeSoundPlayer player;
    late AlarmSoundCubit sound;

    void setUpCubits() {
      alerts = StreamController<AlertMessage>(sync: true);
      alarms = AlarmsCubit(alerts: alerts.stream);
      player = FakeSoundPlayer();
      sound = AlarmSoundCubit(alarms: alarms, player: player);
    }

    test('switches from technical to critical, one track at a time', () {
      fakeAsync((async) {
        setUpCubits();
        alerts.add(msg(technicalRaisedJson));
        async.flushMicrotasks();
        expect(player.current, AlarmSound.technical);
        alerts.add(msg(alertRaisedJson));
        async.flushMicrotasks();
        expect(player.current, AlarmSound.critical);
        expect(player.played, [AlarmSound.technical, AlarmSound.critical]);
        // Critical cleared: back to the still-active technical alarm.
        alerts.add(msg(alertClearedJson));
        async.flushMicrotasks();
        expect(player.current, AlarmSound.technical);
      });
    });

    test('stops when every alarm is cleared', () {
      fakeAsync((async) {
        setUpCubits();
        alerts
          ..add(msg(alertRaisedJson))
          ..add(msg(alertClearedJson));
        async.flushMicrotasks();
        expect(player.current, AlarmSound.none);
      });
    });

    test('mute silences for 2 minutes then resumes if still needed', () {
      fakeAsync((async) {
        setUpCubits();
        alerts.add(msg(alertRaisedJson));
        async.flushMicrotasks(); // Bloc streams deliver asynchronously.
        sound.mute();
        async.flushMicrotasks();
        expect(player.current, AlarmSound.none);
        expect(sound.state.isMuted, isTrue);
        expect(alarms.state.active, hasLength(1)); // alarm still displayed

        async.elapse(const Duration(seconds: 61));
        expect(sound.state.remaining.inSeconds, inInclusiveRange(58, 59));
        expect(player.current, AlarmSound.none);

        async.elapse(const Duration(seconds: 60));
        expect(sound.state.isMuted, isFalse);
        expect(player.current, AlarmSound.critical);
      });
    });

    test('a new alarm during the mute restarts the sound immediately', () {
      fakeAsync((async) {
        setUpCubits();
        alerts.add(msg(alertRaisedJson));
        async.flushMicrotasks(); // Bloc streams deliver asynchronously.
        sound.mute();
        async.elapse(const Duration(seconds: 10));
        alerts.add(msg(technicalRaisedJson));
        async.flushMicrotasks();
        expect(sound.state.isMuted, isFalse);
        expect(player.current, AlarmSound.critical); // priority kept
      });
    });

    test('mute ending with no alarm left stays silent', () {
      fakeAsync((async) {
        setUpCubits();
        alerts.add(msg(alertRaisedJson));
        async.flushMicrotasks(); // Bloc streams deliver asynchronously.
        sound.mute();
        alerts.add(msg(alertClearedJson));
        async.elapse(const Duration(minutes: 3));
        expect(player.current, AlarmSound.none);
      });
    });

    test('acknowledging the critical alarm stops its sound', () {
      fakeAsync((async) {
        setUpCubits();
        alerts.add(msg(alertRaisedJson));
        async.flushMicrotasks();
        alarms.acknowledge(alarms.state.active.keys.single, reason: 'ok');
        async.flushMicrotasks();
        expect(player.current, AlarmSound.none);
      });
    });
  });
}
