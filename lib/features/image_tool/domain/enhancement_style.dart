/// 四個影像強化模型。名稱沿用訓練時的命名，說明依實際輸出的行為撰寫。
enum EnhancementStyle {
  conservative('保守', '幾乎保留原貌，邊緣略為銳利', 'conservative'),
  subConservative('次保守', '降低亮度，色調偏黃，適合過曝的畫面', 'sub-conservative'),
  medium('中等', '輕微提高清晰度，明暗大致不變', 'medium'),
  radical('激進', '大幅提亮，適合昏暗的照片', 'radical');

  const EnhancementStyle(this.label, this.description, this.id);

  final String label;
  final String description;

  /// 用於模型檔名與輸出檔名，不能更動。
  final String id;

  String get assetPath => 'assets/models/$id.onnx';

  static EnhancementStyle? byId(String id) {
    for (final style in values) {
      if (style.id == id) return style;
    }
    return null;
  }

  /// 依平均亮度（0–255）建議。「激進」會讓正常曝光的照片過曝，只推薦給暗的照片。
  static EnhancementStyle suggestedFor(double meanLuminance) =>
      meanLuminance < 70 ? radical : medium;
}
