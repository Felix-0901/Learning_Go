import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../timer/domain/study_log.dart';

/// 一天 24 小時的讀書時段。
class DayTimeline extends StatelessWidget {
  const DayTimeline(this.blocks, {super.key});

  final List<StudyBlock> blocks;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final labels = context.text.labelSmall!.copyWith(
      color: p.inkFaint,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      label: blocks.isEmpty
          ? '沒有時段紀錄'
          : '共 ${blocks.length} 段：${blocks.map(_describe).join('、')}',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: 28,
            width: double.infinity,
            child: CustomPaint(
              painter: _TimelinePainter(
                blocks,
                fill: p.studyFill,
                track: p.surfaceMuted,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          SizedBox(
            height: 16,
            width: double.infinity,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final hour in const [0, 6, 12, 18, 24])
                  Align(
                    // 依時間比例定位；頭尾靠邊，中間置中於刻度。
                    alignment: Alignment(hour / 12 - 1, 0),
                    child: FractionalTranslation(
                      translation: Offset(
                        hour == 0 || hour == 24 ? 0 : hour / 24 - 0.5,
                        0,
                      ),
                      child: Text(
                        hour == 24 ? '24 時' : '$hour',
                        style: labels,
                        textScaler: TextScaler.noScaling,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _describe(StudyBlock b) {
    String fmt(int m) => '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
    return '${fmt(b.startMinute)} 到 ${fmt(b.endMinute)}';
  }
}

class _TimelinePainter extends CustomPainter {
  const _TimelinePainter(
    this.blocks, {
    required this.fill,
    required this.track,
  });

  final List<StudyBlock> blocks;
  final Color fill;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(6),
    );
    canvas.drawRRect(bounds, Paint()..color = track);
    canvas.clipRRect(bounds);
    final paint = Paint()..color = fill;
    for (final b in blocks) {
      final left = size.width * b.startMinute / 1440;
      // 很短的時段至少畫 2，才看得到。
      final width = (size.width * b.minutes / 1440).clamp(2.0, size.width);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 0, width, size.height),
          const Radius.circular(3),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_TimelinePainter old) =>
      old.blocks != blocks || old.fill != fill || old.track != track;
}
