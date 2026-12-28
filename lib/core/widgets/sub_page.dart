import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';
import 'page_frame.dart';

/// 從主要分頁推入的次層頁面：標準返回列加上置中的捲動內容。
class SubPage extends StatelessWidget {
  const SubPage({
    super.key,
    required this.title,
    required this.child,
    this.actions,
    this.maxContentWidth = 640,
    this.bottomBar,
  });

  final String title;
  final Widget child;
  final List<Widget>? actions;
  final double maxContentWidth;
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title), actions: actions),
    bottomNavigationBar: bottomBar,
    body: LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          PageInsets.of(constraints.maxWidth, maxContentWidth),
          AppSpacing.xs,
          PageInsets.of(constraints.maxWidth, maxContentWidth),
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        child: child,
      ),
    ),
  );
}
