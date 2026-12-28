import 'dart:io';

import 'package:flutter/foundation.dart';

import '../data/image_codec.dart';
import '../data/image_library.dart';
import '../domain/enhancement_model.dart';
import '../domain/enhancement_style.dart';
import '../domain/guided_transfer.dart';
import '../domain/image_source_gateway.dart';
import '../domain/model_tensor.dart';
import '../domain/raster.dart';

sealed class ImageToolState {
  const ImageToolState();
}

final class NoImage extends ImageToolState {
  const NoImage();
}

/// 已選好照片，等待選擇風格與開始。
final class ImageReady extends ImageToolState {
  const ImageReady(this.photo);

  final SelectedPhoto photo;
}

final class Enhancing extends ImageToolState {
  const Enhancing(this.photo);

  final SelectedPhoto photo;
}

final class Enhanced extends ImageToolState {
  const Enhanced(this.photo, this.result, {this.saving = false});

  final SelectedPhoto photo;
  final EnhancementPreview result;
  final bool saving;
}

class SelectedPhoto {
  const SelectedPhoto({
    required this.file,
    required this.preview,
    required this.suggestedStyle,
  });

  final File file;

  /// 縮小且已轉正的版本，畫面與強化預覽都用它。
  final Raster preview;
  final EnhancementStyle suggestedStyle;

  double get aspectRatio => preview.width / preview.height;
}

class EnhancementPreview {
  const EnhancementPreview({
    required this.style,
    required this.jpeg,
    required this.transfer,
  });

  final EnhancementStyle style;
  final Uint8List jpeg;

  /// 存檔時以它重新套用到完整解析度，不必再跑一次模型。
  final GuidedTransfer transfer;
}

enum SaveOutcome { gallery, libraryOnly, failed }

/// 影像強化流程：選照片 → 選風格 → 強化 → 比較與調整 → 存檔。
class ImageToolController extends ChangeNotifier {
  ImageToolController({
    required this._model,
    required this._source,
    required this._library,
  });

  final EnhancementModel _model;
  final ImageSourceGateway _source;
  final ImageLibrary _library;

  ImageToolState _state = const NoImage();
  EnhancementStyle _style = EnhancementStyle.medium;
  double _strength = 1;
  bool _loading = false;
  String? _error;

  ImageToolState get state => _state;
  EnhancementStyle get style => _style;
  double get strength => _strength;
  bool get isSupported => _model.isSupported;
  bool get hasCamera => _source.hasCamera;
  ImageLibrary get library => _library;

  /// 正在讀取選取的照片。
  bool get isLoading => _loading;
  String? get error => _error;

  bool get _busy =>
      _loading ||
      switch (_state) {
        Enhancing() => true,
        Enhanced(:final saving) => saving,
        _ => false,
      };

  Future<void> pickFromGallery() => _pick(_source.pickFromGallery);
  Future<void> takePhoto() => _pick(_source.takePhoto);
  Future<void> recoverLost() => _pick(_source.recoverLost);

  Future<void> _pick(Future<String?> Function() choose) async {
    if (_busy || !isSupported) return;
    try {
      final path = await choose();
      if (path != null) await open(File(path));
    } catch (e) {
      debugPrint('Image pick failed: $e');
      _error = '無法取得照片，請確認已允許相機或相簿權限';
      notifyListeners();
    }
  }

  Future<void> open(File file) async {
    if (_busy) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final preview = await ImageCodec.decode(
        await file.readAsBytes(),
        maxEdge: ImageCodec.previewEdge,
      );
      final suggested = EnhancementStyle.suggestedFor(preview.meanLuminance);
      _style = suggested;
      _strength = 1;
      _state = ImageReady(
        SelectedPhoto(file: file, preview: preview, suggestedStyle: suggested),
      );
    } on ImageDecodeException {
      _error = '讀不懂這個檔案，請換一張 JPEG、PNG 或 HEIC 照片';
    } on FileSystemException catch (e) {
      debugPrint('Image open failed: $e');
      _error = '無法開啟這個檔案';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void selectStyle(EnhancementStyle style) {
    if (_busy) return;
    _style = style;
    notifyListeners();
  }

  void setStrength(double value) {
    _strength = value.clamp(0.0, 1.0);
    notifyListeners();
  }

  Future<void> enhance() async {
    final current = _state;
    final photo = switch (current) {
      ImageReady(:final photo) || Enhanced(:final photo) => photo,
      _ => null,
    };
    if (photo == null || _busy) return;
    final style = _style;
    _error = null;
    _strength = 1;
    _set(Enhancing(photo));
    try {
      final guide = await ImageCodec.toPlane(
        photo.preview,
        ModelTensor.contentSize,
      );
      final output = await _model.run(style, ModelTensor.encode(guide));
      final transfer = GuidedTransfer.fit(guide, ModelTensor.decode(output));
      final jpeg = await ImageCodec.render(
        photo.preview,
        transfer,
        quality: 90,
      );
      _set(
        Enhanced(
          photo,
          EnhancementPreview(style: style, jpeg: jpeg, transfer: transfer),
        ),
      );
    } catch (e, s) {
      debugPrint('Enhancement failed: $e\n$s');
      _error = '強化失敗，請再試一次';
      _set(ImageReady(photo));
    }
  }

  /// 以完整解析度輸出，存進影像庫與系統相簿。
  Future<SaveOutcome> save() async {
    final current = _state;
    if (current is! Enhanced || current.saving) return SaveOutcome.failed;
    final Enhanced(:photo, :result) = current;
    _set(Enhanced(photo, result, saving: true));
    try {
      final full = await ImageCodec.decode(
        await photo.file.readAsBytes(),
        maxEdge: ImageCodec.maxEdge,
      );
      final jpeg = await ImageCodec.render(
        full,
        result.transfer,
        strength: _strength,
      );
      final entry = await _library.save(
        source: photo.file,
        enhanced: jpeg,
        style: result.style,
      );
      return await _export(entry.enhanced!.path);
    } catch (e, s) {
      debugPrint('Image save failed: $e\n$s');
      return SaveOutcome.failed;
    } finally {
      _set(Enhanced(photo, result));
    }
  }

  /// 把影像庫裡的檔案存進系統相簿。
  Future<SaveOutcome> export(File file) => _export(file.path);

  /// 影像庫已經有檔案，相簿失敗不算整體失敗。
  Future<SaveOutcome> _export(String path) async {
    try {
      return await _source.saveToGallery(path)
          ? SaveOutcome.gallery
          : SaveOutcome.libraryOnly;
    } catch (e) {
      debugPrint('Gallery export failed: $e');
      return SaveOutcome.libraryOnly;
    }
  }

  /// 回到選擇風格。
  void backToStyles() {
    final current = _state;
    if (current is Enhanced && !current.saving) _set(ImageReady(current.photo));
  }

  void clear() {
    if (_busy) return;
    _error = null;
    _set(const NoImage());
  }

  void _set(ImageToolState state) {
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }
}
