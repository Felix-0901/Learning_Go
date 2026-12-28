/// 取得與輸出照片的邊界。
abstract interface class ImageSourceGateway {
  bool get hasCamera;

  /// 使用者取消時回傳 null。
  Future<String?> pickFromGallery();
  Future<String?> takePhoto();

  /// Android 可能在相機開啟期間回收 App，回來後從這裡取回照片。
  Future<String?> recoverLost();

  /// 存進系統相簿；此平台沒有相簿時回傳 false。
  Future<bool> saveToGallery(String path);
}
