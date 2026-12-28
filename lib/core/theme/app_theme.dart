import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'app_spacing.dart';

/// 由 [AppPalette] 組出整份 ThemeData，元件外觀只在這裡定義一次。
abstract final class AppTheme {
  static final ThemeData light = _build(AppPalette.light, Brightness.light);
  static final ThemeData dark = _build(AppPalette.dark, Brightness.dark);

  /// 等寬數字，計時與統計數值變動時才不會左右跳動。
  static const tabularFigures = [FontFeature.tabularFigures()];

  /// 系統字型沒有中文字符時的備援順序，確保取到臺灣字形。
  static const _cjkFallback = [
    'PingFang TC',
    'Noto Sans TC',
    'Noto Sans CJK TC',
    'Microsoft JhengHei',
  ];

  static ThemeData _build(AppPalette p, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: p.onAccent,
      primaryContainer: p.accentSoft,
      onPrimaryContainer: p.accent,
      secondary: p.study,
      onSecondary: p.surface,
      secondaryContainer: p.accentSoft,
      onSecondaryContainer: p.accent,
      tertiary: p.homework,
      onTertiary: p.surface,
      error: p.danger,
      onError: p.onDanger,
      errorContainer: p.dangerSoft,
      onErrorContainer: p.danger,
      surface: p.surface,
      onSurface: p.ink,
      onSurfaceVariant: p.inkSecondary,
      surfaceContainerLowest: p.surface,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surface,
      surfaceContainerHighest: p.surfaceMuted,
      outline: p.inkFaint,
      outlineVariant: p.hairline,
      inverseSurface: p.ink,
      onInverseSurface: p.background,
      inversePrimary: p.accentSoft,
      scrim: Colors.black,
      shadow: Colors.black,
    );
    final text = _textTheme(p);
    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );
    const controlSize = Size(64, AppSpacing.minTapTarget);
    const controlPadding = EdgeInsets.symmetric(horizontal: AppSpacing.md + 4);

    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      dividerColor: p.hairline,
      textTheme: text,
      fontFamilyFallback: _cjkFallback,
      splashFactory: InkSparkle.splashFactory,
      extensions: [p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      dividerTheme: DividerThemeData(color: p.hairline, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: p.inkSecondary, size: 24),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: controlSize,
          padding: controlPadding,
          shape: controlShape,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: controlSize,
          padding: controlPadding,
          shape: controlShape,
          foregroundColor: p.ink,
          side: BorderSide(color: p.hairline),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, AppSpacing.minTapTarget),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          shape: controlShape,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(AppSpacing.minTapTarget),
          foregroundColor: p.inkSecondary,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 3,
        highlightElevation: 2,
        extendedTextStyle: text.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg - 4),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(56, 44)),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: p.hairline)),
          shape: WidgetStatePropertyAll(controlShape),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.accentSoft : p.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return p.inkFaint;
            return s.contains(WidgetState.selected) ? p.accent : p.inkSecondary;
          }),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: p.accentSoft,
        side: BorderSide(color: p.hairline),
        shape: const StadiumBorder(),
        showCheckmark: false,
        labelStyle: text.labelMedium?.copyWith(color: p.inkSecondary),
        secondaryLabelStyle: text.labelMedium?.copyWith(color: p.accent),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: p.surface,
        hintStyle: text.bodyLarge?.copyWith(color: p.inkFaint),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        enabledBorder: field(p.hairline),
        disabledBorder: field(p.hairline),
        focusedBorder: field(p.accent, 2),
        errorBorder: field(p.danger),
        focusedErrorBorder: field(p.danger, 2),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.accent,
        selectionColor: p.accent.withValues(alpha: 0.24),
        selectionHandleColor: p.accent,
      ),
      checkboxTheme: CheckboxThemeData(
        side: BorderSide(color: p.inkFaint, width: 1.8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.accentSoft,
        elevation: 0,
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 24,
            color: s.contains(WidgetState.selected) ? p.accent : p.inkFaint,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelSmall!.copyWith(
            color: s.contains(WidgetState.selected) ? p.accent : p.inkFaint,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.accentSoft,
        selectedIconTheme: IconThemeData(size: 24, color: p.accent),
        unselectedIconTheme: IconThemeData(size: 24, color: p.inkFaint),
        selectedLabelTextStyle: text.labelMedium?.copyWith(color: p.accent),
        unselectedLabelTextStyle: text.labelMedium?.copyWith(
          color: p.inkSecondary,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.background,
        modalBackgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: p.hairline,
        showDragHandle: true,
        clipBehavior: Clip.antiAlias,
        constraints: const BoxConstraints(maxWidth: 560),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.lg),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyLarge?.copyWith(color: p.inkSecondary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        headerForegroundColor: p.ink,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: p.surface,
        dialBackgroundColor: p.surfaceMuted,
        hourMinuteColor: p.surfaceMuted,
        dayPeriodColor: p.accentSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: p.background),
        actionTextColor: brightness == Brightness.light
            ? AppPalette.dark.accent
            : AppPalette.light.accent,
        shape: controlShape,
        insetPadding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: controlShape,
        textStyle: text.bodyLarge,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.accent,
        linearTrackColor: p.surfaceMuted,
        circularTrackColor: Colors.transparent,
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? Colors.transparent
              : p.inkFaint,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.inkSecondary,
        titleTextStyle: text.bodyLarge,
        subtitleTextStyle: text.bodySmall?.copyWith(color: p.inkSecondary),
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        minVerticalPadding: AppSpacing.sm,
      ),
      tabBarTheme: TabBarThemeData(
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge,
        labelColor: p.accent,
        unselectedLabelColor: p.inkSecondary,
        dividerColor: p.hairline,
        indicatorSize: TabBarIndicatorSize.tab,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.ink,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        textStyle: text.labelMedium?.copyWith(color: p.background),
      ),
    );
  }

  static TextTheme _textTheme(AppPalette p) {
    // 中文字身偏上，平均分配行高才會在按鈕與列表中視覺置中。
    TextStyle style(
      double size,
      double lineHeight,
      FontWeight weight, {
      Color? color,
    }) => TextStyle(
      fontSize: size,
      height: lineHeight / size,
      fontWeight: weight,
      letterSpacing: 0,
      color: color ?? p.ink,
      leadingDistribution: TextLeadingDistribution.even,
    );

    return TextTheme(
      displayLarge: style(56, 64, FontWeight.w600),
      displayMedium: style(44, 52, FontWeight.w600),
      displaySmall: style(34, 42, FontWeight.w600),
      headlineLarge: style(30, 40, FontWeight.w700),
      headlineMedium: style(28, 36, FontWeight.w700),
      headlineSmall: style(24, 32, FontWeight.w700),
      titleLarge: style(20, 28, FontWeight.w700),
      titleMedium: style(17, 24, FontWeight.w600),
      titleSmall: style(15, 22, FontWeight.w600),
      bodyLarge: style(16, 24, FontWeight.w400),
      bodyMedium: style(15, 22, FontWeight.w400),
      bodySmall: style(13, 20, FontWeight.w400, color: p.inkSecondary),
      labelLarge: style(15, 20, FontWeight.w600),
      labelMedium: style(13, 18, FontWeight.w600),
      labelSmall: style(12, 16, FontWeight.w500, color: p.inkSecondary),
    );
  }
}
