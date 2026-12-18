/// Parses a threshold typed by the user (French decimal comma accepted).
///
/// Returns the value rounded to [decimals] places, or null when the text is
/// not a number or falls outside [min]..[max]. Rounding avoids sending
/// 30.000000000000004 to the simulator.
double? parseThresholdInput(
  String text, {
  required double min,
  required double max,
  required int decimals,
}) {
  final parsed = double.tryParse(text.trim().replaceAll(',', '.'));
  if (parsed == null || !parsed.isFinite) return null;
  final rounded = double.parse(parsed.toStringAsFixed(decimals));
  if (rounded < min || rounded > max) return null;
  return rounded;
}
