import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_palette.dart';
import '../core/theme/app_spacing.dart';
import '../features/image_tool/pages/image_tool_page.dart';
import '../features/stats/pages/stats_page.dart';
import '../features/tasks/pages/tasks_page.dart';
import '../features/today/pages/today_page.dart';
import '../features/voice/pages/voice_page.dart';
import 'shell_navigation.dart';

Widget _pageFor(AppTab tab) => switch (tab) {
  AppTab.today => const TodayPage(),
  AppTab.tasks => const TasksPage(),
  AppTab.stats => const StatsPage(),
  AppTab.voice => const VoicePage(),
  AppTab.image => const ImageToolPage(),
};

/// 主畫面：手機用底部導覽列，寬螢幕改為側邊導覽。
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _tab = ShellNavigation();

  /// 分頁第一次打開才建立，之後保留狀態與捲動位置。
  final _visited = <AppTab>{AppTab.today};

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  void _select(int index) => _tab.value = AppTab.values[index];

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _tab,
      child: ValueListenableBuilder(
        valueListenable: _tab,
        builder: (context, tab, _) {
          _visited.add(tab);
          final pages = IndexedStack(
            index: tab.index,
            children: [
              for (final t in AppTab.values)
                _visited.contains(t)
                    ? TickerMode(enabled: t == tab, child: _pageFor(t))
                    : const SizedBox.shrink(),
            ],
          );
          // 在其他分頁按返回鍵先回到「今天」，而不是直接離開 App。
          return PopScope(
            canPop: tab == AppTab.today,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _tab.value = AppTab.today;
            },
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  switch (WindowSize.of(constraints.maxWidth)) {
                    WindowSize.compact => _BottomNavigation(
                      tab: tab,
                      onSelect: _select,
                      child: pages,
                    ),
                    final size => _SideNavigation(
                      tab: tab,
                      onSelect: _select,
                      extended: size == WindowSize.expanded,
                      child: pages,
                    ),
                  },
            ),
          );
        },
      ),
    );
  }
}

class _BottomNavigation extends StatelessWidget {
  const _BottomNavigation({
    required this.tab,
    required this.onSelect,
    required this.child,
  });

  final AppTab tab;
  final ValueChanged<int> onSelect;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: child,
    bottomNavigationBar: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.palette.hairline)),
      ),
      child: NavigationBar(
        selectedIndex: tab.index,
        onDestinationSelected: onSelect,
        destinations: [
          for (final t in AppTab.values)
            NavigationDestination(
              icon: Icon(t.icon),
              selectedIcon: Icon(t.selectedIcon),
              label: t.label,
            ),
        ],
      ),
    ),
  );
}

class _SideNavigation extends StatelessWidget {
  const _SideNavigation({
    required this.tab,
    required this.onSelect,
    required this.extended,
    required this.child,
  });

  final AppTab tab;
  final ValueChanged<int> onSelect;
  final bool extended;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: context.palette.hairline)),
          ),
          child: NavigationRail(
            extended: extended,
            minExtendedWidth: 200,
            labelType: extended
                ? NavigationRailLabelType.none
                : NavigationRailLabelType.all,
            leading: const SizedBox(height: AppSpacing.xs),
            selectedIndex: tab.index,
            onDestinationSelected: onSelect,
            destinations: [
              for (final t in AppTab.values)
                NavigationRailDestination(
                  icon: Icon(t.icon),
                  selectedIcon: Icon(t.selectedIcon),
                  label: Text(t.label),
                  padding: const EdgeInsets.symmetric(vertical: 2),
                ),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    ),
  );
}
