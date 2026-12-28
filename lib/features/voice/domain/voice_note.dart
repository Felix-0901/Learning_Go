import '../../../core/files/app_files.dart';
import '../../../core/storage/json_store.dart';

/// 一則語音筆記：錄音檔加上可編輯的逐字稿。
class VoiceNote {
  const VoiceNote({
    required this.id,
    required this.name,
    required this.fileName,
    required this.createdAt,
    this.duration,
    this.transcript,
  });

  factory VoiceNote.fromJson(JsonMap json) => VoiceNote(
    id: json['id'] as String,
    name: json['name'] as String,
    // 舊版存的是絕對路徑，只取檔名，實際位置由資料夾決定。
    fileName: baseName(json['path'] as String),
    createdAt:
        asDateTime(json['recordedAt']) ??
        asDateTime(json['createdAt']) ??
        DateTime.fromMillisecondsSinceEpoch(0),
    duration: switch (asInt(json['durationMs'])) {
      final ms? => Duration(milliseconds: ms),
      null => null,
    },
    transcript: json['transcript'] as String?,
  );

  final String id;
  final String name;
  final String fileName;
  final DateTime createdAt;

  /// 匯入的檔案在第一次播放前不知道長度。
  final Duration? duration;

  /// null 表示尚未轉寫；空字串表示轉寫過但沒有偵測到語音。
  final String? transcript;

  bool get isTranscribed => transcript != null;

  VoiceNote copyWith({String? name, Duration? duration, String? transcript}) =>
      VoiceNote(
        id: id,
        name: name ?? this.name,
        fileName: fileName,
        createdAt: createdAt,
        duration: duration ?? this.duration,
        transcript: transcript ?? this.transcript,
      );

  JsonMap toJson() => {
    'id': id,
    'name': name,
    'path': fileName,
    'createdAt': createdAt.toIso8601String(),
    'durationMs': ?duration?.inMilliseconds,
    'transcript': ?transcript,
  };
}
