import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/duration_picker_sheet.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/progress_ring.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../reminders/state/reminder_scheduler.dart';
import '../domain/focus_session.dart';
import '../state/timer_controller.dart';

Future<void> openTimer(BuildContext context) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => const TimerPage(),
  ),
);

/// 全螢幕計時。離開這個畫面不會結束計時，只有按「結束」才會。
class TimerPage extends StatelessWidget {
  const TimerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final timer = context.watch<TimerController>();
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: '收起',
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text('專注'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final ring = math
                .min(constraints.maxWidth - 96, constraints.maxHeight * 0.44)
                .clamp(180.0, 320.0);
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.xs,
                        AppSpacing.md,
                        AppSpacing.lg,
                      ),
                      child: timer.finished == null
                          ? _TimerBody(timer: timer, ringSize: ring)
                          : _FinishedBody(timer: timer, ringSize: ring),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TimerBody extends StatelessWidget {
  const _TimerBody({required this.timer, required this.ringSize});

  final TimerController timer;
  final double ringSize;

  @override
  Widget build(BuildContext context) {
    final idle = timer.session == null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SegmentedButton<TimerMode>(
          expandedInsets: EdgeInsets.zero,
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: TimerMode.stopwatch, label: Text('碼錶')),
            ButtonSegment(value: TimerMode.countdown, label: Text('倒數')),
          ],
          selected: {timer.mode},
          onSelectionChanged: idle ? (s) => timer.setMode(s.single) : null,
        ),
        const SizedBox(height: AppSpacing.xl),
        ListenableBuilder(
          listenable: timer.ticks,
          builder: (context, _) => _Dial(timer: timer, size: ringSize),
        ),
        const SizedBox(height: AppSpacing.lg),
        // 固定高度：開始後常用時間消失，按鈕也不會跳動。
        SizedBox(
          height: 48,
          child: idle && timer.mode == TimerMode.countdown
              ? _Presets(timer: timer)
              : null,
        ),
        const SizedBox(height: AppSpacing.lg),
        _Controls(timer: timer),
      ],
    );
  }
}

class _Dial extends StatelessWidget {
  const _Dial({required this.timer, required this.size});

  final TimerController timer;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final session = timer.session;
    final countdown = timer.mode == TimerMode.countdown;
    final seconds = timer.displaySeconds;

    // 倒數顯示剩餘比例；碼錶則以一小時為一圈。
    final value = switch ((session, countdown)) {
      (null, true) => 1.0,
      (null, false) => 0.0,
      (final s?, true) => seconds / s.targetSeconds!,
      (_, false) => (seconds % 3600) / 3600,
    };
    final caption = switch (session) {
      null => '今天已讀 ${Formatters.duration(timer.todaySeconds)}',
      FocusSession(isRunning: false) => '已暫停',
      FocusSession(:final endsAt?) => '預計 ${Formatters.time(endsAt)} 結束',
      _ => '${Formatters.time(session.startedAt)} 開始',
    };

    return Semantics(
      label: countdown ? '剩餘時間' : '已專注時間',
      value: Formatters.duration(seconds),
      child: ProgressRing(
        value: value,
        size: size,
        strokeWidth: 12,
        color: session?.isRunning ?? true ? p.studyFill : p.inkFaint,
        trackColor: p.studySoft,
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                Formatters.clock(seconds),
                style: context.text.displayLarge?.copyWith(
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(caption, style: context.text.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _Presets extends StatelessWidget {
  const _Presets({required this.timer});

  static const _minutes = [15, 25, 45, 60];

  final TimerController timer;

  @override
  Widget build(BuildContext context) {
    final current = timer.countdownSeconds;
    final isCustom = !_minutes.contains(current ~/ 60) || current % 60 != 0;
    return Center(
      // 窄螢幕等比縮小，不讓最後一個選項被裁掉。
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            for (final m in _minutes)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: ChoiceChip(
                  label: Text('$m 分'),
                  selected: current == m * 60,
                  onSelected: (_) => timer.setCountdown(m * 60),
                ),
              ),
            ChoiceChip(
              label: Text(isCustom ? Formatters.duration(current) : '自訂'),
              selected: isCustom,
              onSelected: (_) => _pick(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final seconds = await showAppSheet<int>(
      context,
      (_) => DurationPickerSheet(
        title: '倒數時間',
        initialSeconds: timer.countdownSeconds,
        presetMinutes: const [10, 30, 50, 90],
      ),
    );
    if (seconds != null) await timer.setCountdown(seconds);
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.timer});

  final TimerController timer;

  Future<void> _start(BuildContext context) async {
    final countdown = timer.mode == TimerMode.countdown;
    final reminders = context.read<ReminderScheduler>();
    await timer.start();
    // 倒數結束要靠系統通知，第一次使用時才詢問權限。
    if (countdown) await reminders.ensureAccess();
  }

  Future<void> _finish(BuildContext context) async {
    final navigator = Navigator.of(context);
    final seconds = await timer.finish();
    if (!context.mounted) return;
    showMessage(context, '已記錄 ${Formatters.duration(seconds)}');
    await navigator.maybePop();
  }

  Future<void> _discard(BuildContext context) async {
    final ok = await confirm(
      context,
      title: '放棄這次計時？',
      message: '這段 ${Formatters.duration(timer.elapsedSeconds)}不會留下紀錄。',
      confirmLabel: '放棄',
      destructive: true,
    );
    if (ok) await timer.discard();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final session = timer.session;
    final running = timer.isRunning;
    final primary = FilledButton.styleFrom(
      backgroundColor: p.study,
      foregroundColor: p.surface,
      minimumSize: const Size.fromHeight(56),
    );

    return Column(
      children: [
        Row(
          children: [
            if (session != null) ...[
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  onPressed: () => _finish(context),
                  child: const Text('結束並記錄'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Expanded(
              child: FilledButton.icon(
                style: primary,
                onPressed: running ? timer.pause : () => _start(context),
                icon: Icon(
                  running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
                label: Text(
                  running
                      ? '暫停'
                      : session == null
                      ? '開始'
                      : '繼續',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: AppSpacing.minTapTarget,
          child: session == null
              ? null
              : TextButton(
                  style: TextButton.styleFrom(foregroundColor: p.inkSecondary),
                  onPressed: () => _discard(context),
                  child: const Text('放棄這次計時'),
                ),
        ),
      ],
    );
  }
}

class _FinishedBody extends StatelessWidget {
  const _FinishedBody({required this.timer, required this.ringSize});

  final TimerController timer;
  final double ringSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final finished = timer.finished!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ProgressRing(
          value: 1,
          size: ringSize,
          strokeWidth: 12,
          color: p.goalFill,
          trackColor: p.goalSoft,
          child: Icon(Icons.check_rounded, size: 96, color: p.goal),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          '完成 ${Formatters.duration(finished.seconds)}專注',
          style: context.text.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          '已記錄，今天累計 ${Formatters.duration(timer.todaySeconds)}。',
          style: context.text.bodyMedium?.copyWith(color: p.inkSecondary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: timer.start,
                child: const Text('再來一次'),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: p.study,
                  foregroundColor: p.surface,
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: () {
                  timer.dismissFinished();
                  Navigator.maybePop(context);
                },
                child: const Text('完成'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
