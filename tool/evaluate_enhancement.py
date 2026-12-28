"""比較影像強化的兩種放大方式。

模型固定輸入 224×224。以「原解析度逐塊推論」作為理想結果，衡量下列兩者與它的差距：
  舊：整張縮成 224×224 推論，再把輸出直接放大
  新：在低解析度擬合局部線性變化，套用到原圖（與 App 的 GuidedTransfer 相同）

    pip install numpy pillow scipy onnxruntime scikit-image
    python tool/evaluate_enhancement.py

測試影像來自 scikit-image 內建資料。逐塊推論很慢，在四核心電腦上約需數分鐘。
"""

from pathlib import Path

import numpy as np
import onnxruntime as ort
from PIL import Image
from scipy.ndimage import uniform_filter
from skimage import data
from skimage.metrics import peak_signal_noise_ratio, structural_similarity

MODELS = Path(__file__).resolve().parent.parent / "assets" / "models"
SIZE = 224
PADDING = 12
RADIUS = 4
EPSILON = 0.01


def infer(session: ort.InferenceSession, image: np.ndarray) -> np.ndarray:
    """image 為 224×224×3，0–1。"""
    tensor = image.transpose(2, 0, 1)[None].astype(np.float32)
    return session.run(None, {"input": tensor})[0][0].transpose(1, 2, 0)


def resize(image: np.ndarray, width: int, height: int) -> np.ndarray:
    channels = [
        Image.fromarray(image[..., c].astype(np.float32), mode="F").resize(
            (width, height), Image.BILINEAR
        )
        for c in range(3)
    ]
    return np.stack([np.asarray(c) for c in channels], axis=-1)


def tiled(session: ort.InferenceSession, image: np.ndarray, overlap: int = 32) -> np.ndarray:
    """原解析度逐塊推論，只取每塊中央，作為比較基準。"""
    height, width = image.shape[:2]
    step = SIZE - 2 * overlap
    padded = np.pad(image, ((overlap, SIZE), (overlap, SIZE), (0, 0)), mode="reflect")
    result = np.zeros_like(image)
    for y in range(0, height, step):
        for x in range(0, width, step):
            output = infer(session, padded[y : y + SIZE, x : x + SIZE])
            centre = output[overlap : overlap + step, overlap : overlap + step]
            h, w = min(step, height - y), min(step, width - x)
            result[y : y + h, x : x + w] = centre[:h, :w]
    return result


def upscaled(session: ort.InferenceSession, image: np.ndarray) -> np.ndarray:
    height, width = image.shape[:2]
    output = infer(session, resize(image, SIZE, SIZE)).clip(0, 1)
    pixels = Image.fromarray((output * 255).astype(np.uint8))
    return np.asarray(pixels.resize((width, height), Image.BICUBIC)) / 255


def guided(session: ort.InferenceSession, image: np.ndarray) -> np.ndarray:
    height, width = image.shape[:2]
    content = SIZE - 2 * PADDING
    guide = resize(image, content, content)
    border = ((PADDING, PADDING), (PADDING, PADDING), (0, 0))
    output = infer(session, np.pad(guide, border, mode="reflect"))
    target = output[PADDING:-PADDING, PADDING:-PADDING]

    window = (2 * RADIUS + 1, 2 * RADIUS + 1, 1)

    def mean(v: np.ndarray) -> np.ndarray:
        return uniform_filter(v, size=window, mode="nearest")

    mean_x, mean_y = mean(guide), mean(target)
    covariance = mean(guide * target) - mean_x * mean_y
    variance = mean(guide * guide) - mean_x * mean_x
    a = (covariance + EPSILON) / (variance + EPSILON)
    b = mean_y - a * mean_x
    return resize(mean(a), width, height) * image + resize(mean(b), width, height)


def to_bytes(image: np.ndarray) -> np.ndarray:
    return (image * 255).round().clip(0, 255).astype(np.uint8)


def test_images() -> dict[str, np.ndarray]:
    rng = np.random.default_rng(0)
    coffee = data.coffee()[:400, :600] / 255
    dark = (coffee**2.2 * 0.6 + rng.normal(0, 0.03, coffee.shape)).clip(0, 1)
    page = Image.fromarray(data.page()).convert("RGB").resize((768, 382))
    return {
        "昏暗的咖啡杯": to_bytes(dark) / 255,
        "正常曝光人像": data.astronaut() / 255,
        "書頁": np.asarray(page) / 255,
    }


def main() -> None:
    scores: dict[str, list[tuple[float, float]]] = {"舊": [], "新": []}
    for path in sorted(MODELS.glob("*.onnx")):
        session = ort.InferenceSession(str(path), providers=["CPUExecutionProvider"])
        for name, image in test_images().items():
            reference = to_bytes(tiled(session, image))
            line = f"{path.stem:17}{name}"
            for label, method in (("舊", upscaled), ("新", guided)):
                result = to_bytes(method(session, image))
                psnr = peak_signal_noise_ratio(reference, result)
                ssim = structural_similarity(reference, result, channel_axis=2)
                scores[label].append((psnr, ssim))
                line += f"  {label} {psnr:5.1f} dB / {ssim:.3f}"
            print(line, flush=True)
    for label, values in scores.items():
        psnr, ssim = np.mean(values, axis=0)
        print(f"平均 {label}  {psnr:.1f} dB / {ssim:.3f}")


if __name__ == "__main__":
    main()
