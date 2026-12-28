import 'package:material_ui/material_ui.dart';

import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';

/// 主要分頁共用的骨架：大標題、右側動作，以及一致的左右留白與內容寬度上限。
class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.title,
    required this.slivers,
    this.overline,
    this.actions = const [],
    this.floatingActionButton,
    this.bottomBar,
    this.maxContentWidth = 760,
  });

  final String title;

  /// 標題上方的小字，例如日期。
  final String? overline;
  final List<Widget> actions;
  final List<Widget> slivers;
  final Widget? floatingActionButton;
  final Widget? bottomBar;
  final double maxContentWidth;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomBar,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final inset = PageInsets.of(constraints.maxWidth, maxContentWidth);
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    inset,
                    AppSpacing.md,
                    // 圖示按鈕有 12 的內距，往外推才會讓圖示對齊右側留白。
                    actions.isEmpty ? inset : inset - AppSpacing.sm,
                    AppSpacing.md,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: _Header(
                      title: title,
                      overline: overline,
                      actions: actions,
                    ),
                  ),
                ),
                for (final sliver in slivers)
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    sliver: sliver,
                  ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    // 預留懸浮按鈕的高度，最後一列才不會被蓋住。
                    height: floatingActionButton == null
                        ? AppSpacing.xl
                        : AppSpacing.xxl * 2,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 內容置中時左右各要留多少。
abstract final class PageInsets {
  static double of(double available, double maxContentWidth) {
    final gutter = WindowSize.of(available).gutter;
    final centred = (available - maxContentWidth) / 2;
    return centred > gutter ? centred : gutter;
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.overline,
    required this.actions,
  });

  final String title;
  final String? overline;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    // 固定最小高度，有無右側按鈕的頁面標題才會落在同一條線上。
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (overline != null)
                  Text(
                    overline!,
                    style: context.text.labelMedium?.copyWith(
                      color: context.palette.inkSecondary,
                    ),
                  ),
                Semantics(
                  header: true,
                  child: Text(title, style: context.text.headlineMedium),
                ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// 放在 [SectionHeader] 右側的文字連結，文字右緣對齊頁面留白。
class SectionLink extends StatelessWidget {
  const SectionLink(this.label, {super.key, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      padding: const EdgeInsets.only(left: AppSpacing.sm),
      textStyle: context.text.labelMedium,
    ),
    onPressed: onPressed,
    child: Text(label),
  );
}

/// 區段標題列，右側可放數字或連結。
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: context.text.titleMedium),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
