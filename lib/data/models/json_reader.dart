/// Small strict helpers to read untrusted JSON maps.
///
/// Every helper throws a [FormatException] naming the faulty field, so the
/// repository can drop the message and keep running.
library;

Map<String, Object?> asJsonObject(Object? raw) {
  if (raw is Map<String, Object?>) return raw;
  if (raw is Map) return raw.cast<String, Object?>();
  throw const FormatException('Payload must be a JSON object');
}

String readString(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v is String && v.isNotEmpty) return v;
  throw FormatException('"$key" must be a non-empty string');
}

int readInt(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v is int) return v;
  throw FormatException('"$key" must be an integer');
}

double readDouble(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v is num && v.isFinite) return v.toDouble();
  throw FormatException('"$key" must be a number');
}

/// Reads a nullable number: absent and `null` both give null, never 0.
double? readNullableDouble(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v == null) return null;
  if (v is num && v.isFinite) return v.toDouble();
  throw FormatException('"$key" must be a number or null');
}

bool readBool(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v is bool) return v;
  throw FormatException('"$key" must be a boolean');
}

/// Reads an ISO-8601 timestamp and keeps it in UTC.
DateTime readTimestamp(Map<String, Object?> json, String key) {
  final v = readString(json, key);
  final parsed = DateTime.tryParse(v);
  if (parsed == null) throw FormatException('"$key" is not a valid timestamp');
  return parsed.toUtc();
}
