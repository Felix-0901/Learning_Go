import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/app/demo_data.dart';
import 'package:learning_go/app/shell_navigation.dart';
import 'package:learning_go/features/reminders/pages/reminders_page.dart';
import 'package:learning_go/features/settings/pages/settings_page.dart';
import 'package:learning_go/features/tasks/domain/study_task.dart';
import 'package:learning_go/features/tasks/widgets/task_editor_sheet.dart';
import 'package:learning_go/features/timer/pages/timer_page.dart';
import 'package:learning_go/features/voice/pages/voice_note_page.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_app.dart';

/// 各尺寸與放大字級下都不應該溢位；溢位在測試中會以例外呈現。
void main() {
  const sizes = {
    '小手機': Size(360, 640),
    '一般手機': Size(390, 844),
    '平板直向': Size(834, 1112),
    '桌面': Size(1280, 800),
  };
  final now = DateTime(2026, 3, 12, 19, 40);
  TestApp demo() => TestApp(now: now, data: demoStore(now).data);

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('$name，字級 $scale：所有分頁', (tester) async {
        await demo().pump(tester, size: size, textScale: scale);
        for (final tab in AppTab.values) {
          await tester.tap(find.text(tab.label).last);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: tab.label);
        }
      });

      testWidgets('$name，字級 $scale：次層頁面', (tester) async {
        for (final page in <Widget>[
          const TimerPage(),
          const RemindersPage(),
          const SettingsPage(),
          const VoiceNotePage(noteId: 'v1'),
          const VoiceNotePage(noteId: 'v3'),
          const Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: TaskEditorSheet(initialKind: TaskKind.homework),
            ),
          ),
        ]) {
          await demo().pump(tester, size: size, textScale: scale, home: page);
          expect(tester.takeException(), isNull, reason: '$page');
        }
      });
    }
  }

  testWidgets('手機用底部導覽，寬螢幕改用側邊導覽', (tester) async {
    await demo().pump(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    tester.view.physicalSize = const Size(834, 1112);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsOneWidget);
  });

  testWidgets('觸控目標、文字對比與標籤符合無障礙準則', (tester) async {
    final handle = tester.ensureSemantics();
    await demo().pump(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}
