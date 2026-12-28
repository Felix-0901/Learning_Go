import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// 錄音音量的捲動長條，讓使用者確認麥克風真的有收到聲音。
class LevelMeter extends StatefulWidget {
  const LevelMeter({super.key, required this.level, required this.color});

  final ValueListenable<double> level;
  final Color color;

  @override
  State<LevelMeter> createState() => _LevelMeterState();
}

class _LevelMeterState extends State<LevelMeter> {
  static const _capacity = 120;

  final _history = <double>[];

  @override
  void initState() {
    super.initState();
    widget.level.addListener(_record);
  }

  void _record() => setState(() {
    _history.add(widget.level.value);
    if (_history.length > _capacity) _history.removeAt(0);
  });

  @override
  void dispose() {
    widget.level.removeListener(_record);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(double.infinity, 32),
      painter: _MeterPainter([..._history], widget.color),
    ),
  );
}

class _MeterPainter extends CustomPainter {
  const _MeterPainter(this.history, this.color);

  static const _pitch = 5.0;
  static const _width = 3.0;

  final List<double> history;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final slots = size.width ~/ _pitch;
    for (var i = 0; i < slots; i++) {
      final index = history.length - slots + i;
      final level = index < 0 ? 0.0 : history[index];
      final height = (size.height * level).clamp(_width, size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * _pitch, (size.height - height) / 2, _width, height),
          const Radius.circular(_width / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_MeterPainter old) => true;
}
