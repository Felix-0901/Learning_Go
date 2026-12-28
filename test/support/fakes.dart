import 'package:learning_go/core/storage/json_store.dart';
import 'package:learning_go/core/storage/key_value_store.dart';

/// 可以手動撥動的時鐘。
class FakeClock {
  FakeClock(this.now);

  DateTime now;

  DateTime call() => now;

  void advance(Duration d) => now = now.add(d);
}

({JsonStore json, MemoryStore raw}) memoryStore([Map<String, String>? data]) {
  final raw = MemoryStore(data);
  return (json: JsonStore(raw), raw: raw);
}
