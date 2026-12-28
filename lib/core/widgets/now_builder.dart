import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../utils/dates.dart';

/// 以目前時間建構內容，並在每分鐘整點更新。
///
/// 「今天」「逾期」「還剩多久」都取決於現在；沒有這一層，App 開著過夜後
/// 首頁會停在昨天。
class NowBuilder extends StatefulWidget {
  const NowBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<NowBuilder> createState() => _NowBuilderState();
}

class _NowBuilderState extends State<NowBuilder> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleNextMinute();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    _scheduleNextMinute();
  }

  void _scheduleNextMinute() {
    _timer?.cancel();
    final untilNext = 60 - DateTime.now().second;
    _timer = Timer(Duration(seconds: untilNext), _refresh);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, context.read<Clock>()());
}
