import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../domain/voice_note.dart';
import '../state/recorder_controller.dart';
import 'level_meter.dart';

/// 固定在語音頁下方的錄音列。
class RecordBar extends StatelessWidget {
  const RecordBar({super.key, required this.onRecorded});

  final ValueChanged<VoiceNote> onRecorded;

  @override
  Widget build(BuildContext context) {
    final recorder = context.watch<RecorderController>();
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (recorder.error != null) ...[
                  Notice(tone: NoticeTone.error, title: recorder.error!),
                  const SizedBox(height: AppSpacing.sm),
                ],
                SizedBox(
                  height: 56,
                  child: recorder.isActive
                      ? _Recording(recorder: recorder, onRecorded: onRecorded)
                      : FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(56),
                          ),
                          onPressed: recorder.status == RecorderStatus.idle
                              ? recorder.start
                              : null,
                          icon: const Icon(Icons.mic_rounded),
                          label: Text(
                            recorder.status == RecorderStatus.saving
                                ? '儲存中…'
                                : '開始錄音',
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Recording extends StatefulWidget {
  const _Recording({required this.recorder, required this.onRecorded});

  final RecorderController recorder;
  final ValueChanged<VoiceNote> onRecorded;

  @override
  State<_Recording> createState() => _RecordingState();
}

class _RecordingState extends State<_Recording> {
  late final Timer _ticker = Timer.periodic(
    const Duration(milliseconds: 500),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _ticker;
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  Future<void> _stop() async {
    final note = await widget.recorder.stop();
    if (note != null) widget.onRecorded(note);
  }

  Future<void> _discard() async {
    final ok = await confirm(
      context,
      title: '捨棄這段錄音？',
      message:
          '已錄的 ${Formatters.clock(widget.recorder.elapsed.inSeconds)} 不會保留。',
      confirmLabel: '捨棄',
      destructive: true,
    );
    if (ok) await widget.recorder.discard();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final recorder = widget.recorder;
    final interrupted = recorder.status == RecorderStatus.interrupted;
    return Row(
      children: [
        IconButton(
          tooltip: '捨棄錄音',
          onPressed: _discard,
          icon: const Icon(Icons.close_rounded),
        ),
        const SizedBox(width: AppSpacing.xs),
        SizedBox(
          width: 64,
          child: Text(
            Formatters.clock(recorder.elapsed.inSeconds),
            style: context.text.titleMedium?.copyWith(
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ),
        Expanded(
          child: interrupted
              ? Text('錄音被中斷，會自動繼續', style: context.text.bodySmall)
              : LevelMeter(level: recorder.level, color: p.danger),
        ),
        const SizedBox(width: AppSpacing.md),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: p.danger,
            foregroundColor: p.onDanger,
            minimumSize: const Size(96, 56),
          ),
          onPressed: _stop,
          icon: const Icon(Icons.stop_rounded),
          label: const Text('停止'),
        ),
      ],
    );
  }
}
