import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/config/app_config.dart';
import 'core/strings.dart';
import 'core/theme/app_theme.dart';
import 'data/datasources/mqtt_datasource.dart';
import 'data/datasources/simulator_status_api.dart';
import 'data/repositories/alarm_history_storage.dart';
import 'data/repositories/monitoring_repository.dart';
import 'domain/logic/vitals_history.dart';
import 'features/alarms/cubit/alarm_sound_cubit.dart';
import 'features/alarms/cubit/alarms_cubit.dart';
import 'features/alarms/services/alarm_history_recorder.dart';
import 'features/alarms/services/alarm_notifier.dart';
import 'features/alarms/services/alarm_sound_player.dart';
import 'features/alarms/services/background_alarm_notifications.dart';
import 'features/alarms/widgets/alarm_sound_bar.dart';
import 'features/monitoring/cubit/connection_cubit.dart';
import 'features/monitoring/cubit/monitors_cubit.dart';
import 'features/monitoring/pages/overview_page.dart';
import 'features/monitoring/simulator_sync.dart';

/// Composition root: builds the object graph once and owns its lifecycle.
class LikitaMonitorApp extends StatefulWidget {
  const LikitaMonitorApp({
    super.key,
    this.repository,
    this.soundPlayer,
    this.historyStorage,
    this.notifier,
  });

  /// Injected in tests; built from [AppConfig] otherwise.
  final MonitoringRepository? repository;
  final AlarmSoundPlayer? soundPlayer;
  final AlarmHistoryStorage? historyStorage;
  final AlarmNotifier? notifier;

  @override
  State<LikitaMonitorApp> createState() => _LikitaMonitorAppState();
}

class _LikitaMonitorAppState extends State<LikitaMonitorApp> {
  late final MonitoringRepository _repository;
  late final VitalsHistoryStore _history;
  late final MonitorsCubit _monitors;
  late final AlarmsCubit _alarms;
  late final AlarmSoundCubit _sound;
  late final ConnectionCubit _connection;
  late final SimulatorSync _sync;
  late final AlarmHistoryRecorder _recorder;
  late final AlarmNotifier _notifier;
  late final BackgroundAlarmNotifications _notifications;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _repository =
        widget.repository ??
        MonitoringRepository(
          mqtt: MqttClientDataSource(
            host: AppConfig.mqttHost,
            port: AppConfig.mqttPort,
            subscriptions: MonitorTopics.subscriptions,
          ),
          statusApi: HttpSimulatorStatusApi(baseUri: AppConfig.statusBaseUri),
        );
    _history = VitalsHistoryStore();
    _monitors = MonitorsCubit(vitals: _repository.vitals, history: _history);
    _alarms = AlarmsCubit(alerts: _repository.alerts);
    _sound = AlarmSoundCubit(
      alarms: _alarms,
      player: widget.soundPlayer ?? AudioplayersAlarmSoundPlayer(),
    );
    _connection = ConnectionCubit(_repository);
    _sync = SimulatorSync(
      repository: _repository,
      monitors: _monitors,
      alarms: _alarms,
    );
    _recorder = AlarmHistoryRecorder(
      alarms: _alarms,
      storage: widget.historyStorage ?? SharedPrefsAlarmHistoryStorage(),
    );
    _notifier = widget.notifier ?? LocalAlarmNotifier();
    _notifications = BackgroundAlarmNotifications(
      alarms: _alarms,
      notifier: _notifier,
      initialState: WidgetsBinding.instance.lifecycleState,
    );
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    // Bonuses: neither may delay or break the live connection.
    _recorder.start();
    _notifier.init();
    _repository.connect();
  }

  void _onLifecycle(AppLifecycleState state) {
    _notifications.onLifecycleChanged(state);
    // Android may kill a background app without notice: save now.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _recorder.flush();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _notifications.dispose();
    _recorder.dispose();
    _sync.dispose();
    _sound.close();
    _connection.close();
    _alarms.close();
    _monitors.close();
    _repository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: _repository),
        RepositoryProvider.value(value: _history),
        RepositoryProvider.value(value: _sync),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _monitors),
          BlocProvider.value(value: _alarms),
          BlocProvider.value(value: _sound),
          BlocProvider.value(value: _connection),
        ],
        child: MaterialApp(
          title: AppStrings.appTitle,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          locale: const Locale('fr', 'FR'),
          supportedLocales: const [Locale('fr', 'FR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // The sound bar sits outside the Navigator so it stays visible on
          // every screen.
          builder: (context, child) => Column(
            children: [
              Expanded(
                // The bar below handles the bottom inset.
                child: MediaQuery.removePadding(
                  context: context,
                  removeBottom: true,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
              const AlarmSoundBar(),
            ],
          ),
          home: const OverviewPage(),
        ),
      ),
    );
  }
}
