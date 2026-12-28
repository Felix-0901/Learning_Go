import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/app/app.dart';
import 'package:learning_go/app/app_dependencies.dart';
import 'package:learning_go/core/files/app_files.dart';
import 'package:learning_go/core/storage/key_value_store.dart';
import 'package:learning_go/features/image_tool/data/image_library.dart';

import 'fake_image_tool.dart';
import 'fake_notification_gateway.dart';
import 'fake_voice.dart';
import 'fakes.dart';

/// 以假的平台實作啟動完整的 App，畫面測試共用。
class TestApp {
  TestApp({DateTime? now, Map<String, String>? data})
    : clock = FakeClock(now ?? DateTime(2026, 3, 9, 14, 30)),
      store = MemoryStore(data) {
    // 畫面測試不寫入檔案，指到不存在的位置即可。
    Future<Directory> root() async => Directory('/nonexistent');
    deps = AppDependencies(
      store: store,
      clock: clock.call,
      notifications: notifications,
      audioCapture: FakeAudioCapture(),
      speechEngine: speech,
      createPlayback: FakeAudioPlayback.new,
      enhancementModel: enhancement,
      imageSource: FakeImageSource(),
      recordings: AppFolder('audios', root: root),
      imageLibrary: ImageLibrary(
        originals: AppFolder('originals', root: root),
        processed: AppFolder('processed', root: root),
      ),
    );
  }

  final FakeClock clock;
  final MemoryStore store;
  final notifications = FakeNotificationGateway();
  final speech = FakeSpeechEngine();
  final enhancement = FakeEnhancementModel();
  late final AppDependencies deps;

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    Widget? home,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await deps.load();
    await deps.startBackgroundWork();
    await tester.pumpWidget(LearningGoApp(deps, home: home));
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      deps.dispose();
    });
  }
}
