import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/feedback.dart';
import '../domain/study_task.dart';
import '../state/tasks_controller.dart';
import 'task_editor_sheet.dart';
import 'task_labels.dart';

/// 任務列表的一列：勾選完成、點擊編輯、左滑刪除，兩者都能復原。
class TaskTile extends StatefulWidget {
  TaskTile(this.task, {required this.now, this.showDivider = true})
    : super(key: ValueKey(task.id));

  final StudyTask task;
  final DateTime now;
  final bool showDivider;

  @override
  State<TaskTile> createState() => _TaskTileState();
}

class _TaskTileState extends State<TaskTile> {
  /// 文字與分隔線的起點。
  static const _textStart = 34.0;

  /// 勾選後先呈現打勾的樣子，停留片刻才從清單移走。
  bool? _optimisticDone;

  @override
  void didUpdateWidget(TaskTile old) {
    super.didUpdateWidget(old);
    if (old.task.isDone != widget.task.isDone) _optimisticDone = null;
  }

  Future<void> _toggle() async {
    if (_optimisticDone != null) return;
    final task = widget.task;
    final tasks = context.read<TasksController>();
    final done = !task.isDone;
    HapticFeedback.selectionClick();
    setState(() => _optimisticDone = done);
    await Future<void>.delayed(AppMotion.medium);

    // 先顯示訊息再更新狀態：更新後這一列可能已經不在畫面上。
    if (mounted) {
      showMessage(
        context,
        done ? '已完成「${task.title}」' : '已移回進行中',
        actionLabel: '復原',
        onAction: () => tasks.setDone(task.id, !done),
      );
    }
    await tasks.setDone(task.id, done);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final task = widget.task;
    final done = _optimisticDone ?? task.isDone;
    final overdue = task.isOverdue(widget.now);

    return Dismissible(
      key: ValueKey('dismiss-${task.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: p.dangerSoft,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.lg),
        child: Icon(Icons.delete_outline, color: p.danger),
      ),
      onDismissed: (_) => deleteTaskWithUndo(context, task),
      child: InkWell(
        onTap: () => showTaskEditor(context, existing: task),
        child: Column(
          children: [
            Row(
              children: [
                // 觸控範圍 48、方框 18，往左推 15 讓方框對齊頁面留白。
                Transform.translate(
                  offset: const Offset(-15, 0),
                  child: Semantics(
                    label: '${done ? '取消完成' : '完成'}：${task.title}',
                    child: SizedBox.square(
                      dimension: AppSpacing.minTapTarget,
                      child: Checkbox(
                        value: done,
                        onChanged: (_) => _toggle(),
                        side: BorderSide(color: task.tint(p), width: 2),
                        fillColor: WidgetStateProperty.resolveWith(
                          (s) => s.contains(WidgetState.selected)
                              ? task.tint(p)
                              : Colors.transparent,
                        ),
                        checkColor: p.surface,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Transform.translate(
                    offset: const Offset(
                      _textStart - AppSpacing.minTapTarget,
                      0,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodyLarge?.copyWith(
                              color: done ? p.inkFaint : p.ink,
                              decoration: done
                                  ? TextDecoration.lineThrough
                                  : null,
                              decorationColor: p.inkFaint,
                            ),
                          ),
                          Text.rich(
                            TextSpan(
                              text: '${task.kindLabel}・',
                              children: [
                                TextSpan(
                                  text: task.dueLabel(widget.now),
                                  style: overdue
                                      ? TextStyle(
                                          color: p.danger,
                                          fontWeight: FontWeight.w600,
                                        )
                                      : null,
                                ),
                              ],
                            ),
                            style: context.text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (widget.showDivider) const Divider(indent: _textStart),
          ],
        ),
      ),
    );
  }
}

/// 刪除並提供復原。
Future<void> deleteTaskWithUndo(BuildContext context, StudyTask task) async {
  final tasks = context.read<TasksController>();
  showMessage(
    context,
    '已刪除「${task.title}」',
    actionLabel: '復原',
    onAction: () => tasks.save(task),
  );
  await tasks.remove(task.id);
}

/// 一組任務，組內以細線分隔。
class TaskGroup extends StatelessWidget {
  const TaskGroup(this.tasks, {super.key, required this.now});

  final List<StudyTask> tasks;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, task) in tasks.indexed)
        TaskTile(task, now: now, showDivider: i < tasks.length - 1),
    ],
  );
}
