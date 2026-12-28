import 'dart:ui' show PointerDeviceKind;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../utils/formatters.dart';
import 'sheet_frame.dart';

/// 選擇時間長度：常用選項加上時、分滾輪。
class DurationPickerSheet extends StatefulWidget {
  const DurationPickerSheet({
    super.key,
    required this.title,
    required this.initialSeconds,
    required this.presetMinutes,
    this.minuteInterval = 1,
    this.clearLabel,
  });

  final String title;
  final int initialSeconds;
  final List<int> presetMinutes;
  final int minuteInterval;

  /// 提供時顯示「清除」按鈕，結果為 0。
  final String? clearLabel;

  @override
  State<DurationPickerSheet> createState() => _DurationPickerSheetState();
}

class _DurationPickerSheetState extends State<DurationPickerSheet> {
  late int _seconds = _snap(widget.initialSeconds);

  /// 點選常用選項時換一個 key，滾輪才會重新對到該位置。
  int _wheelGeneration = 0;

  int _snap(int seconds) {
    final unit = widget.minuteInterval * 60;
    return (seconds / unit).round() * unit;
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return SheetFrame(
      title: widget.title,
      trailing: widget.clearLabel == null
          ? null
          : TextButton(
              onPressed: () => Navigator.pop(context, 0),
              child: Text(widget.clearLabel!),
            ),
      footer: FilledButton(
        onPressed: _seconds == 0
            ? null
            : () => Navigator.pop(context, _seconds),
        child: Text(
          _seconds == 0 ? '請選擇時間' : '設為 ${Formatters.duration(_seconds)}',
        ),
      ),
      children: [
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final minutes in widget.presetMinutes)
              ChoiceChip(
                label: Text(Formatters.duration(minutes * 60)),
                selected: _seconds == minutes * 60,
                onSelected: (_) => setState(() {
                  _seconds = minutes * 60;
                  _wheelGeneration++;
                }),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: 180,
          child: ScrollConfiguration(
            // 桌面與網頁也能用滑鼠拖曳滾輪。
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: PointerDeviceKind.values.toSet(),
              scrollbars: false,
            ),
            child: CupertinoTheme(
              data: CupertinoThemeData(
                brightness: Theme.of(context).brightness,
                textTheme: CupertinoTextThemeData(
                  pickerTextStyle: text.titleLarge,
                ),
              ),
              child: CupertinoTimerPicker(
                key: ValueKey(_wheelGeneration),
                mode: CupertinoTimerPickerMode.hm,
                minuteInterval: widget.minuteInterval,
                initialTimerDuration: Duration(seconds: _seconds),
                backgroundColor: Colors.transparent,
                onTimerDurationChanged: (d) =>
                    setState(() => _seconds = d.inSeconds),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
