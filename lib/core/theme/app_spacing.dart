/// 間距、圓角與版面斷點。所有間距都落在 4／8 的格線上。
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  /// 觸控目標的最小邊長。
  static const double minTapTarget = 48;
}

abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 20;
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 260);
}

/// 依可用寬度分三級：手機、平板直向、平板橫向與桌面。
enum WindowSize {
  compact,
  medium,
  expanded;

  static const double mediumMinWidth = 600;
  static const double expandedMinWidth = 960;

  static WindowSize of(double width) {
    if (width >= expandedMinWidth) return expanded;
    if (width >= mediumMinWidth) return medium;
    return compact;
  }

  /// 頁面左右留白。
  double get gutter => this == compact ? AppSpacing.md : AppSpacing.lg;
}
