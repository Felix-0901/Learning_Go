import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_dependencies.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/page_frame.dart';
import '../../../core/widgets/sub_page.dart';
import '../../reminders/pages/reminders_page.dart';
import '../../timer/state/timer_controller.dart';
import '../../timer/widgets/focus_panel.dart';
import '../domain/backup.dart';
import '../state/settings_controller.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final goal = context.watch<TimerController>().goalSeconds;
    final daily = settings.dailyReminder;

    return SubPage(
      title: '設定',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader('外觀'),
          SegmentedButton<AppearanceMode>(
            expandedInsets: EdgeInsets.zero,
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: AppearanceMode.system, label: Text('跟隨系統')),
              ButtonSegment(value: AppearanceMode.light, label: Text('淺色')),
              ButtonSegment(value: AppearanceMode.dark, label: Text('深色')),
            ],
            selected: {settings.appearance},
            onSelectionChanged: (s) => settings.setAppearance(s.single),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader('讀書'),
          _Row(
            title: '每日目標',
            value: goal == null ? '未設定' : Formatters.duration(goal),
            onTap: () => editDailyGoal(context),
          ),
          const Divider(),
          _Row(
            title: '提醒',
            value: daily.enabled
                ? '每天 ${TimeOfDay(hour: daily.hour, minute: daily.minute).format(context)}'
                : '每日提醒未開啟',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const RemindersPage()),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader('資料'),
          Text(
            '所有資料只存在這台裝置上。備份檔包含任務、讀書紀錄與設定，不含錄音與影像。',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          _Row(title: '匯出備份', onTap: () => _export(context)),
          const Divider(),
          _Row(title: '從備份還原', onTap: () => _import(context)),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader('關於'),
          _Row(
            title: '開放原始碼授權',
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'LearningGO',
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> _export(BuildContext context) async {
    final deps = context.read<AppDependencies>();
    final now = context.read<Clock>()();
    try {
      final content = await Backup.export(deps.store, now);
      final saved = await FilePicker.saveFile(
        fileName: 'learninggo-${now.dayKey}.json',
        bytes: utf8.encode(content),
        mimeType: 'application/json',
      );
      if (saved != null && context.mounted) showMessage(context, '已匯出備份');
    } catch (e) {
      if (context.mounted) showMessage(context, '匯出失敗，請再試一次');
      debugPrint('Backup export failed: $e');
    }
  }

  static Future<void> _import(BuildContext context) async {
    final deps = context.read<AppDependencies>();
    final now = context.read<Clock>()();
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null) return;
      final backup = Backup.parse(utf8.decode(await file.readAsBytes()));
      if (!context.mounted) return;

      final s = backup.summary;
      final date = s.exportedAt == null
          ? ''
          : '這份備份建立於 ${Formatters.date(s.exportedAt!, now: now)}，';
      final ok = await confirm(
        context,
        title: '以備份取代目前資料？',
        message:
            '$date包含 ${s.homeworks} 件作業、${s.todos} 件待辦與 '
            '${s.studyDays} 天的讀書紀錄。目前的資料會被取代，無法復原。',
        confirmLabel: '取代',
        destructive: true,
      );
      if (!ok) return;
      await backup.restore(deps.store);
      await deps.load();
      if (context.mounted) showMessage(context, '已還原備份');
    } on BackupFormatException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    } catch (e) {
      if (context.mounted) showMessage(context, '讀取備份檔失敗');
      debugPrint('Backup import failed: $e');
    }
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.onTap, this.value});

  final String title;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.text.bodyLarge)),
          if (value != null)
            Text(
              value!,
              style: context.text.bodyMedium?.copyWith(
                color: context.palette.inkSecondary,
              ),
            ),
          const SizedBox(width: AppSpacing.xxs),
          // 圖示本身左右留白 8，往右推讓箭頭對齊分隔線右端。
          Transform.translate(
            offset: const Offset(8, 0),
            child: Icon(
              Icons.chevron_right_rounded,
              color: context.palette.inkFaint,
            ),
          ),
        ],
      ),
    ),
  );
}
