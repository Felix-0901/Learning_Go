import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/shell_navigation.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/now_builder.dart';
import '../../../core/widgets/page_frame.dart';
import '../../reminders/pages/reminders_page.dart';
import '../../settings/pages/settings_page.dart';
import '../../tasks/domain/study_task.dart';
import '../../tasks/domain/task_views.dart';
import '../../tasks/state/tasks_controller.dart';
import '../../tasks/widgets/task_editor_sheet.dart';
import '../../tasks/widgets/task_tile.dart';
import '../../timer/widgets/focus_panel.dart';

/// 首頁：回答「今天接下來要做什麼」。
class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  /// 內容寬度達到這個值就改為左右兩欄。
  static const _twoColumnWidth = 760.0;

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TasksController>().all;
    return NowBuilder(
      builder: (context, now) {
        final agenda = TodayAgenda.from(tasks, now);
        return PageFrame(
          title: '今天',
          overline: '${Formatters.monthDay(now)} ${Formatters.weekday(now)}',
          maxContentWidth: 1040,
          floatingActionButton: const AddTaskButton(),
          actions: [
            IconButton(
              tooltip: '提醒',
              icon: const Icon(Icons.notifications_none_rounded),
              onPressed: () => _open(context, const RemindersPage()),
            ),
            IconButton(
              tooltip: '設定',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => _open(context, const SettingsPage()),
            ),
          ],
          slivers: [
            SliverLayoutBuilder(
              builder: (context, constraints) => SliverToBoxAdapter(
                child: constraints.crossAxisExtent >= _twoColumnWidth
                    ? _Wide(agenda: agenda, now: now)
                    : _Narrow(agenda: agenda, now: now),
              ),
            ),
          ],
        );
      },
    );
  }

  static void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
}

class _Narrow extends StatelessWidget {
  const _Narrow({required this.agenda, required this.now});

  final TodayAgenda agenda;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const FocusPanel(),
      const SizedBox(height: AppSpacing.md),
      _TodayTasks(agenda: agenda, now: now),
      const SizedBox(height: AppSpacing.md),
      _Upcoming(agenda: agenda, now: now),
    ],
  );
}

class _Wide extends StatelessWidget {
  const _Wide({required this.agenda, required this.now});

  final TodayAgenda agenda;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FocusPanel(),
            const SizedBox(height: AppSpacing.md),
            _Upcoming(agenda: agenda, now: now),
          ],
        ),
      ),
      const SizedBox(width: AppSpacing.xl),
      Expanded(
        child: _TodayTasks(agenda: agenda, now: now),
      ),
    ],
  );
}

class _TodayTasks extends StatelessWidget {
  const _TodayTasks({required this.agenda, required this.now});

  final TodayAgenda agenda;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          '今日任務',
          trailing: agenda.total == 0
              ? null
              : Text(
                  '完成 ${agenda.done.length} / ${agenda.total}',
                  style: context.text.labelMedium?.copyWith(
                    color: p.inkSecondary,
                  ),
                ),
        ),
        if (agenda.total == 0)
          EmptyState(
            icon: Icons.wb_sunny_outlined,
            title: '今天沒有到期的任務',
            message: agenda.nextHomework.isEmpty && agenda.upcomingTodos.isEmpty
                ? '先記下一件要做的事吧。'
                : '可以提前處理接下來的項目。',
            action: const AddTaskAction(label: '新增待辦', kind: TaskKind.todo),
          )
        else ...[
          TweenAnimationBuilder<double>(
            tween: Tween(end: agenda.progress),
            duration: AppMotion.medium,
            builder: (context, value, _) => LinearProgressIndicator(
              value: value,
              minHeight: 6,
              color: p.accent,
              borderRadius: BorderRadius.circular(3),
              semanticsLabel: '今日任務進度',
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          TaskGroup([...agenda.open, ...agenda.done], now: now),
          if (agenda.open.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text('今天的任務都完成了。', style: context.text.bodySmall),
            ),
        ],
      ],
    );
  }
}

/// 今天以後的項目，各列出最近幾件，其餘到任務頁查看。
class _Upcoming extends StatelessWidget {
  const _Upcoming({required this.agenda, required this.now});

  static const _limit = 3;

  final TodayAgenda agenda;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final homework = agenda.nextHomework;
    final todos = agenda.upcomingTodos;
    if (homework.isEmpty && todos.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (homework.isNotEmpty) ...[
          _header(context, '接下來的作業', homework.length),
          TaskGroup(homework.take(_limit).toList(), now: now),
        ],
        if (todos.isNotEmpty) ...[
          if (homework.isNotEmpty) const SizedBox(height: AppSpacing.md),
          _header(context, '之後的待辦', todos.length),
          TaskGroup(todos.take(_limit).toList(), now: now),
        ],
      ],
    );
  }

  Widget _header(BuildContext context, String title, int count) =>
      SectionHeader(
        title,
        trailing: count <= _limit
            ? null
            : TextButton(
                onPressed: () =>
                    context.read<ShellNavigation>().value = AppTab.tasks,
                child: Text('全部 $count 件'),
              ),
      );
}
