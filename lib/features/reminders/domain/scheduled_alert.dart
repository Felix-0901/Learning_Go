/// 通知類別，對應 Android 的 notification channel。
enum AlertChannel { homework, timer, daily }

/// 一則要交給系統排程的通知。
class ScheduledAlert {
  const ScheduledAlert({
    required this.id,
    required this.channel,
    required this.title,
    required this.body,
    required this.when,
    this.repeatsDaily = false,
  });

  final int id;
  final AlertChannel channel;
  final String title;
  final String body;

  /// 本地時間。[repeatsDaily] 為真時只有時分有意義，之後每天同一時間重複。
  final DateTime when;
  final bool repeatsDaily;

  @override
  bool operator ==(Object other) =>
      other is ScheduledAlert &&
      other.id == id &&
      other.channel == channel &&
      other.title == title &&
      other.body == body &&
      other.when == when &&
      other.repeatsDaily == repeatsDaily;

  @override
  int get hashCode => Object.hash(id, channel, title, body, when, repeatsDaily);

  @override
  String toString() => 'ScheduledAlert($id, $channel, $when, "$title")';
}
