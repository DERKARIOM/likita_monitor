# AI usage

## Tools

- **Claude (Anthropic), through Claude Code** in the Claude desktop app, with
  access to the project folder, the terminal and the Docker simulator.
  Used as a pair-programmer: it proposed the architecture, wrote most of the
  first version of the code and tests, and ran `flutter analyze`,
  `flutter test` and the builds.

I reviewed the code, steered the priorities, and verified the behaviour on
the emulator and on my Samsung Galaxy S10 against the official simulator.

## What it was used for

1. **Reading the simulator.** Since `SIMULATEUR.md` was not available, I
   inspected the compiled JavaScript inside the Docker image
   (`docker exec vitals-simulator cat /app/dist/simulator/*.js`) and gave the
   output to the AI. Topics, payload interfaces, the six commands, default
   thresholds, hysteresis and scenarios were all taken from that code. The AI
   was explicitly told not to invent any topic, field or command.
2. **Architecture**: layered BLoC/Cubit structure, transport separated from
   parsing so message handling is testable without a broker.
3. **Implementation** of models, MQTT data source, repository, cubits,
   screens, chart, sound controller.
4. **Tests**: unit tests with payloads captured with `mosquitto_sub`, a widget
   test, `fake_async` tests for the 2-minute mute.
5. **Documentation**: first drafts of `README.md` and this file.

## Examples of suggestions that were corrected or rejected

### 1. "Alarms will arrive over MQTT" — corrected after reading the broker code

The first design assumed every alarm reaches the app as a `raised` message.
Reading `broker.service.js` showed the simulator publishes alerts with
`retain: false`. Consequence: an alarm already active when the app connects
(MON-002 goes below 90 % about three minutes after the simulator starts) is
never received, and the app would show SpO2 = 84 % with **no alarm**. Also,
`remove-threshold` deletes an active alarm in the simulator **without**
publishing `cleared`, which would leave a ghost alarm (and its sound) forever.

Fix: reconcile with the simulator's read-only `GET /monitors` endpoint
(`activeAlarms` keys such as `spo2:lt`) on every (re)connection and every
15 s. A timestamp guard prevents an older HTTP snapshot from overriding a
fresher MQTT event (`AlarmsCubit.reconcile`, tested).

### 2. "A QoS 1 publish means the command succeeded" — rejected

A suggestion was to show a command as successful once `publishMessage`
returned with QoS 1. That only proves the **broker** received the message
(PUBACK), not that the monitor applied it, and the brief explicitly forbids
claiming success without an acknowledgement. The final design distinguishes
*sent*, *confirmed* (the status endpoint shows the expected state),
*not confirmed*, *unverifiable* and *failed* (`CommandsCubit`, `isApplied`).

### 3. Floating-point threshold values — corrected

The threshold stepper first computed `38.5 + 0.1`, which would have sent
`38.600000000000001` to the simulator and displayed odd values. Values are
now rounded to the step precision before being sent.

### 4. A test that "proved" the wrong thing — corrected

The first mute test failed: the sound came back right after muting. The
cause was the test, not the feature: Bloc streams deliver state changes
asynchronously, so the alarm reached the sound controller *after* the mute
and was (correctly) treated as a "new alarm during the mute". The test was
fixed by flushing microtasks before muting, instead of changing the
production rule to make the test pass.

### 5. Widget test revealed a real layout bug

The widget test failed with a `RenderFlex overflowed` in the KPI tiles: they
used a fixed height. Rather than enlarging the test screen, the tiles were
changed to size themselves, which also fixes large system font sizes on a
real phone.

## What I checked myself

- Every MQTT topic, field and command against the simulator code.
- The application running on the device with the simulator: live values,
  alarms appearing and clearing, commands, reconnection after
  `docker restart vitals-simulator`.
- That I can explain each part of the code for the debrief.
