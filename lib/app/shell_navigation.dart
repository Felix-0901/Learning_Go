import 'package:material_ui/material_ui.dart';

enum AppTab {
  today('今天', Icons.today_outlined, Icons.today),
  tasks('任務', Icons.check_circle_outline, Icons.check_circle),
  stats('統計', Icons.bar_chart_outlined, Icons.bar_chart_rounded),
  voice('語音', Icons.mic_none_rounded, Icons.mic_rounded),
  image('影像', Icons.image_outlined, Icons.image);

  const AppTab(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// 目前的主要分頁。頁面內的「查看全部」等連結也透過它切換。
class ShellNavigation extends ValueNotifier<AppTab> {
  ShellNavigation() : super(AppTab.today);
}
