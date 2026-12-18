# Likita Monitor

Android application (Flutter) that monitors, in real time, the vital signs
(SpO2 and body temperature) of five patients connected to the simulated
monitors provided by Likita Care. Technical test for the Flutter developer
position.

The app connects **directly** to the MQTT broker embedded in the simulator.
There is no backend. The user interface is in French; code, comments and
documentation are in English.

> All patient data shown by the app is **simulated** (the UI says so). No
> fictitious names, ages or beds are added: only the identifiers sent by the
> simulator (`PAT-0001`, `MON-001`...) are displayed.

## Screenshots

Taken on a Samsung Galaxy S10 (Android 12) connected to the official
simulator, with the current version of the app.

| Overview with alarms | Patient detail | Long press on the chart |
| --- | --- | --- |
| ![](docs/screenshots/overview-alarms.png) | ![](docs/screenshots/patient-detail.png) | ![](docs/screenshots/chart-long-press.png) |

| Probe disconnected | Alarms screen | Acknowledgement |
| --- | --- | --- |
| ![](docs/screenshots/technical-alarm.png) | ![](docs/screenshots/alarms-screen.png) | ![](docs/screenshots/acknowledge-modal.png) |

| Command confirmed | Threshold typed on the keyboard | Saved alarms, offline |
| --- | --- | --- |
| ![](docs/screenshots/command-confirmed.png) | ![](docs/screenshots/threshold-keyboard.png) | ![](docs/screenshots/offline-alarm-history.png) |

Notification when an alarm starts while the app is in the background:

![](docs/screenshots/background-notification.png)

A 3-minute demo video recorded on the same phone, with French subtitles, is
in [`demo/`](demo/README.md).

## Features

Mandatory scope (all implemented):

- **Monitor list** (Figma screen 1): the 5 patients with SpO2, temperature,
  monitor state, active alarm and its severity, time of last data, sequence
  number and lost messages. Patients in alarm are listed first. KPI tiles and
  filters (Tous / En alarme / Stables / Arrêtés) as in the mockup.
- **Patient detail** (Figma screen 2): big values, alarm banners, SpO2 and
  temperature charts with a **period selector (1 min / 15 min / 1 h)** and
  **long press on the curve** to read the exact time and value, threshold
  lines, min / max / mean / time outside thresholds, latest alarms.
- **Alarms**: an alarm published by the simulator appears immediately in the
  list and in the detail, with a **text label** (not only a color), and
  disappears when the simulator publishes `cleared` (paired by `alertId`).
  A disconnected probe is shown as "Capteur débranché", and the missing value
  is shown as "—", never as 0.
- **Commands** from the detail screen: set or remove each alarm threshold
  (±step buttons, or tap the value to type it on the numeric keyboard),
  start / stop data sending, enable / disable SpO2 and temperature, change
  the simulation scenario (demo helper). Each command shows an honest status:
  *Envoyée · vérification…*, *Confirmée par le simulateur*, *Envoyée, non
  confirmée*, *Envoyée, état non vérifiable* or *Échec : non connecté*.
- **Alarm sound**: `alarm-critical.wav` loops while a critical alarm is active
  and not acknowledged; `alarm-technical.wav` loops while a technical alarm is
  active; one track at a time, critical first. **"Couper le son 2 min"**
  stops the sound but keeps alarms visible; a new alarm restarts the sound
  immediately; when the 2 minutes end the sound resumes if still needed;
  the sound stops when alarms end. The sound state (active / muted with time
  left / which alarm) is **always visible** in a bar at the bottom of every
  screen.
- **Connection**: state shown in every app bar (Connecté / Connexion… /
  Reconnexion… / Déconnecté), automatic reconnection, generic French error
  message *« Un incident est survenu, réessayez plus tard ou contactez le
  support. »* with a manual retry.

Bonus items done:

- **Alarms screen** (Figma screen 3): active and ended alarms of the session,
  then the alarms saved by earlier sessions; filters; acknowledgement with
  the mockup's modal (reason + comment). For an alarm that was already
  active when the app connected, the simulator gives neither its start time
  nor its triggering value, so the app shows "avant la connexion", a minimum
  duration ("≥") and the live current value instead of inventing them.
