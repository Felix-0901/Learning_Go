import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../domain/raster.dart';

/// 直接顯示記憶體中的 [Raster]，不必先編碼成圖檔。
class RasterImage extends StatefulWidget {
  const RasterImage(this.raster, {super.key});

  final Raster raster;

  @override
  State<RasterImage> createState() => _RasterImageState();
}

class _RasterImageState extends State<RasterImage> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    unawaited(_upload());
  }

  @override
  void didUpdateWidget(RasterImage old) {
    super.didUpdateWidget(old);
    if (old.raster != widget.raster) unawaited(_upload());
  }

  Future<void> _upload() async {
    final raster = widget.raster;
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      raster.rgba,
      raster.width,
      raster.height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final image = await completer.future;
    if (!mounted || raster != widget.raster) {
      image.dispose();
      return;
    }
    setState(() {
      _image?.dispose();
      _image = image;
    });
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawImage(
    image: _image,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
  );
}
