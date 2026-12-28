import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/duration_picker_sheet.dart';
import '../../../core/widgets/progress_ring.dart';
import '../domain/focus_session.dart';
import '../pages/timer_page.dart';
import '../state/timer_controller.dart';
import 'stale_session_dialog.dart';

/// 首頁最上方的專注區：今天讀了多久、離目標多遠，以及開始或回到計時。
class FocusPanel extends StatelessWidget {
  const FocusPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final timer = context.watch<TimerController>();
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.studySoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md + AppSpacing.xxs),
        child: ListenableBuilder(
          listenable: timer.ticks,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Summary(timer: timer),
              const SizedBox(height: AppSpacing.md + AppSpacing.xxs),
              _Actions(timer: timer),
            ],
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.timer});

  final TimerController timer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = context.text;
    final today = timer.todaySeconds;
    final goal = timer.goalSeconds;
    final reached = timer.goalReached;
    final session = timer.session;
    final ratio = goal == null ? 0.0 : today / goal;

    final (label, value, detail) = switch (session) {
      _ when timer.needsReview => ('計時器忘了關？', '需要確認', '上次的計時一直沒有結束'),
      FocusSession(:final isRunning) => (
        isRunning ? '專注中' : '已暫停',
        Formatters.clock(timer.displaySeconds),
        '今天累計 ${Formatters.duration(today)}',
      ),
      null => (
        '今天讀了',
        Formatters.duration(today),
        switch (goal) {
          null => '還沒有設定每日目標',
          _ when reached => '已達成 ${Formatters.duration(goal)}的目標',
          _ => '目標 ${Formatters.duration(goal)}，還差 ${_remaining(goal - today)}',
        },
      ),
    };

    return Row(
      children: [
        ProgressRing(
          value: ratio,
          size: 88,
          strokeWidth: 9,
          color: reached ? p.goalFill : p.studyFill,
          trackColor: p.study.withValues(alpha: 0.16),
          child: goal == null
              ? Icon(Icons.timer_outlined, size: 32, color: p.study)
              : reached
              ? Icon(Icons.check_rounded, size: 36, color: p.goal)
              : Text(
                  '${(ratio * 100).floor()}%',
                  style: text.titleMedium?.copyWith(color: p.study),
                ),
        ),
        const SizedBox(width: AppSpacing.md + AppSpacing.xxs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: text.labelMedium?.copyWith(color: p.study)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: text.headlineLarge?.copyWith(
                    fontFeatures: session == null
                        ? null
                        : AppTheme.tabularFigures,
                  ),
                ),
              ),
              Text(detail, style: text.bodySmall),
            ],
          ),
        ),
      ],
    );
  }

  /// 不足一分鐘時顯示成一分鐘，避免出現「還差 0 分」。
  static String _remaining(int seconds) =>
      Formatters.duration(((seconds + 59) ~/ 60) * 60);
}

class _Actions extends StatelessWidget {
  const _Actions({required this.timer});

  final TimerController timer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final outline = OutlinedButton.styleFrom(
      foregroundColor: p.study,
      side: BorderSide(color: p.study.withValues(alpha: 0.4)),
    );
    final filled = FilledButton.styleFrom(
      backgroundColor: p.study,
      foregroundColor: p.surface,
    );
    void open() => openTimer(context);

    if (timer.needsReview) {
      return FilledButton(
        style: filled,
        onPressed: () => showStaleSessionDialog(context),
        child: const Text('確認這段時間'),
      );
    }

    final hasSession = timer.session != null;
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            style: filled,
            onPressed: open,
            icon: Icon(
              hasSession
                  ? Icons.open_in_full_rounded
                  : Icons.play_arrow_rounded,
              size: hasSession ? 18 : 24,
            ),
            label: Text(hasSession ? '回到計時' : '開始專注'),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        if (hasSession)
          OutlinedButton(
            style: outline,
            onPressed: timer.isRunning ? timer.pause : timer.start,
            child: Text(timer.isRunning ? '暫停' : '繼續'),
          )
        else
          OutlinedButton(
            style: outline,
            onPressed: () => editDailyGoal(context),
            child: Text(timer.goalSeconds == null ? '設定目標' : '調整目標'),
          ),
      ],
    );
  }
}

/// 設定或清除每日目標。
Future<void> editDailyGoal(BuildContext context) async {
  final timer = context.read<TimerController>();
  final seconds = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => DurationPickerSheet(
      title: '每日讀書目標',
      initialSeconds: timer.goalSeconds ?? 2 * 3600,
      presetMinutes: const [60, 90, 120, 180, 240],
      minuteInterval: 5,
      clearLabel: timer.goalSeconds == null ? null : '不設目標',
    ),
  );
  if (seconds != null) await timer.setGoal(seconds);
}
