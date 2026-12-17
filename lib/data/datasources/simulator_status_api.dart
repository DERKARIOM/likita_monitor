import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/monitor_snapshot.dart';

/// Read-only access to the simulator's `GET /monitors` status endpoint.
abstract interface class SimulatorStatusApi {
  /// Returns the current state of every monitor. Throws on any failure.
  Future<List<MonitorSnapshot>> fetchMonitors();
}

class HttpSimulatorStatusApi implements SimulatorStatusApi {
  HttpSimulatorStatusApi({required this.baseUri, HttpClient? httpClient})
    : _http = httpClient ?? (HttpClient()..connectionTimeout = _timeout);

  static const _timeout = Duration(seconds: 3);

  final Uri baseUri;
  final HttpClient _http;

  @override
  Future<List<MonitorSnapshot>> fetchMonitors() async {
    final request = await _http
        .getUrl(baseUri.resolve('/monitors'))
        .timeout(_timeout);
    final response = await request.close().timeout(_timeout);
    final body = await response
        .transform(utf8.decoder)
        .join()
        .timeout(_timeout);
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('GET /monitors returned ${response.statusCode}');
    }
    final decoded = jsonDecode(body);
    if (decoded is! List) {
      throw const FormatException('GET /monitors must return a list');
    }
    return [for (final item in decoded) MonitorSnapshot.fromJson(item)];
  }

  void close() => _http.close(force: true);
}
