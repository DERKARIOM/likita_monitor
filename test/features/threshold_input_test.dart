import 'package:flutter_test/flutter_test.dart';
import 'package:likita_monitor/features/patient_detail/logic/threshold_input.dart';

void main() {
  double? temp(String s) =>
      parseThresholdInput(s, min: 25, max: 45, decimals: 1);

  test('accepts French decimal comma and dot', () {
    expect(temp('30,5'), 30.5);
    expect(temp(' 30.5 '), 30.5);
    expect(temp('30'), 30.0);
  });

  test('rounds to the step precision', () {
    expect(temp('30,04'), 30.0);
    expect(parseThresholdInput('89.6', min: 50, max: 100, decimals: 0), 90);
  });

  test('rejects non-numbers and out-of-range values', () {
    expect(temp(''), isNull);
    expect(temp('abc'), isNull);
    expect(temp('24,9'), isNull);
    expect(temp('45,1'), isNull);
    expect(temp('NaN'), isNull);
  });
}
