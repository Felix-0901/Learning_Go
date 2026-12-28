import 'package:uuid/uuid.dart';

/// ID 產生工具
class IdUtils {
  IdUtils._(); // 防止實例化

  static const _uuid = Uuid();

  /// 產生新的 UUID v4
  static String generate() => _uuid.v4();

  /// 根據種子產生 hash ID (用於通知 ID 等)
  static int hashId(String seed) => seed.hashCode & 0x7fffffff;
}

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
