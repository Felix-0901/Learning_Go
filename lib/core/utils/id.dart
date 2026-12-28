import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// 新資料的識別碼（UUID v4）。
String newId() => _uuid.v4();

/// 由字串得到固定的 31 位元通知 ID（FNV-1a）。
///
/// `String.hashCode` 不保證跨版本一致，用它當通知 ID，App 更新後就可能取消不到舊的排程。
int stableNotificationId(String seed) {
  var hash = 0x811c9dc5;
  for (final unit in seed.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}
