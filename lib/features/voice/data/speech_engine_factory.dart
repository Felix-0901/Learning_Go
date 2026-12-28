// whisper_ggml 依賴 dart:ffi，網頁無法編譯，因此以條件式匯入隔開。
export 'speech_engine_stub.dart'
    if (dart.library.ffi) 'whisper_speech_engine.dart';
