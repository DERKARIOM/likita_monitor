# Demo video

[`likita-monitor-demo.mp4`](likita-monitor-demo.mp4) (3 min 44 s, 720×1720,
French subtitles).

## How it was recorded

- **Device:** Samsung Galaxy S10 (Android 12), debug build of the app.
- **Data:** the official simulator `likitacare/vitals-monitor-simulator:1.0.0`.
  Alarms and probe disconnections were triggered from the PC with
  `mosquitto_pub`, using the simulator's own commands (`set-threshold`,
  `set-scenario`). No data was faked.
- **Screen:** `adb shell screenrecord`, in six takes. Pauses while waiting for
  the simulator were cut.
- **Privacy:** the phone's home screen and the other apps' notifications are
  blurred.

## About the sound

`screenrecord` does not capture audio. The alarm sound in the video is
`assets/sounds/alarm-critical.wav`, the file the app plays. It was added
while editing, at the moments the app actually played it: these times come
from the phone's system log (Android `MediaPlayer` start and pause events of
the app). Sync was checked to within about 0.2 s, for example on the
"Couper le son 2 min" button. The technical beep does not play in the video:
during the take, a critical alarm was active whenever the probe was
disconnected, and the critical sound has priority.

## Scenes

| Time | Scene |
| --- | --- |
| 0:00 | Overview in real time; alarms already active, recovered at connection |
| 0:12 | Patient detail, period selector, long press on the chart |
| 0:31 | Alarms screen and acknowledgement (sound stops once all are acknowledged) |
| 1:06 | New critical alarm, "Couper le son 2 min" |
| 1:20 | New alarm during the mute restarts the sound |
| 1:30 | Probe disconnected (technical alert), `cleared` stops the sound |
| 1:49 | Threshold typed on the keyboard, stop / start, "Confirmée par le simulateur" |
| 2:35 | Broker stopped: reconnecting, then automatic reconnection |
| 3:02 | App in background: alarm sound and Android notification |
| 3:32 | App restarted without connection: saved alarms still readable |
