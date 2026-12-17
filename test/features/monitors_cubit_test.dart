import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/data/models/vitals_message.dart';
import 'package:likita_monitor/domain/logic/vitals_history.dart';
import 'package:likita_monitor/features/monitoring/cubit/monitors_cubit.dart';

import '../fixtures/messages.dart';

VitalsMessage vitals({int sequence = 1, Object? spo2 = 97}) {
  final m = jsonDecode(vitalsJson) as Map<String, Object?>;
  m['sequence'] = sequence;
  m['spo2'] = spo2 == null ? null : {'value': spo2, 'unit': '%'};
  return VitalsMessage.fromJson(m);
}

void main() {
  late StreamController<VitalsMessage> stream;
  late VitalsHistoryStore history;
  late MonitorsCubit cubit;

  setUp(() {
    stream = StreamController<VitalsMessage>(sync: true);
    history = VitalsHistoryStore();
    cubit = MonitorsCubit(vitals: stream.stream, history: history);
  });

  tearDown(() => cubit.close());

  test('updates the monitor with the latest values', () {
    stream.add(vitals(sequence: 1, spo2: 97));
    stream.add(vitals(sequence: 2, spo2: 95));
    final m = cubit.state.monitors['MON-001']!;
    expect(m.spo2, 95);
    expect(m.temperature, 36.8);
    expect(m.sequence, 2);
    expect(cubit.state.ids, ['MON-001']);
  });

  test('a null SpO2 replaces the previous value with null', () {
    stream.add(vitals(sequence: 1, spo2: 97));
    stream.add(vitals(sequence: 2, spo2: null));
    expect(cubit.state.monitors['MON-001']!.spo2, isNull);
  });

  test('counts lost messages from sequence gaps', () {
    stream.add(vitals(sequence: 1));
    stream.add(vitals(sequence: 5));
    expect(cubit.state.monitors['MON-001']!.missedMessages, 3);
  });

  test('duplicates are not stored twice in history', () {
    stream.add(vitals(sequence: 1));
    stream.add(vitals(sequence: 1));
    expect(history.of('MON-001').length, 1);
  });
}