- **Thresholds** editing (Figma screen 4 content) on the detail screen.
- **Lost message detection** from `sequence` (per monitor, shown on cards).
- **Local notification** (`flutter_local_notifications`) when an alarm starts
  while the app is in the background. It is removed when the alarm clears or
  when the app comes back to the foreground. The in-app sound keeps playing;
  the notification itself is silent to avoid two different sounds.
- **Offline alarm history**: the latest 50 alarms (with acknowledgement
  reason) are saved on the device (`shared_preferences`, JSON) and shown in
  the alarms screen under "Sessions précédentes", even when the broker is
  unreachable. They are read-only: their status is the one known when the
  app was closed, they never ring and cannot be acknowledged.

## Requirements

| Tool | Version used |
| --- | --- |
| Flutter | 3.47.2 (stable) |
| Dart | 3.13.2 |
| Java | 21 |
| Gradle (wrapper) | 9.3.1 |
| Docker | any recent version |
| Android | emulator API 36, or a physical device on the same network (tested on a Galaxy S10, Android 12) |
| Android SDK | platform 37 installed (`compileSdk 37`, see Known limitations) |

## Installation

```bash
git clone <repository-url>
cd "Likita Monitor"
flutter pub get
```

### Alarm sound files

The official `sons/` files from the brief were not available. `assets/sounds/`
contains **stand-in** sounds with the expected names (sources and licenses in
[`assets/sounds/README.md`](assets/sounds/README.md)):

```
assets/sounds/alarm-critical.wav   # electronic buzzer (BigSoundBank)
assets/sounds/alarm-technical.wav  # short beep (SFXMint)
```

To use the official files, overwrite these two files with the ones from
`sons/` and rebuild. If a file is missing, the app still runs, shows
*"Son indisponible"* in the sound bar, and alarms are visual only.

## Running the simulator

```bash
docker run -d --name vitals-simulator -p 1883:1883 -p 9001:9001 -p 8080:8080 \
  likitacare/vitals-monitor-simulator:1.0.0
curl http://localhost:8080/health
```

Ports: 1883 MQTT TCP (used by the app), 9001 MQTT WebSocket (unused),
8080 HTTP status (`/health`, `/monitors`).

## Running the Android application

Emulator (the host is reachable at `10.0.2.2`, which is the default):

```bash
flutter run
```

Physical device on the same Wi-Fi as the computer running Docker:

```bash
flutter run --dart-define=MQTT_HOST=192.168.1.20
```

Debug APK:

```bash
flutter build apk --debug
# build/app/outputs/flutter-apk/app-debug.apk
```

### Configuration

All settings are compile-time `--dart-define` values (`lib/core/config/app_config.dart`):

| Key | Default | Meaning |
| --- | --- | --- |
| `MQTT_HOST` | `10.0.2.2` | Broker host (also used for the status endpoint) |
| `MQTT_PORT` | `1883` | MQTT TCP port |
| `STATUS_PORT` | `8080` | Simulator HTTP status port |

No credentials are needed by the simulator, so none are stored.

## MQTT architecture and topics

Everything below was taken from the simulator image itself
(`/app/dist/simulator/*.js` and `*.d.ts`), not guessed.

| Topic | Direction | QoS used by the app | Payload |
| --- | --- | --- | --- |
| `monitors/+/vitals` | subscribe | 0 | `VitalsMessage`, every 200 ms per monitor (25 msg/s) |
| `monitors/+/alerts` | subscribe | 1 | `AlertMessage` (`raised` / `cleared`, same `alertId`) |
| `monitors/{deviceId}/commands` | publish | 1 | one of the 6 commands below |

Commands: `start`, `stop`, `set-parameters {spo2?, temperature?}`,
`set-threshold {parameter, operator, value}`,
`remove-threshold {parameter, operator}`, `set-scenario {scenario}`.

Important protocol facts that shaped the design:

