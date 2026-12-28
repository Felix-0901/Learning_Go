import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/now_builder.dart';
import '../../../core/widgets/page_frame.dart';
import '../domain/voice_note.dart';
import '../state/transcription_controller.dart';
import '../state/voice_notes_controller.dart';
import '../widgets/record_bar.dart';
import 'voice_note_page.dart';

/// 語音筆記清單與錄音。
class VoicePage extends StatelessWidget {
  const VoicePage({super.key});

  static const _extensions = ['m4a', 'mp3', 'wav', 'aac', 'ogg', 'flac'];

  static void _open(BuildContext context, VoiceNote note) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => VoiceNotePage(noteId: note.id)),
  );

  static Future<void> _import(BuildContext context) async {
    final notes = context.read<VoiceNotesController>();
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: _extensions,
      );
      final path = file?.path;
      if (path == null) return;
      final note = await notes.import(path, displayName: file!.name);
      if (context.mounted) _open(context, note);
    } catch (e) {
      debugPrint('Audio import failed: $e');
      if (context.mounted) showMessage(context, '匯入失敗，請確認檔案可以開啟');
    }
  }

  @override
  Widget build(BuildContext context) {
    final notes = context.watch<VoiceNotesController>().notes;
    final transcription = context.watch<TranscriptionController>();
    // 網頁沒有檔案系統可以存放錄音。
    const canRecord = !kIsWeb;

    return PageFrame(
      title: '語音筆記',
      actions: [
        if (canRecord)
          IconButton(
            tooltip: '匯入音檔',
            icon: const Icon(Icons.file_upload_outlined),
            onPressed: () => _import(context),
          ),
      ],
      bottomBar: canRecord
          ? RecordBar(onRecorded: (note) => _open(context, note))
          : null,
      slivers: [
        if (!canRecord || !transcription.isSupported)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
              child: Notice(
                title: '此平台不支援錄音與語音辨識',
                message: '兩者都在裝置端執行，請使用手機或桌面版 App。這裡仍可閱讀與編輯既有的逐字稿。',
              ),
            ),
          ),
        if (notes.isEmpty)
          const SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.mic_none_rounded,
              title: '還沒有語音筆記',
              message: '錄下課堂或討論，再轉成可以編輯的文字。語音辨識在裝置上進行，音檔不會上傳。',
            ),
          )
        else
          SliverToBoxAdapter(
            child: NowBuilder(
              builder: (context, now) => Column(
                children: [
                  for (final (i, note) in notes.indexed) ...[
                    if (i > 0) const Divider(),
                    _NoteTile(
                      note: note,
                      now: now,
                      busy:
                          transcription.isBusy &&
                          transcription.activeNoteId == note.id,
                      onTap: () => _open(context, note),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({
    required this.note,
    required this.now,
    required this.busy,
    required this.onTap,
  });

  final VoiceNote note;
  final DateTime now;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final preview = switch (note.transcript) {
      _ when busy => '轉寫中…',
      null => '尚未轉成文字',
      '' => '沒有偵測到語音',
      final text => text.replaceAll('\n', ' '),
    };
    final hasText = !busy && (note.transcript?.isNotEmpty ?? false);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    preview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodyMedium?.copyWith(
                      color: hasText ? p.inkSecondary : p.inkFaint,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    [
                      Formatters.dateTime(note.createdAt, now: now),
                      if (note.duration case final d?)
                        Formatters.clock(d.inSeconds),
                    ].join('・'),
                    style: context.text.labelSmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Transform.translate(
              offset: const Offset(8, 0),
              child: Icon(Icons.chevron_right_rounded, color: p.inkFaint),
            ),
          ],
        ),
      ),
    );
  }
}
