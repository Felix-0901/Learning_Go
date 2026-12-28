import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/dates.dart';
import '../features/settings/state/settings_controller.dart';
import '../features/timer/state/timer_controller.dart';
import '../features/voice/domain/audio_playback.dart';
import 'app_dependencies.dart';
import 'app_shell.dart';

final appMessengerKey = GlobalKey<ScaffoldMessengerState>();

class LearningGoApp extends StatefulWidget {
  const LearningGoApp(this.dependencies, {super.key, this.home});

  final AppDependencies dependencies;

  /// 測試單一頁面時取代主畫面。
  final Widget? home;

  @override
  State<LearningGoApp> createState() => _LearningGoAppState();
}

class _LearningGoAppState extends State<LearningGoApp> {
  late final AppLifecycleListener _lifecycle;
  FinishedSession? _announced;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(widget.dependencies.onResume()),
    );
    widget.dependencies.timer.addListener(_onTimerChanged);
  }

  /// 倒數結束時震動一次，不論目前停在哪個畫面。
  void _onTimerChanged() {
    final finished = widget.dependencies.timer.finished;
    if (finished != null && finished != _announced) {
      HapticFeedback.heavyImpact();
    }
    _announced = finished;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    widget.dependencies.timer.removeListener(_onTimerChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.dependencies;
    return MultiProvider(
      providers: [
        Provider<AppDependencies>.value(value: deps),
        Provider<Clock>.value(value: deps.clock),
        Provider<AudioPlaybackFactory>.value(value: deps.createPlayback),
        ChangeNotifierProvider.value(value: deps.tasks),
        ChangeNotifierProvider.value(value: deps.timer),
        ChangeNotifierProvider.value(value: deps.settings),
        ChangeNotifierProvider.value(value: deps.reminders),
        ChangeNotifierProvider.value(value: deps.voiceNotes),
        ChangeNotifierProvider.value(value: deps.recorder),
        ChangeNotifierProvider.value(value: deps.transcription),
        ChangeNotifierProvider.value(value: deps.imageTool),
      ],
      child: Selector<SettingsController, AppearanceMode>(
        selector: (_, settings) => settings.appearance,
        builder: (context, appearance, _) => MaterialApp(
          title: 'LearningGO',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: appMessengerKey,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: switch (appearance) {
            AppearanceMode.system => ThemeMode.system,
            AppearanceMode.light => ThemeMode.light,
            AppearanceMode.dark => ThemeMode.dark,
          },
          locale: const Locale('zh', 'TW'),
          supportedLocales: const [Locale('zh', 'TW')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // 時間一律以 24 小時制顯示，與清單和統計的寫法一致。
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
          home: widget.home ?? const AppShell(),
        ),
      ),
    );
  }
}
