import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/now_builder.dart';
import '../../../core/widgets/page_frame.dart';
import '../../../core/widgets/sub_page.dart';
import '../../settings/state/settings_controller.dart';
import '../../tasks/state/tasks_controller.dart';
import '../../tasks/widgets/task_editor_sheet.dart';
import '../domain/notification_gateway.dart';
import '../domain/reminder_plan.dart';
import '../state/reminder_scheduler.dart';

/// 每日提醒的設定，以及已排定的作業提醒。
class RemindersPage extends StatelessWidget {
  const RemindersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheduler = context.watch<ReminderScheduler>();
    final homeworks = context.watch<TasksController>().homeworks;

    return SubPage(
      title: '提醒',
      child: NowBuilder(
        builder: (context, now) {
          final upcoming = ReminderPlan.upcomingHomework(homeworks, now);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AccessNotice(
                access: scheduler.access,
                punctual: scheduler.punctual,
              ),
              const _DailyReminderSection(),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader('即將提醒的作業'),
              if (upcoming.isEmpty)
                const EmptyState(
                  icon: Icons.notifications_none,
                  title: '沒有排定的提醒',
                  message: '新增作業時選擇提醒時間，就會列在這裡。',
                )
              else
                for (final (i, hw) in upcoming.indexed) ...[
                  if (i > 0) const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(hw.title),
                    subtitle: Text.rich(
                      TextSpan(
                        text: '${Formatters.relativeDay(hw.due, now: now)}截止・',
                        children: [
                          TextSpan(
                            text:
                                '${Formatters.dateTime(hw.reminder.at!, now: now)} 提醒',
                            style: TextStyle(
                              color: context.palette.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    onTap: () => showTaskEditor(context, existing: hw),
                  ),
                ],
            ],
          );
        },
      ),
    );
  }
}

/// 通知不可用時的說明；可用時不佔空間。
class AccessNotice extends StatelessWidget {
  const AccessNotice({super.key, required this.access, required this.punctual});

  final NotificationAccess access;
  final bool punctual;

  @override
  Widget build(BuildContext context) {
    final notice = switch (access) {
      NotificationAccess.granted when punctual => null,
      NotificationAccess.granted => Notice(
        title: '倒數結束的通知可能延後',
        message: 'Android 需要另外允許「鬧鐘和提醒」，計時結束才能準時通知。',
        actions: [
          OutlinedButton(
            onPressed: context.read<ReminderScheduler>().requestPunctual,
            child: const Text('允許準時通知'),
          ),
        ],
      ),
      NotificationAccess.unsupported => const Notice(
        title: '此平台不支援通知',
        message: '提醒設定會保存下來，在 Android、iOS 或 macOS 版 App 上才會送出。',
      ),
      NotificationAccess.denied => Notice(
        tone: NoticeTone.warning,
        title: '尚未允許通知',
        message: '允許後，作業提醒與計時結束才會通知你。若已經拒絕過，請到系統設定開啟。',
        actions: [
          OutlinedButton(
            onPressed: context.read<ReminderScheduler>().ensureAccess,
            child: const Text('允許通知'),
          ),
        ],
      ),
    };
    if (notice == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: notice,
    );
  }
}

class _DailyReminderSection extends StatelessWidget {
  const _DailyReminderSection();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final daily = settings.dailyReminder;
    final time = TimeOfDay(hour: daily.hour, minute: daily.minute);

    return Column(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('每日讀書提醒'),
          subtitle: const Text('每天同一時間提醒你看看今天的任務'),
          value: daily.enabled,
          onChanged: (enabled) async {
            final scheduler = context.read<ReminderScheduler>();
            await settings.setDailyReminder(daily.copyWith(enabled: enabled));
            if (enabled) await scheduler.ensureAccess();
          },
        ),
        if (daily.enabled) ...[
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('提醒時間'),
            trailing: Text(
              time.format(context),
              style: context.text.titleSmall?.copyWith(
                color: context.palette.accent,
              ),
            ),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: time,
              );
              if (picked == null) return;
              await settings.setDailyReminder(
                daily.copyWith(minuteOfDay: picked.hour * 60 + picked.minute),
              );
            },
          ),
        ],
      ],
    );
  }
}
