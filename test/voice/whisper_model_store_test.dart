import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/features/voice/data/whisper_model_store.dart';
import 'package:learning_go/features/voice/domain/speech_engine.dart';

void main() {
  // 以 64 KB 的假模型代替真正的 141 MB。
  final model = Uint8List(64 * 1024)
    ..setAll(0, [0x6c, 0x6d, 0x67, 0x67])
    ..fillRange(4, 64 * 1024, 7);
  final lfsPointer = utf8.encode(
    'version https://git-lfs.github.com/spec/v1\n'
    'oid sha256:60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe\n'
    'size 147951465\n',
  );

  late Directory dir;
  late File target;
  Uri uri = Uri.parse('http://localhost:1/unused');

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('whisper_store');
    target = File('${dir.path}/ggml-base.bin');
  });
  tearDown(() => dir.delete(recursive: true));

  WhisperModelStore store({List<int>? bundled}) => WhisperModelStore(
    spec: WhisperModelSpec(
      uri: uri,
      sizeBytes: model.length,
      sha256: '${sha256.convert(model)}',
    ),
    target: () async => target,
    loadBundled: () async => bundled == null
        ? null
        : ByteData.sublistView(Uint8List.fromList(bundled)),
  );

  List<String> filesIn(Directory d) => [
    for (final f in d.listSync()) f.uri.pathSegments.last,
  ];

  group('檢查已安裝的模型', () {
    test('大小與識別碼都符合', () async {
      await target.writeAsBytes(model);
      expect(await store().isInstalled(), isTrue);
    });

    test('舊版把 LFS 指標檔當成模型寫進裝置，不會被誤認', () async {
      await target.writeAsBytes(lfsPointer);
      expect(await store().isInstalled(), isFalse);
    });

    test('大小相同但內容不是模型', () async {
      await target.writeAsBytes(Uint8List(model.length));
      expect(await store().isInstalled(), isFalse);
    });

    test('檔案不存在', () async {
      expect(await store().isInstalled(), isFalse);
    });
  });

  group('由安裝檔複製', () {
    test('覆蓋損壞的檔案並通過檢查', () async {
      await target.writeAsBytes(lfsPointer);
      final s = store(bundled: model);
      expect(await s.installBundled(), isTrue);
      expect(await s.isInstalled(), isTrue);
      expect(filesIn(dir), ['ggml-base.bin']);
    });

    test('內建的是 LFS 指標時不安裝', () async {
      expect(await store(bundled: lfsPointer).installBundled(), isFalse);
      expect(filesIn(dir), isEmpty);
    });

    test('沒有內建', () async {
      expect(await store().installBundled(), isFalse);
    });
  });

  group('下載', () {
    late HttpServer server;
    late Future<void> Function(HttpResponse response) respond;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      uri = Uri.parse('http://localhost:${server.port}/model.bin');
      server.listen((request) => respond(request.response));
    });
    tearDown(() => server.close(force: true));

    test('完成後可用，並回報進度', () async {
      respond = (r) async {
        for (var i = 0; i < model.length; i += 16 * 1024) {
          r.add(model.sublist(i, i + 16 * 1024));
          await r.flush();
        }
        await r.close();
      };
      final progress = <double>[];
      final s = store();
      await s.download(progress.add);
      expect(await s.isInstalled(), isTrue);
      expect(progress.last, 1);
      expect(filesIn(dir), ['ggml-base.bin']);
    });

    test('內容雜湊不符時拒絕，且不動到原有檔案', () async {
      await target.writeAsString('previous');
      respond = (r) async {
        r.add([...model]..[100] = 0);
        await r.close();
      };
      await expectLater(
        store().download((_) {}),
        throwsA(isA<SpeechException>()),
      );
      expect(await target.readAsString(), 'previous');
      expect(filesIn(dir), ['ggml-base.bin']);
    });

    test('伺服器錯誤', () async {
      respond = (r) async {
        r.statusCode = 503;
        await r.close();
      };
      await expectLater(
        store().download((_) {}),
        throwsA(
          isA<SpeechException>().having(
            (e) => e.message,
            'message',
            contains('503'),
          ),
        ),
      );
      expect(filesIn(dir), isEmpty);
    });

    test('取消會中斷連線並清掉暫存檔', () async {
      final stalled = Completer<void>();
      addTearDown(stalled.complete);
      respond = (r) async {
        r.add(model.sublist(0, 32 * 1024));
        await r.flush();
        await stalled.future;
      };
      final s = store();
      final download = s.download((_) => scheduleMicrotask(s.cancelDownload));
      await expectLater(
        download,
        throwsA(
          isA<SpeechException>().having((e) => e.message, 'message', '已取消下載'),
        ),
      );
      expect(filesIn(dir), isEmpty);
    });
  });
}