1. **Alerts are not retained** (`retain: false` in `broker.service.js`). An
   alarm raised before the app connects (MON-002 is already below 90 % a few
   minutes after the simulator starts) would never be received. The app
   therefore reads the read-only `GET /monitors` endpoint on every
   (re)connection and every 15 s, and rebuilds such alarms from its
   `activeAlarms` keys (`spo2:lt`, `spo2:sensor`...). They are labelled
   "en cours avant la connexion" and are replaced by the live alarm when MQTT
   events arrive. Since the simulator gives neither their start time nor the
   triggering value, the app never invents them: it shows "avant la
   connexion", a minimum duration ("≥") and the current live value.
   The same reconciliation ends alarms whose `cleared` was
   missed while offline, or that the simulator dropped silently
   (`remove-threshold` deletes an active alarm without publishing `cleared`).
2. **No command acknowledgement exists.** A QoS 1 PUBACK only proves the
   broker received the command. The app only says "Confirmée" after
   `GET /monitors` shows the expected state (e.g. `running: false` after
   `stop`), polled at 0.4 s, 1 s and 2 s.
3. **`sequence` only increases when a message is published** (a stopped
   monitor does not advance it), so a jump means real loss. A lower number
   means the simulator restarted.
4. **Acknowledgement is local.** The brief requires the critical sound to stop
   when the alarm is acknowledged, but the simulator has no acknowledge
   command. Acknowledgement is stored in the app; it silences the alarm and
   never hides it. It is distinct from the temporary 2-minute mute.

## Project architecture

BLoC (Cubit) with a repository, organized by layer and feature:

```
lib/
├── app.dart                      # composition root, providers, lifecycle
├── main.dart
├── core/                         # config, theme, French strings, formatters, small widgets
├── data/
│   ├── datasources/
│   │   ├── mqtt_datasource.dart        # transport only: connect, raw strings, publish
│   │   └── simulator_status_api.dart   # GET /monitors
│   ├── models/                         # strict JSON parsing (VitalsMessage, AlertMessage, MonitorSnapshot)
│   └── repositories/monitoring_repository.dart  # parse, validate, route, send commands
├── domain/
│   ├── entities/                 # Alarm, ThresholdRule, MonitorCommand, enums with wire values
│   └── logic/                    # pure, unit-tested logic
│       ├── alarm_sound_policy.dart     # which single track must play
│       ├── sequence_tracker.dart       # lost message detection
│       └── vitals_history.dart         # ring buffer + downsampling for charts
└── features/
    ├── monitoring/   # MonitorsCubit, ConnectionCubit, SimulatorSync, overview page
    ├── patient_detail/  # VitalsChartCubit, CommandsCubit, detail page, chart, command panels
    └── alarms/       # AlarmsCubit, AlarmSoundCubit, audio player, notifications, saved history, alarms page, sound bar
```

Data flow:

```
MQTT broker ──► MqttClientDataSource ──► MonitoringRepository ──► MonitorsCubit ──► cards / detail
  (raw strings)                           (typed, validated)   ├─► AlarmsCubit ──► AlarmSoundCubit ──► AudioPlayer
                                                                └─ VitalsHistoryStore ──► VitalsChartCubit (2 Hz)
GET /monitors ──► SimulatorSync ──► MonitorsCubit (running, thresholds) + AlarmsCubit.reconcile

AlarmsCubit ──► BackgroundAlarmNotifications ──► system notification (app in background only)
            └─► AlarmHistoryRecorder ⇄ shared_preferences (latest 50 alarms, read back at startup)
```

## Technical decisions

- **Cubit over Bloc**: inputs are streams and a few user actions; events would
  add ceremony without value.
- **Transport separated from parsing**: `MqttDataSource` exposes raw strings,
  so the repository and every cubit are tested with a fake, no broker needed.
- **Reconnection**: until the first success, the data source retries with an
  exponential backoff (1 s → 15 s) using a fresh client. After that,
  `mqtt_client`'s auto-reconnect re-subscribes by itself and keeps the same
  `updates` stream, which is listened to exactly once: no duplicate
  subscriptions. A keep-alive of 10 s with a 5 s ping timeout detects
  half-open links.
- **QoS**: vitals at QoS 0 (a missing sample is replaced 200 ms later and is
  counted through `sequence`), alerts and commands at QoS 1.
