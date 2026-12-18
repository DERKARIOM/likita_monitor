import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/data/models/alarm_json.dart';
import 'package:likita_monitor/data/models/alert_message.dart';
import 'package:likita_monitor/data/repositories/alarm_history_storage.dart';
import 'package:likita_monitor/domain/entities/alarm.dart';
import 'package:likita_monitor/domain/entities/vital_parameter.dart';
import 'package:likita_monitor/features/alarms/cubit/alarms_cubit.dart';
import 'package:likita_monitor/features/alarms/services/alarm_history_recorder.dart';

import '../fixtures/fakes.dart';
import '../fixtures/messages.dart';

AlertMessage alert(String json) => AlertMessage.fromJson(jsonDecode(json));

Alarm storedAlarm(String id, {DateTime? clearedAt}) => Alarm(
  alertId: id,
  deviceId: 'MON-001',
  patientId: 'PAT-0001',
  type: AlertType.threshold,
  severity: AlertSeverity.critical,
  parameter: VitalParameter.spo2,
  operator: ThresholdOperator.lt,
  threshold: 90,
  value: 86,
  message: 'SpO2 below threshold',
  raisedAt: DateTime.utc(2026, 12, 17, 20),
  clearedAt: clearedAt,
);

void main() {
  group('AlarmJson', () {
    test('round-trips every field, acknowledgement included', () {
      final a = storedAlarm('a1', clearedAt: DateTime.utc(2026, 12, 17, 20, 5))
          .copyWith(
            acknowledgement: Acknowledgement(
              at: DateTime.utc(2026, 12, 17, 20, 1),
              reason: 'Capteur repositionné ou remplacé',
              comment: 'ok',
            ),
          );
      final back = AlarmJson.decode(
        jsonDecode(jsonEncode(AlarmJson.encode(a))),
      );
      expect(back, a);
    });

    test('a technical alarm without operator or value round-trips', () {
      final a = Alarm(
        alertId: 't1',
        deviceId: 'MON-004',
        patientId: 'PAT-0004',
        type: AlertType.technical,
        severity: AlertSeverity.warning,
        parameter: VitalParameter.spo2,
        message: 'SpO2 probe disconnected',
        raisedAt: DateTime.utc(2026, 12, 17, 20),
        origin: AlarmOrigin.recovered,
      );
      expect(AlarmJson.decode(AlarmJson.encode(a)), a);
    });

    test('an invalid stored record is skipped, the others are kept', () {
      final raw = jsonEncode({
        'version': AlarmJson.version,
        'alarms': [
          AlarmJson.encode(storedAlarm('ok')),
          {'alertId': 'broken'},
        ],
      });
      expect(decodeHistory(raw).map((a) => a.alertId), ['ok']);
    });

    test('data from another format version is ignored', () {
      expect(decodeHistory('{"version":999,"alarms":[]}'), isEmpty);
      expect(decodeHistory('[]'), isEmpty);
    });
  });

  group('AlarmHistoryRecorder', () {
    late StreamController<AlertMessage> alerts;
    late AlarmsCubit cubit;

    setUp(() {
      alerts = StreamController<AlertMessage>(sync: true);
      cubit = AlarmsCubit(alerts: alerts.stream);
    });

    tearDown(() async {
      await cubit.close();
      await alerts.close();
    });

    test(
      'shows the saved alarms as read-only previous-session alarms',
      () async {
        final storage = FakeAlarmHistoryStorage([storedAlarm('old')]);
        await AlarmHistoryRecorder(alarms: cubit, storage: storage).start();

        expect(cubit.state.previous.single.alertId, 'old');
        // Not active: they must not ring or be counted as current alarms.
        expect(cubit.state.active, isEmpty);
        expect(cubit.state.criticalCount, 0);
      },
    );

    test(
      'saves this session first, then earlier ones, after the debounce',
      () async {
        final storage = FakeAlarmHistoryStorage([storedAlarm('old')]);
        final recorder = AlarmHistoryRecorder(
          alarms: cubit,
          storage: storage,
          debounce: const Duration(milliseconds: 10),
        );
        await recorder.start();
        expect(storage.saves, 0, reason: 'loading alone writes nothing');

        alerts.add(alert(alertRaisedJson));
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(storage.saves, 1);
        expect(storage.stored.map((a) => a.alertId), [
          '2989915f-fe91-406b-ae92-6ad8cc952b6c',
          'old',
        ]);
        await recorder.dispose();
      },
    );

    test('keeps at most ${AlarmHistoryRecorder.maxStored} alarms', () {
      final state = AlarmsState(
        previous: [
          for (var i = 0; i < AlarmHistoryRecorder.maxStored + 10; i++)
            storedAlarm('a$i'),
        ],
      );
      final stored = AlarmHistoryRecorder.toStore(state);
      expect(stored, hasLength(AlarmHistoryRecorder.maxStored));
      expect(stored.first.alertId, 'a0');
    });

    test('flush writes immediately (app sent to the background)', () async {
      final storage = FakeAlarmHistoryStorage();
      final recorder = AlarmHistoryRecorder(
        alarms: cubit,
        storage: storage,
        debounce: const Duration(hours: 1),
      );
      await recorder.start();
      alerts.add(alert(alertRaisedJson));
      await Future<void>.delayed(Duration.zero);
      await recorder.flush();
      expect(storage.stored, hasLength(1));
      await recorder.dispose();
    });
  });
}
