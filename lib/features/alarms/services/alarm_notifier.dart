import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../domain/entities/alarm.dart';
import '../widgets/alarm_texts.dart';

/// Shows system notifications for alarms.
abstract interface class AlarmNotifier {
  Future<void> init();
  Future<void> show(Alarm alarm);
  Future<void> cancel(Alarm alarm);
  Future<void> cancelAll();
}

/// [AlarmNotifier] backed by `flutter_local_notifications` (Android).
class LocalAlarmNotifier implements AlarmNotifier {
  LocalAlarmNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const _critical = AndroidNotificationDetails(
    'alarms_critical',
    'Alarmes critiques',
    channelDescription:
        'Alarme critique démarrée pendant que '
        "l'application est en arrière-plan",
    importance: Importance.max,
    priority: Priority.max,
    category: AndroidNotificationCategory.alarm,
    // The in-app alarm sound plays as well; the notification itself only
    // vibrates, to avoid two different sounds at once.
    playSound: false,
    ticker: 'Alarme critique',
  );

  static const _technical = AndroidNotificationDetails(
    'alarms_technical',
    'Alertes techniques',
    channelDescription:
        'Alerte technique (capteur) démarrée pendant que '
        "l'application est en arrière-plan",
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.status,
    playSound: false,
  );

  @override
  Future<void> init() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_alarm'),
        ),
      );
      // Runtime permission on Android 13+; no-op on older versions.
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      _ready = true;
    } on Exception catch (e) {
      // Notifications are a bonus: never block monitoring because of them.
      debugPrint('Notifications unavailable: $e');
    }
  }

  /// Stable id per alarm so a later cancel targets the right notification.
  static int idOf(Alarm a) => a.alertId.hashCode & 0x7fffffff;

  @override
  Future<void> show(Alarm a) async {
    if (!_ready) return;
    await _plugin.show(
      id: idOf(a),
      title: '${AlarmTexts.kind(a)} · Patient ${a.patientId}',
      body: '${AlarmTexts.title(a)} · Moniteur ${a.deviceId}',
      notificationDetails: NotificationDetails(
        android: a.isCritical ? _critical : _technical,
      ),
    );
  }

  @override
  Future<void> cancel(Alarm a) async {
    if (_ready) await _plugin.cancel(id: idOf(a));
  }

  @override
  Future<void> cancelAll() async {
    if (_ready) await _plugin.cancelAll();
  }
}
