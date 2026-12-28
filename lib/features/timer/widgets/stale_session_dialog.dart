import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/formatters.dart';
import '../state/timer_controller.dart';

/// 計時連續跑了異常久時，讓使用者決定要計入多少。
Future<void> showStaleSessionDialog(BuildContext context) =>
    showDialog(context: context, builder: (_) => const _StaleSessionDialog());

class _StaleSessionDialog extends StatelessWidget {
  const _StaleSessionDialog();

  static const _options = [30, 60, 120];

  @override
  Widget build(BuildContext context) {
    final timer = context.read<TimerController>();
    final session = timer.session;
    if (session == null) return const SizedBox.shrink();
    final now = context.read<Clock>()();
    final started = session.segments.last.start;
    final total = session.runningFor(now).inSeconds;

    void close(Future<void> Function() action) {
      Navigator.pop(context);
      action();
    }

    return SimpleDialog(
      title: const Text('要計入多少時間？'),
      contentPadding: const EdgeInsets.fromLTRB(0, 8, 0, 16),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Text(
            '計時器從${Formatters.dateTime(started, now: now)}開始，'
            '到現在已經 ${Formatters.duration(total)}。',
            style: context.text.bodyMedium?.copyWith(
              color: context.palette.inkSecondary,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final minutes in _options)
          _Option(
            '只計前 ${Formatters.duration(minutes * 60)}',
            () => close(
              () => timer.resolveReview(keep: Duration(minutes: minutes)),
            ),
          ),
        _Option(
          '全部計入',
          () =>
              close(() => timer.resolveReview(keep: Duration(seconds: total))),
        ),
        _Option('不計入，捨棄這次計時', () => close(timer.discard), danger: true),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option(this.label, this.onPressed, {this.danger = false});

  final String label;
  final VoidCallback onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) => SimpleDialogOption(
    onPressed: onPressed,
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.sm,
    ),
    child: Text(
      label,
      style: context.text.titleSmall?.copyWith(
        color: danger ? context.palette.danger : context.palette.accent,
      ),
    ),
  );
}
