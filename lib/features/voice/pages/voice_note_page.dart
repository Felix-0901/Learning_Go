import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/page_frame.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../core/widgets/sub_page.dart';
import '../domain/speech_engine.dart';
import '../domain/voice_note.dart';
import '../state/transcription_controller.dart';
import '../state/voice_notes_controller.dart';
import '../widgets/player_bar.dart';

enum _NoteAction { rename, retranscribe, delete }

/// 單則語音筆記：播放、轉寫與編輯逐字稿。
class VoiceNotePage extends StatelessWidget {
  const VoiceNotePage({super.key, required this.noteId});

  final String noteId;

  @override
  Widget build(BuildContext context) {
    final note = context.watch<VoiceNotesController>().byId(noteId);
    final transcription = context.watch<TranscriptionController>();
    // 刪除後到離開頁面之間的一瞬間。
    if (note == null) return const Scaffold();

    final mine = transcription.activeNoteId == noteId;
    final busy = mine && transcription.isBusy;
    final canRetranscribe =
        note.isTranscribed &&
        transcription.isSupported &&
        !transcription.isBusy;

    return SubPage(
      title: note.name,
      actions: [
        PopupMenuButton<_NoteAction>(
          tooltip: '更多',
          onSelected: (action) => _onAction(context, action, note),
          itemBuilder: (context) => [
            const PopupMenuItem(value: _NoteAction.rename, child: Text('重新命名')),
            if (canRetranscribe)
              const PopupMenuItem(
                value: _NoteAction.retranscribe,
                child: Text('重新轉寫'),
              ),
            PopupMenuItem(
              value: _NoteAction.delete,
              enabled: !busy,
              child: Text(
                '刪除',
                style: TextStyle(color: context.palette.danger),
              ),
            ),
          ],
        ),
        const SizedBox(width: AppSpacing.xxs),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            Formatters.dateTime(note.createdAt, now: context.read<Clock>()()),
            style: context.text.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          PlayerBar(note: note),
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.xs),
          SectionHeader(
            '逐字稿',
            trailing: note.transcript?.isNotEmpty ?? false
                ? Transform.translate(
                    offset: const Offset(14, 0),
                    child: IconButton(
                      tooltip: '複製全文',
                      icon: const Icon(Icons.copy_rounded, size: 20),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: note.transcript!),
                        );
                        if (context.mounted) showMessage(context, '已複製逐字稿');
                      },
                    ),
                  )
                : null,
          ),
          if (mine && transcription.state is! TranscriptionIdle)
            _Status(state: transcription.state)
          else if (note.transcript case final text?)
            _TranscriptEditor(
              key: ValueKey(note.id),
              noteId: note.id,
              text: text,
            )
          else
            _TranscribePrompt(note: note),
        ],
      ),
    );
  }

  Future<void> _onAction(
    BuildContext context,
    _NoteAction action,
    VoiceNote note,
  ) async {
    final notes = context.read<VoiceNotesController>();
    final transcription = context.read<TranscriptionController>();
    switch (action) {
      case _NoteAction.rename:
        final name = await showDialog<String>(
          context: context,
          builder: (_) => _RenameDialog(initial: note.name),
        );
        if (name != null) {
          await notes.update(note.id, (n) => n.copyWith(name: name));
        }
      case _NoteAction.retranscribe:
        final ok = await showAppSheet<bool>(
          context,
          (_) => const _RetranscribeSheet(),
        );
        if (ok ?? false) await transcription.transcribe(note);
      case _NoteAction.delete:
        final navigator = Navigator.of(context);
        final ok = await confirm(
          context,
          title: '刪除「${note.name}」？',
          message: '錄音與逐字稿都會刪除，無法復原。',
          confirmLabel: '刪除',
          destructive: true,
        );
        if (!ok) return;
        navigator.pop();
        await notes.remove(note.id);
    }
  }
}

/// 選擇語言並開始轉寫。
class _TranscribePrompt extends StatelessWidget {
  const _TranscribePrompt({required this.note});

  final VoiceNote note;

  @override
  Widget build(BuildContext context) {
    final transcription = context.watch<TranscriptionController>();
    if (!transcription.isSupported) {
      return const Notice(title: '此平台不支援語音辨識', message: '請在手機或桌面版 App 上轉寫。');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '在裝置上辨識，音檔不會上傳。長錄音需要一些時間，期間可以離開這個頁面。',
          style: context.text.bodySmall,
        ),
        const SizedBox(height: AppSpacing.md),
        const _LanguagePicker(),
        const SizedBox(height: AppSpacing.md),
        FilledButton(
          onPressed: transcription.isBusy
              ? null
              : () => transcription.transcribe(note),
          child: Text(transcription.isBusy ? '正在轉寫另一則錄音' : '轉成文字'),
        ),
      ],
    );
  }
}

