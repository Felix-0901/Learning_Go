import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/now_builder.dart';
import '../../../core/widgets/page_frame.dart';
import '../domain/study_task.dart';
import '../domain/task_views.dart';
import '../state/tasks_controller.dart';
import '../widgets/task_editor_sheet.dart';
import '../widgets/task_tile.dart';

/// 全部任務：依時間分組，可切換完成狀態與類型。
class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  bool _showCompleted = false;

  /// null 表示不篩選類型。
  TaskKind? _kind;

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TasksController>().all;
    final inScope = tasks.where((t) => t.isDone == _showCompleted).toList();
    int count(TaskKind? kind) => kind == null
        ? inScope.length
        : inScope.where((t) => t.kind == kind).length;
    final visible = inScope.where((t) => _kind == null || t.kind == _kind);

    return PageFrame(
      title: '任務',
      floatingActionButton: AddTaskButton(kind: _kind ?? TaskKind.todo),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                expandedInsets: EdgeInsets.zero,
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('進行中')),
                  ButtonSegment(value: true, label: Text('已完成')),
                ],
                selected: {_showCompleted},
                onSelectionChanged: (s) =>
                    setState(() => _showCompleted = s.single),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final (kind, label) in const [
                    (null, '全部'),
                    (TaskKind.homework, '作業'),
                    (TaskKind.todo, '待辦'),
                  ])
                    ChoiceChip(
                      label: Text('$label ${count(kind)}'),
                      selected: _kind == kind,
                      onSelected: (_) => setState(() => _kind = kind),
                    ),
                ],
              ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: NowBuilder(
            builder: (context, now) => _showCompleted
                ? _CompletedList(completedTasks(visible), now: now)
                : _OpenList(
                    groupOpenTasks(visible, now),
                    now: now,
                    kind: _kind,
                  ),
          ),
        ),
      ],
    );
  }
}

class _OpenList extends StatelessWidget {
  const _OpenList(this.groups, {required this.now, required this.kind});

  final Map<TaskBucket, List<StudyTask>> groups;
  final DateTime now;
  final TaskKind? kind;

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) {
      return EmptyState(
        icon: Icons.task_alt,
        title: switch (kind) {
          TaskKind.homework => '沒有待交的作業',
          TaskKind.todo => '沒有待辦事項',
          null => '目前沒有進行中的任務',
        },
        message: '新增後會依到期日自動分組。',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: bucket, value: items) in groups.entries) ...[
          const SizedBox(height: AppSpacing.md),
          SectionHeader(
            bucket.label,
            trailing: Text('${items.length}', style: context.text.bodySmall),
          ),
          TaskGroup(items, now: now),
        ],
      ],
    );
  }
}

class _CompletedList extends StatelessWidget {
  const _CompletedList(this.tasks, {required this.now});

  final List<StudyTask> tasks;
  final DateTime now;

  @override
  Widget build(BuildContext context) => tasks.isEmpty
      ? const EmptyState(
          icon: Icons.inbox_outlined,
          title: '還沒有完成的任務',
          message: '勾選完成的項目會收在這裡，也可以隨時移回。',
        )
      : Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: TaskGroup(tasks, now: now),
        );
}
