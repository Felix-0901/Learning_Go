import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/now_builder.dart';
import '../../../core/widgets/page_frame.dart';
import '../../tasks/state/tasks_controller.dart';
import '../../timer/domain/study_log.dart';
import '../../timer/pages/timer_page.dart';
import '../../timer/state/timer_controller.dart';
import '../domain/study_stats.dart';
import '../widgets/day_timeline.dart';
import '../widgets/study_bar_chart.dart';

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  StatsRange _range = StatsRange.week;

  /// 檢視的週期內任一天；null 表示跟著今天。
  DateTime? _anchor;
  int? _selectedDay;
  int? _selectedHour;
  bool _asTable = false;

  void _show(DateTime? anchor, {StatsRange? range}) => setState(() {
    _anchor = anchor;
    _range = range ?? _range;
    _selectedDay = null;
    _selectedHour = null;
  });

  @override
  Widget build(BuildContext context) {
    final timer = context.watch<TimerController>();
    final tasks = context.watch<TasksController>().all;

    return PageFrame(
      title: '統計',
      actions: [
        IconButton(
          tooltip: _asTable ? '以圖表檢視' : '以表格檢視',
          isSelected: _asTable,
          onPressed: () => setState(() => _asTable = !_asTable),
          icon: Icon(
            _asTable ? Icons.bar_chart_rounded : Icons.table_rows_outlined,
          ),
        ),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: NowBuilder(
            builder: (context, now) {
              final log = timer.liveLog;
              final period = StatsPeriod.containing(_anchor ?? now, _range);
              final stats = StudyStats.of(
                period,
                log: log,
                tasks: tasks,
                now: now,
              );
              final selected =
                  _selectedDay ??
                  (period.contains(now) ? period.start.daysUntil(now) : null);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PeriodBar(
                    period: period,
                    now: now,
                    onRange: (r) => _show(null, range: r),
                    onAnchor: _show,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _Overview(stats: stats, streak: studyStreak(log, now)),
                  const SizedBox(height: AppSpacing.lg),
                  if (stats.isEmpty)
                    EmptyState(
                      icon: Icons.bar_chart_rounded,
                      title: period.contains(now)
                          ? '這段期間還沒有讀書紀錄'
                          : '這段期間沒有讀書紀錄',
                      message: '用計時器專注的時間會自動出現在這裡。',
                      action: period.contains(now)
                          ? OutlinedButton(
                              onPressed: () => openTimer(context),
                              child: const Text('開始專注'),
                            )
                          : null,
                    )
                  else if (_asTable)
                    _DayTable(stats: stats, now: now)
                  else ...[
                    _DailyChart(
                      stats: stats,
                      now: now,
                      goalSeconds: timer.goalSeconds,
                      selected: selected,
                      onSelect: (i) => setState(() => _selectedDay = i),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    _HourChart(
                      stats: stats,
                      selected: _selectedHour ?? stats.peakHour,
                      onSelect: (h) => setState(() => _selectedHour = h),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PeriodBar extends StatelessWidget {
  const _PeriodBar({
    required this.period,
    required this.now,
    required this.onRange,
    required this.onAnchor,
  });

  final StatsPeriod period;
  final DateTime now;
  final ValueChanged<StatsRange> onRange;
  final ValueChanged<DateTime?> onAnchor;

  @override
  Widget build(BuildContext context) {
    final isCurrent = period.contains(now);
    final label = switch (period.range) {
      StatsRange.month => '${period.start.year} 年 ${period.start.month} 月',
      StatsRange.week =>
        '${period.start.month}/${period.start.day} – '
            '${period.end.month}/${period.end.day}',
    };
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: AppSpacing.xs,
      children: [
        SegmentedButton<StatsRange>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: StatsRange.week, label: Text('週')),
            ButtonSegment(value: StatsRange.month, label: Text('月')),
          ],
          selected: {period.range},
          onSelectionChanged: (s) => onRange(s.single),
        ),
        // 往右推掉圖示按鈕的內距，讓箭頭對齊右側留白。
        Transform.translate(
          offset: const Offset(AppSpacing.sm, 0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: '上一期',
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () => onAnchor(period.previous.start),
              ),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 104),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, style: context.text.titleSmall),
                  ),
                ),
              ),
              IconButton(
                tooltip: '下一期',
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: isCurrent ? null : () => onAnchor(period.next.start),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.stats, required this.streak});

  final StudyStats stats;
  final int streak;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final delta = stats.deltaSeconds;
    final unit = stats.period.range == StatsRange.week ? '上週' : '上個月';
    final comparison = switch (delta) {
      null => '$unit沒有紀錄可以比較',
      0 => '與$unit同期相同',
      > 0 => '比$unit同期多 ${Formatters.duration(delta)}',
      _ => '比$unit同期少 ${Formatters.duration(-delta)}',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '專注總時間',
          style: context.text.labelMedium?.copyWith(color: p.inkSecondary),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            Formatters.duration(stats.totalSeconds),
            style: context.text.displaySmall,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (delta != null && delta != 0) ...[
              Icon(
                delta > 0
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                size: 16,
                color: delta > 0 ? p.study : p.inkSecondary,
              ),
              const SizedBox(width: AppSpacing.xxs),
            ],
            Flexible(child: Text(comparison, style: context.text.bodySmall)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const Divider(),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Figure('每日平均', Formatters.duration(stats.averageSeconds)),
            _Figure('連續讀書', '$streak 天'),
            _Figure('完成任務', '${stats.completedTasks} 件'),
          ],
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.text.labelMedium?.copyWith(
            color: context.palette.inkSecondary,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: context.text.titleMedium),
        ),
      ],
    ),
  );
}