class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker();

  @override
  Widget build(BuildContext context) {
    final transcription = context.watch<TranscriptionController>();
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final language in SpeechLanguage.values)
          ChoiceChip(
            label: Text(language.label),
            selected: transcription.language == language,
            onSelected: (_) => transcription.setLanguage(language),
          ),
      ],
    );
  }
}

class _RetranscribeSheet extends StatelessWidget {
  const _RetranscribeSheet();

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: '重新轉寫',
    footer: FilledButton(
      onPressed: () => Navigator.pop(context, true),
      child: const Text('取代並重新轉寫'),
    ),
    children: [
      Text('目前的逐字稿（包含你修改過的內容）會被新的結果取代。', style: context.text.bodyMedium),
      const FieldLabel('錄音的語言'),
      const _LanguagePicker(),
    ],
  );
}

/// 模型安裝與轉寫進度。
class _Status extends StatelessWidget {
  const _Status({required this.state});

  final TranscriptionState state;

  @override
  Widget build(BuildContext context) {
    final transcription = context.read<TranscriptionController>();
    return switch (state) {
      TranscriptionIdle() => const SizedBox.shrink(),
      PreparingModel() => const _Progress(label: '準備語音模型…'),
      Transcribing(:final progress) => _Progress(
        label: progress == 0 ? '讀取音檔…' : '轉寫中 ${(progress * 100).round()}%',
        value: progress == 0 ? null : progress,
      ),
      DownloadingModel(:final progress) => _Progress(
        label: '下載語音模型 ${(progress * 100).round()}%',
        value: progress,
        onCancel: transcription.cancelDownload,
      ),
      ModelRequired(:final downloadBytes) => Notice(
        title: '需要先下載語音模型',
        message:
            '這個版本沒有內建模型。檔案約 ${Formatters.fileSize(downloadBytes)}，'
            '建議使用 Wi-Fi，下載一次之後就能離線使用。',
        actions: [
          FilledButton(
            onPressed: transcription.downloadAndTranscribe,
            child: const Text('下載並轉寫'),
          ),
          TextButton(
            onPressed: transcription.dismiss,
            child: const Text('先不要'),
          ),
        ],
      ),
      TranscriptionFailed(:final message, :final noteId) => Notice(
        tone: NoticeTone.error,
        title: message,
        actions: [
          OutlinedButton(
            onPressed: () {
              final note = context.read<VoiceNotesController>().byId(noteId);
              if (note != null) transcription.transcribe(note);
            },
            child: const Text('重試'),
          ),
          TextButton(onPressed: transcription.dismiss, child: const Text('關閉')),
        ],
      ),
    };
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.label, this.value, this.onCancel});

  final String label;
  final double? value;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.bodyMedium),
        const SizedBox(height: AppSpacing.xs),
        LinearProgressIndicator(
          value: value,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
        if (onCancel != null)
          TextButton(onPressed: onCancel, child: const Text('取消')),
      ],
    ),
  );
}

/// 逐字稿直接在頁面上修改，停止輸入後自動儲存。
class _TranscriptEditor extends StatefulWidget {
  const _TranscriptEditor({
    super.key,
    required this.noteId,
    required this.text,
  });

  final String noteId;
  final String text;

  @override
  State<_TranscriptEditor> createState() => _TranscriptEditorState();
}

class _TranscriptEditorState extends State<_TranscriptEditor> {
  late final _controller = TextEditingController(text: widget.text);
  late final VoiceNotesController _notes = context.read();
  Timer? _debounce;

  @override
  void didUpdateWidget(_TranscriptEditor old) {
    super.didUpdateWidget(old);
    // 內容由外部更新（重新轉寫）時才覆寫，不打斷正在輸入的文字。
    if (_debounce == null && widget.text != _controller.text) {
      _controller.text = widget.text;
    }
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _save);
  }

  void _save() {
    _debounce?.cancel();
    _debounce = null;
    final text = _controller.text;
    unawaited(
      _notes.update(widget.noteId, (n) => n.copyWith(transcript: text)),
    );
  }

  @override
  void dispose() {
    if (_debounce != null) _save();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    onChanged: _onChanged,
    maxLines: null,
    style: context.text.bodyLarge?.copyWith(height: 1.8),
    decoration: InputDecoration(
      hintText: '沒有偵測到語音。可以直接輸入，或從右上角選單換個語言重新轉寫。',
      hintMaxLines: 3,
      hintStyle: context.text.bodyMedium?.copyWith(
        color: context.palette.inkFaint,
      ),
      filled: false,
      contentPadding: EdgeInsets.zero,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
    ),
  );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});

  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('重新命名'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      TextButton(onPressed: _submit, child: const Text('儲存')),
    ],
  );
}
