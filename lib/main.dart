import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/app_dependencies.dart';
import 'app/demo_data.dart';
import 'core/storage/key_value_store.dart';
import 'features/image_tool/data/device_image_source.dart';
import 'features/image_tool/data/onnx_enhancement_model.dart';
import 'features/reminders/data/local_notification_gateway.dart';
import 'features/voice/data/audioplayers_playback.dart';
import 'features/voice/data/record_audio_capture.dart';
import 'features/voice/data/speech_engine_factory.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _reportUncaughtErrors();

  final dependencies = AppDependencies(
    store: useDemoData
        ? demoStore(DateTime.now())
        : await SharedPreferencesStore.open(),
    notifications: createNotificationGateway(),
    audioCapture: RecordAudioCapture(),
    speechEngine: createSpeechEngine(),
    createPlayback: AudioplayersPlayback.new,
    enhancementModel: createEnhancementModel(),
    imageSource: DeviceImageSource(),
  );
  await dependencies.load();

  runApp(LearningGoApp(dependencies));
  unawaited(dependencies.startBackgroundWork());
}

/// 操作觸發的寫入不在畫面流程裡等待，失敗時統一在這裡告知使用者。
void _reportUncaughtErrors() {
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Uncaught: $error\n$stack');
    if (error is StorageWriteException) {
      appMessengerKey.currentState?.showSnackBar(
        const SnackBar(content: Text('資料沒有存成功，請確認裝置的儲存空間')),
      );
    }
    return true;
  };
}