/// 圖表標題與目前選取項目的讀數。
class _ChartHeader extends StatelessWidget {
  const _ChartHeader({
    required this.title,
    required this.value,
    required this.caption,
  });

  final String title;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.titleMedium),
        const SizedBox(height: 2),
        Text.rich(
          TextSpan(
            text: value,
            style: context.text.titleSmall,
            children: [
              TextSpan(text: '  $caption', style: context.text.bodySmall),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DailyChart extends StatelessWidget {
  const _DailyChart({
    required this.stats,
    required this.now,
    required this.goalSeconds,
    required this.selected,
    required this.onSelect,
  });

  final StudyStats stats;
  final DateTime now;
  final int? goalSeconds;
  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final week = stats.period.range == StatsRange.week;
    final day = selected == null ? null : stats.days[selected!];
    final goal = goalSeconds;
    final goalText = goal == null
        ? ''
        : '・虛線為每日目標 ${Formatters.duration(goal)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ChartHeader(
          title: '每日專注',
          value: day == null ? '點選長條查看' : Formatters.duration(day.seconds),
          caption: day == null
              ? ''
              : '${Formatters.relativeDay(day.date, now: now)}$goalText',
        ),
        const SizedBox(height: AppSpacing.sm),
        StudyBarChart(
          selected: selected,
          onSelect: onSelect,
          goalMinutes: goal == null ? null : goal ~/ 60,
          bars: [
            for (final d in stats.days)
              ChartBar(
                minutes: d.seconds ~/ 60,
                muted: d.date.isAfter(now),
                axisLabel: week
                    ? Formatters.weekdayShort(d.date)
                    : (d.date.day == 1 || d.date.day % 5 == 0)
                    ? '${d.date.day}'
                    : null,
                semanticLabel:
                    '${Formatters.monthDay(d.date)}，'
                    '${Formatters.duration(d.seconds)}',
              ),
          ],
        ),
        if (day != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            '${Formatters.relativeDay(day.date, now: now)}的時段',
            style: context.text.labelMedium?.copyWith(
              color: context.palette.inkSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          DayTimeline(day.blocks),
        ],
      ],
    );
  }
}

class _HourChart extends StatelessWidget {
  const _HourChart({
    required this.stats,
    required this.selected,
    required this.onSelect,
  });

  final StudyStats stats;
  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final hour = selected;
    if (hour == null) return const SizedBox.shrink();
    final minutes = stats.minutesByHour[hour];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ChartHeader(
          title: '一天中的時段',
          value: Formatters.duration(minutes * 60),
          caption:
              '$hour:00 – ${hour + 1}:00'
              '${hour == stats.peakHour ? '・最常專注的時段' : ''}',
        ),
        const SizedBox(height: AppSpacing.sm),
        StudyBarChart(
          plotHeight: 112,
          selected: selected,
          onSelect: onSelect,
          bars: [
            for (var h = 0; h < 24; h++)
              ChartBar(
                minutes: stats.minutesByHour[h],
                axisLabel: h % 6 == 0 ? '$h 時' : null,
                semanticLabel:
                    '$h 點，${Formatters.duration(stats.minutesByHour[h] * 60)}',
              ),
          ],
        ),
      ],
    );
  }
}

/// 圖表的表格版本，內容與圖表完全相同。
class _DayTable extends StatelessWidget {
  const _DayTable({required this.stats, required this.now});

  final StudyStats stats;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final days = stats.days.where((d) => !d.date.isAfter(now)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('每日專注', style: context.text.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        for (final d in days.reversed) ...[
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  child: Text(
                    '${Formatters.monthDay(d.date)}'
                    '（${Formatters.weekdayShort(d.date)}）',
                    style: context.text.bodyMedium,
                  ),
                ),
                Expanded(
                  child: Text(
                    d.blocks.map(_range).join('\n'),
                    style: context.text.bodySmall,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  d.seconds == 0 ? '—' : Formatters.duration(d.seconds),
                  style: context.text.titleSmall,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static String _range(StudyBlock b) {
    String fmt(int m) =>
        '${(m ~/ 60).toString().padLeft(2, '0')}:'
        '${(m % 60).toString().padLeft(2, '0')}';
    return '${fmt(b.startMinute)}–${fmt(b.endMinute)}';
  }
}
