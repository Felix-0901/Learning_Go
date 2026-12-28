import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/core/storage/json_store.dart';

import '../support/fakes.dart';

void main() {
  String readName(JsonMap json) => json['name'] as String;

  test('讀得回寫入的清單', () async {
    final store = memoryStore().json;
    await store.write('k', [
      {'name': 'a'},
      {'name': 'b'},
    ]);
    expect(await store.readList('k', readName), ['a', 'b']);
  });

  test('單筆壞掉只略過那一筆，並保留原始內容', () async {
    const payload = '[{"name":"a"},{"name":1},"oops",{"name":"b"}]';
    final (:json, :raw) = memoryStore({'k': payload});

    expect(await json.readList('k', readName), ['a', 'b']);
    expect(raw.data[JsonStore.quarantineKey('k')], payload);
  });

  test('整份不是合法 JSON 時回傳空清單，不丟例外', () async {
    final (:json, :raw) = memoryStore({'k': '{not json'});

    expect(await json.readList('k', readName), isEmpty);
    expect(await json.readMap('k'), isEmpty);
    expect(raw.data[JsonStore.quarantineKey('k')], '{not json');
  });

  test('內容完好時不會產生隔離副本', () async {
    final (:json, :raw) = memoryStore({'k': '[{"name":"a"}]'});
    await json.readList('k', readName);
    expect(raw.data.keys, ['k']);
  });

  test('數值不論 int 或 double 都能讀成整數', () {
    expect(asInt(3), 3);
    expect(asInt(3.0), 3);
    expect(asInt('3'), isNull);
  });
}