- **Performance at 25 msg/s**: each message replaces one `MonitorView`;
  cards use `BlocSelector` on their own device id, so one message rebuilds
  one card. The list order only depends on ids, alarms and stopped monitors,
  not on values. Charts are recomputed by a cubit on a 500 ms timer, outside
  `build()`, from a typed-array ring buffer (1 h per monitor, constant
  memory) and downsampled to ~300 points with min/max buckets so that short
  desaturations stay visible. JSON parsing of these small payloads on the
  main isolate costs microseconds, so no isolate is used.
- **Strict parsing**: unknown enum values, wrong types, missing fields and
  topic/payload device mismatches are rejected and counted; the app never
  crashes on a malformed message. `null` measurements stay `null`.
- **Audio**: one `AudioPlayer`, every switch serialized through a future
  queue, Android audio attributes set to *alarm* usage so the alarm volume
  applies. The decision of what to play is a pure function, tested apart from
  the player.
- **Timestamps**: the device timestamp is kept and displayed; staleness uses
  the local reception time, so a clock offset between phone and simulator
  cannot mark a live monitor as stale.

## Trade-offs

- The HTTP status endpoint is used in addition to MQTT. It is part of the
  official simulator and is read-only, but a real monitor fleet would need an
  equivalent (retained state topics or an acknowledgement topic).
- Acknowledgement is local and anonymous (there is no user model). It is kept
  in the saved history for reading, but not re-applied after a restart: an
  alarm still active then is a new episode for the app and rings again until
  acknowledged.
- The technical sound also loops while the probe alarm is active (the brief
  does not say whether it should play once); a single beep is easy to miss.
- Chart history is in memory only (1 h per monitor) and lost on restart;
  only alarms are saved on the device.
- `shared_preferences` rather than `sqflite` for the saved alarms: 50 small
  records written as one JSON document need no queries or schema.
- Cleartext traffic is allowed in the Android manifest because the simulator
  only speaks plain MQTT/HTTP on a local network.

## Testing

```bash
flutter analyze
flutter test
```

68 tests, none of which needs Docker. They use payloads captured from the
real simulator and cover:

- parsing of vitals, alerts and `GET /monitors` (including `null` values and
  invalid payloads);
- repository routing, invalid JSON handling, exact command topic and payload;
- alarm lifecycle: `raised`, duplicate `raised`, `cleared` by `alertId`,
  acknowledgement, reconciliation with the simulator snapshot;
- sequence gap detection, duplicates and simulator restart;
- sound priority (critical before technical, single track), mute for
  2 minutes with resume, new alarm during mute, sound stop on clear and on
  acknowledgement (with `fake_async`);
- command confirmation states;
- history ring buffer, gaps and downsampling;
- a widget test of the overview: live values, text alarm label, ordering,
  sound bar, mute countdown and alarm removal on `cleared`;
- a widget test of the threshold editor: typed value, out-of-range refusal,
  and the exact `set-threshold` payload published; threshold input parsing;
- background notifications: only in background, once per episode (not again
  when a recovered alarm is replaced by the live one), removed on clear and
  on return to the app;
- saved alarm history: JSON round trip, invalid records skipped, nothing
  written before loading, cap of 50; a widget test of the history shown
  offline.

## Known limitations

- The official `sons/` audio files were not available; stand-in sounds are
  bundled instead (see `assets/sounds/README.md`).
- Background notifications and sound only work while the app process is
  alive. There is no foreground service, so Android may stop the process
  (and the MQTT connection) after some time in the background; nothing is
  notified after that.
- Saved alarms of earlier sessions are not updated: an alarm "active at
  closing" may have ended since. The live state comes back on reconnection.
- `compileSdk` is 37 because `flutter_local_notifications` requires it;
  `targetSdk` is unchanged.
- Only MQTT over TCP is implemented (WebSocket port 9001 is unused).

## Future improvements

- A foreground service to keep the MQTT connection, sound and notifications
  alive indefinitely in background (requires a persistent notification).
- User identity for acknowledgement traceability.
- Golden tests for the cards and a test of the real `MqttClientDataSource`
  against a local broker in CI.
- Tablet layout matching the web mockups (list and detail side by side).
