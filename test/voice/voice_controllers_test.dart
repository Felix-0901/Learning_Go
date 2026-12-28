import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/core/files/app_files.dart';
import 'package:learning_go/core/storage/json_store.dart';
import 'package:learning_go/features/voice/domain/speech_engine.dart';
import 'package:learning_go/features/voice/domain/voice_note.dart';
import 'package:learning_go/features/voice/state/recorder_controller.dart';
import 'package:learning_go/features/voice/state/transcription_controller.dart';
import 'package:learning_go/features/voice/state/voice_notes_controller.dart';

import '../support/fake_voice.dart';
import '../support/fakes.dart';

void main() {
  late Directory root;
  late AppFolder folder;
  late JsonStore store;
  late FakeClock clock;
  late VoiceNotesController notes;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('voice');
    folder = AppFolder('audios', root: () async => root);
    store = memoryStore().json;
    clock = FakeClock(DateTime(2026, 3, 9, 14, 30));
    notes = VoiceNotesController(store, folder, clock: clock.call);
  });
  tearDown(() => root.delete(recursive: true));

  Future<VoiceNote> addNote({String fileName = 'a.m4a'}) async {
    await (await folder.file(fileName)).writeAsString('audio');
    final note = VoiceNote(
      id: 'n1',
      name: '錄音',
      fileName: fileName,
      createdAt: clock.now,
    );
    await notes.add(note);
    return note;
  }

  group('語音筆記', () {
    test('舊版的絕對路徑只取檔名，App 容器搬移後仍找得到', () async {
      await store.write('audioFiles', [
        {
          'id': 'old',
          'name': 'Audio 2025-10-01 09:00',
          'path': '/var/mobile/Containers/Data/Application/OLD-UUID/Documents/audios/rec_1.m4a',
          'createdAt': '2025-10-01T09:00:00.000',
          'recordedAt': null,
        },
      ]);
      await (await folder.file('rec_1.m4a')).writeAsString('audio');
      await notes.load();

      final path = await notes.audioPath(notes.notes.single);
      expect(path, startsWith(root.path));
      expect(notes.notes.single.isTranscribed, isFalse);
    });

    test('刪除時一併移除音檔', () async {
      final note = await addNote();
      final path = (await notes.audioPath(note))!;
      await notes.remove(note.id);
      expect(File(path).existsSync(), isFalse);
      expect(notes.notes, isEmpty);
    });

    test('匯入的檔案複製進 App，名稱去掉副檔名', () async {
      final source = File('${root.path}/演講 v1.2.MP3');
      await source.writeAsString('audio');
      final note = await notes.import(source.path, displayName: '演講 v1.2.MP3');
      expect(note.name, '演講 v1.2');
      expect(note.fileName, endsWith('.mp3'));
      expect(await notes.audioPath(note), isNotNull);
      expect(source.existsSync(), isTrue);
    });
  });

  group('錄音', () {
    late FakeAudioCapture capture;
    late RecorderController recorder;

    setUp(() {
      capture = FakeAudioCapture();
      recorder = RecorderController(capture, folder, notes, clock: clock.call);
      addTearDown(recorder.dispose);
    });

    test('停止後自動存成筆記', () async {
      await recorder.start();
      clock.advance(const Duration(minutes: 3));
      final note = await recorder.stop();
      expect(note!.duration, const Duration(minutes: 3));
      expect(note.name, '錄音 3/9 14:30');
      expect(notes.notes.single.id, note.id);
      expect(recorder.status, RecorderStatus.idle);
    });

    test('來電中斷的時間不計入長度', () async {
      await recorder.start();
      clock.advance(const Duration(minutes: 1));
      capture.capturingEvents.add(false);
      expect(recorder.status, RecorderStatus.interrupted);
      clock.advance(const Duration(minutes: 10));
      capture.capturingEvents.add(true);
      clock.advance(const Duration(minutes: 1));
      expect(recorder.elapsed, const Duration(minutes: 2));
    });

    test('沒有權限時說明原因並回到待命', () async {
      capture.permission = false;
      await recorder.start();
      expect(recorder.status, RecorderStatus.idle);
      expect(recorder.error, contains('權限'));
      expect(capture.calls, isEmpty);
    });

    test('麥克風被占用', () async {
      capture.startError = StateError('busy');
      await recorder.start();
      expect(recorder.status, RecorderStatus.idle);
      expect(recorder.error, isNotNull);
    });

    test('捨棄不會留下筆記', () async {
      await recorder.start();
      await recorder.discard();
      expect(capture.calls, ['start', 'cancel']);
      expect(notes.notes, isEmpty);
    });
  });

  group('轉寫', () {
    late FakeSpeechEngine engine;
    late TranscriptionController transcription;

    setUp(() {
      engine = FakeSpeechEngine();
      transcription = TranscriptionController(engine, notes, store);
      addTearDown(transcription.dispose);
    });

    test('結果存進筆記', () async {
      final note = await addNote();
      final states = <Type>[];
      transcription.addListener(
        () => states.add(transcription.state.runtimeType),
      );
      await transcription.transcribe(note);
      expect(notes.byId('n1')!.transcript, '測試逐字稿');
      expect(engine.usedLanguage, SpeechLanguage.chinese);
      expect(states, [
        PreparingModel,
        Transcribing,
        Transcribing,
        TranscriptionIdle,
      ]);
    });

    test('轉寫期間重新命名不會被覆蓋', () async {
      final note = await addNote();
      final running = transcription.transcribe(note);
      await notes.update('n1', (n) => n.copyWith(name: '新名稱'));
      await running;
      expect(notes.byId('n1')!.name, '新名稱');
      expect(notes.byId('n1')!.transcript, '測試逐字稿');
    });

    test('沒有模型時先徵求同意，下載後接著轉寫', () async {
      final note = await addNote();
      engine.status = const SpeechModelMissing(147951465);
      await transcription.transcribe(note);
      expect(transcription.state, isA<ModelRequired>());
      expect(transcription.isBusy, isFalse);

      await transcription.downloadAndTranscribe();
      expect(transcription.state, isA<TranscriptionIdle>());
      expect(notes.byId('n1')!.isTranscribed, isTrue);
    });

    test('失敗會顯示原因，不會寫入「沒有語音」', () async {
      final note = await addNote();
      engine.error = const SpeechException('轉寫失敗');
      await transcription.transcribe(note);
      final state = transcription.state as TranscriptionFailed;
      expect(state.message, '轉寫失敗');
      expect(notes.byId('n1')!.isTranscribed, isFalse);
    });

    test('音檔遺失時直接說明，不會先要求下載模型', () async {
      final note = await addNote();
      engine.status = const SpeechModelMissing(147951465);
      await folder.delete('a.m4a');
      await transcription.transcribe(note);
      expect(
        (transcription.state as TranscriptionFailed).message,
        contains('找不到'),
      );
    });

    test('語言選擇會保存', () async {
      await transcription.setLanguage(SpeechLanguage.english);
      final reopened = TranscriptionController(engine, notes, store);
      addTearDown(reopened.dispose);
      await reopened.load();
      expect(reopened.language, SpeechLanguage.english);
    });
  });
}
