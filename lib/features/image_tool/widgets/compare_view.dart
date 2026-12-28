import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';

/// 左右滑動比較原圖與強化結果。
class CompareView extends StatefulWidget {
  const CompareView({
    super.key,
    required this.original,
    required this.enhanced,
    this.enhancedOpacity = 1,
    this.beforeLabel = '原圖',
    this.afterLabel = '強化後',
  });

  final Widget original;
  final Widget enhanced;

  /// 強度調整等同於把強化結果以這個透明度疊在原圖上，不必重新運算。
  final double enhancedOpacity;
  final String beforeLabel;
  final String afterLabel;

  @override
  State<CompareView> createState() => _CompareViewState();
}

class _CompareViewState extends State<CompareView> {
  double _split = 0.5;

  void _moveTo(double dx, double width) =>
      setState(() => _split = (dx / width).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final x = width * _split;
        return Semantics(
          slider: true,
          label: '比較原圖與強化結果',
          value: '${(100 - _split * 100).round()}% 顯示強化後',
          increasedValue: '向右',
          decreasedValue: '向左',
          onIncrease: () => _moveTo(x + width * 0.1, width),
          onDecrease: () => _moveTo(x - width * 0.1, width),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _moveTo(d.localPosition.dx, width),
            onHorizontalDragUpdate: (d) => _moveTo(d.localPosition.dx, width),
            child: Stack(
              fit: StackFit.expand,
              children: [
                widget.original,
                ClipRect(
                  clipper: _RightOf(_split),
                  child: Opacity(
                    opacity: widget.enhancedOpacity,
                    child: widget.enhanced,
                  ),
                ),
                Positioned(
                  left: AppSpacing.xs,
                  bottom: AppSpacing.xs,
                  child: _Tag(widget.beforeLabel, visible: _split > 0.2),
                ),
                Positioned(
                  right: AppSpacing.xs,
                  bottom: AppSpacing.xs,
                  child: _Tag(widget.afterLabel, visible: _split < 0.8),
                ),
                Positioned(
                  left: x - 1,
                  top: 0,
                  bottom: 0,
                  width: 2,
                  child: const ColoredBox(color: Colors.white),
                ),
                Positioned(
                  left: x - 18,
                  top: 0,
                  bottom: 0,
                  width: 36,
                  child: Center(
                    child: Container(
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppPalette.light.hairline),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.code_rounded,
                          size: 20,
                          color: AppPalette.light.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RightOf extends CustomClipper<Rect> {
  const _RightOf(this.split);

  final double split;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(size.width * split, 0, size.width, size.height);

  @override
  bool shouldReclip(_RightOf old) => old.split != split;
}

/// 疊在照片上的文字，不受明暗主題影響。
class _Tag extends StatelessWidget {
  const _Tag(this.label, {required this.visible});

  final String label;
  final bool visible;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: visible ? 1 : 0,
    duration: AppMotion.fast,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
        child: Text(
          label,
          style: context.text.labelSmall?.copyWith(color: Colors.white),
        ),
      ),
    ),
  );
}
