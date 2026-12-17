/// Realistic payloads, copied from messages observed with `mosquitto_sub`
/// on the official simulator image (likitacare/vitals-monitor-simulator:1.0.0).
library;

const vitalsJson = '''
{"deviceId":"MON-001","patientId":"PAT-0001","sequence":6735,
 "timestamp":"2026-12-17T21:47:57.141Z","scenario":"normal",
 "spo2":{"value":97,"unit":"%"},"temperature":{"value":36.8,"unit":"°C"}}
''';

const vitalsProbeOffJson = '''
{"deviceId":"MON-004","patientId":"PAT-0004","sequence":120,
 "timestamp":"2026-12-17T21:48:00.000Z","scenario":"sensor-disconnected",
 "spo2":null,"temperature":{"value":37.1,"unit":"°C"}}
''';

const alertRaisedJson = '''
{"alertId":"2989915f-fe91-406b-ae92-6ad8cc952b6c","deviceId":"MON-002",
 "patientId":"PAT-0002","timestamp":"2026-12-17T21:52:25.551Z",
 "type":"threshold","state":"raised","severity":"critical",
 "parameter":"spo2","operator":"lt","threshold":90,"value":89,
 "message":"SpO2 89 % < 90 %"}
''';

const alertClearedJson = '''
{"alertId":"2989915f-fe91-406b-ae92-6ad8cc952b6c","deviceId":"MON-002",
 "patientId":"PAT-0002","timestamp":"2026-12-17T21:55:10.000Z",
 "type":"threshold","state":"cleared","severity":"critical",
 "parameter":"spo2","operator":"lt","threshold":90,"value":91,
 "message":"SpO2 back to 91 %"}
''';

const technicalRaisedJson = '''
{"alertId":"b1f0c2a4-0000-4000-8000-000000000001","deviceId":"MON-004",
 "patientId":"PAT-0004","timestamp":"2026-12-17T21:48:00.000Z",
 "type":"technical","state":"raised","severity":"warning",
 "parameter":"spo2","value":null,"message":"SpO2 probe disconnected"}
''';

/// One element of `GET /monitors`.
const snapshotJson = '''
{"deviceId":"MON-002","patientId":"PAT-0002","running":true,
 "scenario":"desaturation","enabled":{"spo2":true,"temperature":true},
 "thresholds":[{"parameter":"spo2","operator":"lt","value":90},
   {"parameter":"temperature","operator":"lt","value":35},
   {"parameter":"temperature","operator":"gt","value":38.5}],
 "activeAlarms":["spo2:lt"],"sequence":1134}
''';
