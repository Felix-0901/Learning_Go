import 'package:material_ui/material_ui.dart';

/// 語意化色票。
///
/// 每個功能領域有固定的顏色：讀書時間是綠色、待辦是藍綠、作業是橘色、達標是金色，
/// 藍色只用在可以操作的元件。`*Soft` 是同色系的淡底，永遠搭配同名的前景色。
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.hairline,
    required this.ink,
    required this.inkSecondary,
    required this.inkFaint,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.study,
    required this.studySoft,
    required this.studyFill,
    required this.todo,
    required this.todoSoft,
    required this.homework,
    required this.homeworkSoft,
    required this.goal,
    required this.goalSoft,
    required this.goalFill,
    required this.danger,
    required this.onDanger,
    required this.dangerSoft,
  });

  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color hairline;
  final Color ink;
  final Color inkSecondary;
  final Color inkFaint;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color study;
  final Color studySoft;

  /// 圖表長條與進度環的填色，比文字用的 [study] 明亮。
  final Color studyFill;
  final Color todo;
  final Color todoSoft;
  final Color homework;
  final Color homeworkSoft;
  final Color goal;
  final Color goalSoft;
  final Color goalFill;
  final Color danger;
  final Color onDanger;
  final Color dangerSoft;

  static const light = AppPalette(
    background: Color(0xFFF5F7FA),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFEBEFF4),
    hairline: Color(0xFFDDE3EA),
    ink: Color(0xFF17202B),
    inkSecondary: Color(0xFF515D6D),
    inkFaint: Color(0xFF5F6B7B),
    accent: Color(0xFF175FD1),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFDDEBFF),
    study: Color(0xFF13754A),
    studySoft: Color(0xFFDFF3E7),
    studyFill: Color(0xFF23965D),
    todo: Color(0xFF0B706B),
    todoSoft: Color(0xFFDDF4F0),
    homework: Color(0xFFA94C08),
    homeworkSoft: Color(0xFFFFEDDD),
    goal: Color(0xFF7D5700),
    goalSoft: Color(0xFFFFF0C2),
    goalFill: Color(0xFFE0A100),
    danger: Color(0xFFBE2B35),
    onDanger: Color(0xFFFFFFFF),
    dangerSoft: Color(0xFFFFE9EA),
  );

  static const dark = AppPalette(
    background: Color(0xFF0F141A),
    surface: Color(0xFF171E27),
    surfaceMuted: Color(0xFF222B36),
    hairline: Color(0xFF2D3846),
    ink: Color(0xFFE8EDF3),
    inkSecondary: Color(0xFFADB8C6),
    inkFaint: Color(0xFF919EAF),
    accent: Color(0xFF82B4FF),
    onAccent: Color(0xFF07254D),
    accentSoft: Color(0xFF1A3352),
    study: Color(0xFF63CC97),
    studySoft: Color(0xFF17352A),
    studyFill: Color(0xFF3DA873),
    todo: Color(0xFF66CFC7),
    todoSoft: Color(0xFF143532),
    homework: Color(0xFFFFAC70),
    homeworkSoft: Color(0xFF3C2817),
    goal: Color(0xFFF5C94F),
    goalSoft: Color(0xFF3A3013),
    goalFill: Color(0xFFE3B341),
    danger: Color(0xFFFF9696),
    onDanger: Color(0xFF4A0A10),
    dangerSoft: Color(0xFF402025),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>()!;

  /// 色票只有明、暗兩組常數，不提供局部覆寫。
  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceMuted: mix(surfaceMuted, other.surfaceMuted),
      hairline: mix(hairline, other.hairline),
      ink: mix(ink, other.ink),
      inkSecondary: mix(inkSecondary, other.inkSecondary),
      inkFaint: mix(inkFaint, other.inkFaint),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentSoft: mix(accentSoft, other.accentSoft),
      study: mix(study, other.study),
      studySoft: mix(studySoft, other.studySoft),
      studyFill: mix(studyFill, other.studyFill),
      todo: mix(todo, other.todo),
      todoSoft: mix(todoSoft, other.todoSoft),
      homework: mix(homework, other.homework),
      homeworkSoft: mix(homeworkSoft, other.homeworkSoft),
      goal: mix(goal, other.goal),
      goalSoft: mix(goalSoft, other.goalSoft),
      goalFill: mix(goalFill, other.goalFill),
      danger: mix(danger, other.danger),
      onDanger: mix(onDanger, other.onDanger),
      dangerSoft: mix(dangerSoft, other.dangerSoft),
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => AppPalette.of(this);
  TextTheme get text => Theme.of(this).textTheme;
}
