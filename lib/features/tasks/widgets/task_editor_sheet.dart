import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/id.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../reminders/domain/notification_gateway.dart';
import '../../reminders/state/reminder_scheduler.dart';
import '../domain/homework_reminder.dart';
import '../domain/study_task.dart';
import '../state/tasks_controller.dart';
import 'task_labels.dart';
import 'task_tile.dart';

Future<void> showTaskEditor(
  BuildContext context, {
  StudyTask? existing,
  TaskKind kind = TaskKind.todo,
}) => showAppSheet(
  context,
  (_) => TaskEditorSheet(existing: existing, initialKind: kind),
);

/// 新增與編輯待辦、作業共用的表單。
class TaskEditorSheet extends StatefulWidget {
  const TaskEditorSheet({
    super.key,
    this.existing,
    this.initialKind = TaskKind.todo,
  });

  final StudyTask? existing;
  final TaskKind initialKind;

  @override
  State<TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<TaskEditorSheet> {
  late final DateTime _now = context.read<Clock>()();
  late final StudyTask? _existing = widget.existing;
  late final _title = TextEditingController(text: _existing?.title);
  late final _note = TextEditingController(text: _existing?.note);

  late TaskKind _kind = _existing?.kind ?? widget.initialKind;
  late DateTime _dueDay = (_existing?.due ?? _now.addDays(1)).dateOnly;
  TimeOfDay? _dueTime;
  ReminderRule _rule = ReminderRule.none;
  DateTime? _customReminder;
  int? _color;
  bool _showTitleError = false;

  @override
  void initState() {
    super.initState();
    if (_existing case final HomeworkTask hw) {
      if (hw.hasDueTime) _dueTime = TimeOfDay.fromDateTime(hw.due);
      _rule = hw.reminder.rule;
      _customReminder = hw.reminder.at;
      _color = hw.color;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  DateTime get _due {
    final time = _dueTime;
    return time == null
        ? _dueDay
        : _dueDay.add(Duration(hours: time.hour, minutes: time.minute));
  }

  HomeworkReminder get _reminder => HomeworkReminder.resolve(
    _rule,
    due: _dueDay,
    deadline: _dueTime == null ? _dueDay.addDays(1) : _due,
    customAt: _customReminder,
  );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDay,
      firstDate: _dueDay.isBefore(_now) ? _dueDay : _now.dateOnly,
      lastDate: DateTime(_now.year + 10, 12, 31),
    );
    if (picked != null) setState(() => _dueDay = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _dueTime ?? const TimeOfDay(hour: 23, minute: 59),
    );
    if (picked != null) setState(() => _dueTime = picked);
  }

  Future<void> _selectRule(ReminderRule rule) async {
    if (rule == ReminderRule.custom) {
      final initial = _customReminder ?? _dueDay.add(const Duration(hours: 9));
      final first = _now.dateOnly;
      final date = await showDatePicker(
        context: context,
        initialDate: initial.isBefore(first) ? first : initial,
        firstDate: first,
        lastDate: DateTime(_now.year + 10, 12, 31),
        helpText: '選擇提醒日期',
      );
      if (date == null || !mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(initial),
        helpText: '選擇提醒時間',
      );
      if (time == null || !mounted) return;
      _customReminder = date.dateOnly.add(
        Duration(hours: time.hour, minutes: time.minute),
      );
    }
    setState(() => _rule = rule);
    if (rule == ReminderRule.none) return;
    final scheduler = context.read<ReminderScheduler>();
    await scheduler.ensureAccess();
  }

  void _submit() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _showTitleError = true);
      return;
    }
    final id = _existing?.id ?? newId();
    final note = _note.text.trim();
    final StudyTask task = switch (_kind) {
      TaskKind.todo => TodoTask(
        id: id,
        title: title,
        note: note,
        due: _dueDay,
        doneAt: _existing?.doneAt,
      ),
      TaskKind.homework => HomeworkTask(
        id: id,
        title: title,
        note: note,
        due: _due,
        hasDueTime: _dueTime != null,
        doneAt: _existing?.doneAt,
        reminder: _reminder,
        color: _color,
      ),
    };
    context.read<TasksController>().save(task);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final editing = _existing != null;
    return SheetFrame(
      title: editing ? '編輯${_existing.kindLabel}' : '新增任務',
      trailing: editing
          ? IconButton(
              tooltip: '刪除',
              icon: Icon(Icons.delete_outline, color: context.palette.danger),
              onPressed: () {
                deleteTaskWithUndo(context, _existing);
                Navigator.pop(context);
              },
            )
          : null,
      footer: FilledButton(
        onPressed: _submit,
        child: Text(editing ? '儲存' : '新增${_kindLabel(_kind)}'),
      ),
      children: [
        if (!editing)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: SegmentedButton<TaskKind>(
              expandedInsets: EdgeInsets.zero,
              showSelectedIcon: false,
              segments: [
                for (final kind in TaskKind.values)
                  ButtonSegment(value: kind, label: Text(_kindLabel(kind))),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.single),
            ),
          ),
        TextField(
          controller: _title,
          autofocus: !editing,
          textInputAction: TextInputAction.next,
          style: context.text.bodyLarge,
          decoration: InputDecoration(
            hintText: _kind == TaskKind.todo ? '要做什麼？' : '作業名稱',
            errorText: _showTitleError ? '請輸入標題' : null,
          ),
          onChanged: (_) {
            if (_showTitleError) setState(() => _showTitleError = false);
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _note,
          minLines: 2,
          maxLines: 5,
          style: context.text.bodyLarge,
          decoration: const InputDecoration(hintText: '備註（選填）'),
        ),
        const FieldLabel('到期日'),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final (label, day) in _quickDays)
              ChoiceChip(
                label: Text(label),
                selected: _dueDay.isSameDay(day),
                onSelected: (_) => setState(() => _dueDay = day),
              ),
            ActionChip(
              avatar: const Icon(Icons.calendar_today_outlined, size: 16),
              label: Text(
                _quickDays.any((d) => d.$2.isSameDay(_dueDay))
                    ? '選日期'
                    : Formatters.relativeDay(_dueDay, now: _now),
              ),
              onPressed: _pickDate,
            ),
          ],
        ),
        if (_kind == TaskKind.homework) ..._homeworkFields(context),
      ],
    );
  }

  List<(String, DateTime)> get _quickDays => [
    ('今天', _now.dateOnly),
    ('明天', _now.addDays(1)),
    ('一週後', _now.addDays(7)),
  ];

  List<Widget> _homeworkFields(BuildContext context) {
    final p = context.palette;
    final reminder = _reminder;
    final access = context.watch<ReminderScheduler>().access;
    final tags = {
      ...homeworkTagColors,
      if (_color != null && !homeworkTagColors.containsKey(_color))
        _color!: '目前的顏色',
    };

    return [
      const FieldLabel('截止時間'),
      Row(
        children: [
          ActionChip(
            avatar: const Icon(Icons.schedule, size: 16),
            label: Text(_dueTime?.format(context) ?? '當天結束前'),
            onPressed: _pickTime,
          ),
          if (_dueTime != null)
            TextButton(
              onPressed: () => setState(() => _dueTime = null),
              child: const Text('不指定'),
            ),
        ],
      ),
      const FieldLabel('提醒'),
      Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          for (final rule in ReminderRule.values)
            ChoiceChip(
              label: Text(rule.label),
              selected: _rule == rule,
              onSelected: (_) => _selectRule(rule),
            ),
        ],
      ),
      if (reminder.at != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: _ReminderHint(at: reminder.at!, now: _now, access: access),
        ),
      const FieldLabel('標籤色'),
      // 觸控範圍比圓點大，往左推 9 讓第一個圓點對齊其他欄位。
      Transform.translate(
        offset: const Offset(-9, 0),
        child: Wrap(
          spacing: AppSpacing.xxs,
          children: [
            for (final MapEntry(key: value, value: name) in tags.entries)
              _ColorDot(
                color: Color(value),
                name: name,
                selected: _color == value,
                ring: p.ink,
                onTap: () =>
                    setState(() => _color = _color == value ? null : value),
              ),
          ],
        ),
      ),
    ];
  }

  static String _kindLabel(TaskKind kind) =>
      kind == TaskKind.todo ? '待辦' : '作業';
}

