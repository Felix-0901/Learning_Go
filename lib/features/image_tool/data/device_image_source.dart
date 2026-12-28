import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';

import '../domain/image_source_gateway.dart';

class DeviceImageSource implements ImageSourceGateway {
  static const _album = 'LearningGO';

  final _picker = ImagePicker();

  @override
  bool get hasCamera => _picker.supportsImageSource(ImageSource.camera);

  @override
  Future<String?> pickFromGallery() async =>
      (await _picker.pickImage(source: ImageSource.gallery))?.path;

  @override
  Future<String?> takePhoto() async =>
      (await _picker.pickImage(source: ImageSource.camera))?.path;

  @override
  Future<String?> recoverLost() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    return (await _picker.retrieveLostData()).file?.path;
  }

  @override
  Future<bool> saveToGallery(String path) async {
    final hasGallery =
        !kIsWeb &&
        switch (defaultTargetPlatform) {
          TargetPlatform.android ||
          TargetPlatform.iOS ||
          TargetPlatform.macOS ||
          TargetPlatform.windows => true,
          _ => false,
        };
    if (!hasGallery) return false;
    if (!await Gal.hasPermission(toAlbum: true) &&
        !await Gal.requestPermission(toAlbum: true)) {
      return false;
    }
    await Gal.putImage(path, album: _album);
    return true;
  }
}
