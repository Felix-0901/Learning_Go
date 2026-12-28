import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../domain/study_stats.dart';

/// 一根長條的資料。
class ChartBar {
  const ChartBar({
    required this.minutes,
    required this.semanticLabel,
    this.axisLabel,
    this.muted = false,
  });

  final int minutes;

  /// 橫軸文字；null 表示這一格不標示（月檢視只標部分日期）。
  final String? axisLabel;
  final String semanticLabel;

  /// 還沒到的日子：標籤較淡，也不能選取。
  final bool muted;

  bool get selectable => !muted;
}

/// 單一序列的分鐘長條圖。
///
/// 整個欄位都是點擊範圍；滑鼠移入或鍵盤焦點會選取該欄，讀數由外層顯示。
class StudyBarChart extends StatelessWidget {
  const StudyBarChart({
    super.key,
    required this.bars,
    required this.selected,
    required this.onSelect,
    this.goalMinutes,
    this.plotHeight = 176,
    this.maxBarWidth = 24,
  });

  final List<ChartBar> bars;
  final int? selected;
  final ValueChanged<int> onSelect;
  final int? goalMinutes;
  final double plotHeight;
  final double maxBarWidth;

  static const _axisWidth = 52.0;
  static const _labelHeight = 28.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final peak = bars.fold(0, (m, b) => b.minutes > m ? b.minutes : m);
    final goal = goalMinutes;
    // 目標線要畫得進來，但目標遠高於實際時不該把長條壓扁。
    final showGoal = goal != null && goal <= peak * 3 && peak > 0;
    final axis = minuteAxis(showGoal && goal > peak ? goal : peak);
    final ticks = axis.max ~/ axis.step;
    final labelStyle = context.text.labelSmall!.copyWith(
      color: p.inkFaint,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    double y(int minutes) => plotHeight * (1 - minutes / axis.max);

    return SizedBox(
      height: plotHeight + _labelHeight + 8,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i <= ticks; i++) ...[
            Positioned(
              left: 0,
              width: _axisWidth - AppSpacing.xs,
              top: 8 + y(i * axis.step) - 8,
              child: ExcludeSemantics(
                child: Text(
                  _tickLabel(i * axis.step, axis.step),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  softWrap: false,
                  textScaler: TextScaler.noScaling,
                  style: labelStyle,
                ),
              ),
            ),
            Positioned(
              left: _axisWidth,
              right: 0,
              top: 8 + y(i * axis.step) - 0.5,
              height: 1,
              child: ColoredBox(color: p.hairline),
            ),
          ],
          Positioned(
            left: _axisWidth,
            right: 0,
            top: 8,
            bottom: 0,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, bar) in bars.indexed)
                  Expanded(
                    child: _Column(
                      bar: bar,
                      fraction: bar.minutes / axis.max,
                      selected: i == selected,
                      dimmed: selected != null && i != selected,
                      plotHeight: plotHeight,
                      maxBarWidth: maxBarWidth,
                      labelStyle: labelStyle,
                      onSelect: bar.selectable ? () => onSelect(i) : null,
                    ),
                  ),
              ],
            ),
          ),
          if (showGoal)
            Positioned(
              left: _axisWidth,
              right: 0,
              top: 8 + y(goal) - 0.75,
              height: 1.5,
              child: IgnorePointer(
                child: CustomPaint(painter: _DashedLine(p.inkSecondary)),
              ),
            ),
        ],
      ),
    );
  }

  static String _tickLabel(int minutes, int step) {
    if (minutes == 0) return '0';
    if (step < 60) return '$minutes 分';
    final hours = minutes / 60;
    return hours == hours.roundToDouble()
        ? '${hours.round()} 小時'
        : '${hours.toStringAsFixed(1)} 小時';
  }
}

class _Column extends StatelessWidget {
  const _Column({
    required this.bar,
    required this.fraction,
    required this.selected,
    required this.dimmed,
    required this.plotHeight,
    required this.maxBarWidth,
    required this.labelStyle,
    required this.onSelect,
  });

  final ChartBar bar;
  final double fraction;
  final bool selected;
  final bool dimmed;
  final double plotHeight;
  final double maxBarWidth;
  final TextStyle labelStyle;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final height = bar.minutes == 0
        ? 0.0
        : (plotHeight * fraction).clamp(2.0, plotHeight);
    return Semantics(
      button: onSelect != null,
      selected: selected,
      label: bar.semanticLabel,
      excludeSemantics: true,
      onTap: onSelect,
      child: FocusableActionDetector(
        enabled: onSelect != null,
        mouseCursor: onSelect == null
            ? MouseCursor.defer
            : SystemMouseCursors.click,
        onShowHoverHighlight: (hovering) {
          if (hovering) onSelect?.call();
        },
        onShowFocusHighlight: (focused) {
          if (focused) onSelect?.call();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onSelect == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onSelect!();
                },
          child: Column(
            children: [
              SizedBox(
                height: plotHeight,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: LayoutBuilder(
                    builder: (context, c) => AnimatedContainer(
                      duration: AppMotion.medium,
                      curve: Curves.easeOut,
                      // 欄寬扣掉 2 的間隔，且不超過上限。
                      width: (c.maxWidth * 0.62).clamp(
                        2.0,
                        maxBarWidth.clamp(2.0, c.maxWidth),
                      ),
                      height: height,
                      decoration: BoxDecoration(
                        // 用不透明的淡色，格線才不會透出來。
                        color: dimmed
                            ? Color.lerp(p.background, p.studyFill, 0.45)
                            : p.studyFill,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(c.maxWidth < 16 ? 2 : 4),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: OverflowBox(
                  maxWidth: 48,
                  child: Center(
                    child: Text(
                      bar.axisLabel ?? '',
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: labelStyle.copyWith(
                        color: selected
                            ? p.ink
                            : bar.muted
                            ? p.inkFaint.withValues(alpha: 0.6)
                            : p.inkFaint,
                        fontWeight: selected ? FontWeight.w700 : null,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedLine extends CustomPainter {
  const _DashedLine(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += 10) {
      canvas.drawLine(
        Offset(x, y),
        Offset((x + 6).clamp(0, size.width), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedLine old) => old.color != color;
}