/// 說明提醒會在何時送出，或為什麼不會送出。
class _ReminderHint extends StatelessWidget {
  const _ReminderHint({
    required this.at,
    required this.now,
    required this.access,
  });

  final DateTime at;
  final DateTime now;
  final NotificationAccess access;

  @override
  Widget build(BuildContext context) {
    final when = Formatters.dateTime(at, now: now);
    final (message, isProblem) = switch (access) {
      _ when !at.isAfter(now) => ('$when 已經過了，不會送出提醒', true),
      NotificationAccess.unsupported => ('此平台不支援通知，提醒只會記錄下來', true),
      NotificationAccess.denied => ('系統通知已關閉，請到設定開啟後才會提醒', true),
      NotificationAccess.granted => ('將在 $when 提醒', false),
    };
    return Text(
      message,
      style: context.text.bodySmall?.copyWith(
        color: isProblem ? context.palette.homework : null,
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.name,
    required this.selected,
    required this.ring,
    required this.onTap,
  });

  final Color color;
  final String name;
  final bool selected;
  final Color ring;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '標籤色：$name',
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          width: 40,
          height: AppSpacing.minTapTarget,
          child: Center(
            child: AnimatedContainer(
              duration: AppMotion.fast,
              width: 28,
              height: 28,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? ring : Colors.transparent,
                  width: 2,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 提供給頁面使用的懸浮新增按鈕。
class AddTaskButton extends StatelessWidget {
  const AddTaskButton({super.key, this.kind = TaskKind.todo});

  final TaskKind kind;

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
    heroTag: null,
    onPressed: () => showTaskEditor(context, kind: kind),
    icon: const Icon(Icons.add),
    label: const Text('新增任務'),
  );
}

/// 清單為空時的快捷新增。
class AddTaskAction extends StatelessWidget {
  const AddTaskAction({super.key, required this.label, required this.kind});

  final String label;
  final TaskKind kind;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: () => showTaskEditor(context, kind: kind),
    icon: const Icon(Icons.add, size: 20),
    label: Text(label),
  );
}
