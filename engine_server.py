import argparse
import json
import os
import shutil
import sys
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent

# 必须在导入 torch / transformers 前设置离线与缓存环境变量
os.environ.setdefault("HF_HOME", str(BASE_DIR / "hf_cache"))
os.environ.setdefault("HF_HUB_DISABLE_XET", "1")
os.environ.setdefault("HF_HUB_OFFLINE", "1")
os.environ.setdefault("PYTORCH_ENABLE_MPS_FALLBACK", "1")

import cv2
import numpy as np
from PIL import Image, ImageOps
import torch
from transformers import AutoModelForImageSegmentation

# 允许 PIL 打开 5000 万~1 亿像素超高分辨率大图
Image.MAX_IMAGE_PIXELS = None

MODEL_ID = "ZhengPeng7/BiRefNet_dynamic"

if torch.backends.mps.is_available():
    DEVICE = "mps"
elif torch.cuda.is_available():
    DEVICE = "cuda"
else:
    DEVICE = "cpu"

MODEL_CACHE = None
MODEL_LOCK = threading.Lock()
ENGINE_STATE = {
    "status": "loading",
    "device": DEVICE.upper(),
    "model": "BiRefNet_dynamic",
    "load_time": 0.0,
    "error": "",
}

STOP_BATCH_EVENT = threading.Event()
BATCH_LOCK = threading.Lock()
BATCH_STATE = {
    "running": False,
    "stopped": False,
    "done": 0,
    "total": 0,
    "success": 0,
    "failed": 0,
    "renamed": 0,
    "current_file": "",
    "elapsed": 0.0,
    "avg_sec": 0.0,
    "eta_sec": 0.0,
    "output_dir": "",
    "summary": "",
    "items": [],
    "failed_files": [],
    "input_dir": "",
    "last_params": {},
}

SESSION_TEMP_DIR = Path(tempfile.mkdtemp(prefix="garment_studio_"))
VALID_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".tif", ".tiff", ".bmp"}


def get_model():
    global MODEL_CACHE
    with MODEL_LOCK:
        if MODEL_CACHE is None:
            ENGINE_STATE["status"] = "loading"
            ENGINE_STATE["error"] = ""
            t0 = time.time()
            try:
                try:
                    model = AutoModelForImageSegmentation.from_pretrained(
                        MODEL_ID, trust_remote_code=True, local_files_only=True
                    )
                except Exception:
                    os.environ["HF_HUB_OFFLINE"] = "0"
                    model = AutoModelForImageSegmentation.from_pretrained(
                        MODEL_ID, trust_remote_code=True
                    )
                # Mac MPS 运行 BiRefNet 必须保持 FP32，避免 FP16 溢出出现 NaN 黑块
                model = model.to(DEVICE).float().eval()
                MODEL_CACHE = model
                ENGINE_STATE["load_time"] = round(time.time() - t0, 2)
                ENGINE_STATE["status"] = "ready"
            except Exception as exc:
                ENGINE_STATE["status"] = "error"
                ENGINE_STATE["error"] = str(exc)
                raise
        return MODEL_CACHE


def make_high_contrast_guide(rgb_np: np.ndarray, clip_limit: float) -> np.ndarray:
    if clip_limit <= 0:
        return rgb_np
    lab = cv2.cvtColor(rgb_np, cv2.COLOR_RGB2LAB)
    l, a, b = cv2.split(lab)
    clahe = cv2.createCLAHE(clipLimit=clip_limit, tileGridSize=(16, 16))
    l_enhanced = clahe.apply(l)
    return cv2.cvtColor(cv2.merge([l_enhanced, a, b]), cv2.COLOR_LAB2RGB)


@torch.inference_mode()
def run_model_on_rgb(model, rgb_np: np.ndarray, target_hw: tuple[int, int]) -> np.ndarray:
    orig_h, orig_w = rgb_np.shape[:2]
    resized = cv2.resize(rgb_np, (target_hw[1], target_hw[0]), interpolation=cv2.INTER_AREA)

    tensor_in = torch.from_numpy(resized).permute(2, 0, 1).float().div_(255.0)
    mean = torch.tensor([0.485, 0.456, 0.406], dtype=torch.float32).view(3, 1, 1)
    std = torch.tensor([0.229, 0.224, 0.225], dtype=torch.float32).view(3, 1, 1)
    tensor_in = ((tensor_in - mean) / std).unsqueeze(0).to(DEVICE)

    pred = model(tensor_in)[-1].sigmoid().float().cpu()[0].squeeze().numpy()
    if DEVICE == "mps":
        torch.mps.empty_cache()

    pred = np.nan_to_num(pred, nan=0.0, posinf=1.0, neginf=0.0).astype(np.float32)
    pred = np.clip(pred, 0.0, 1.0)

    if pred.shape[:2] != (orig_h, orig_w):
        pred = cv2.resize(pred, (orig_w, orig_h), interpolation=cv2.INTER_CUBIC)
        pred = np.clip(pred, 0.0, 1.0)
    return pred


def _fast_gaussian_blur(arr: np.ndarray, sigma: float) -> np.ndarray:
    h, w = arr.shape[:2]
    if sigma >= 8.0 and min(h, w) >= 1000:
        scale = 4
        small = cv2.resize(arr, (w // scale, h // scale), interpolation=cv2.INTER_AREA)
        blurred = cv2.GaussianBlur(small, (0, 0), sigmaX=sigma / scale, sigmaY=sigma / scale)
        return cv2.resize(blurred, (w, h), interpolation=cv2.INTER_LINEAR)
    return cv2.GaussianBlur(arr, (0, 0), sigmaX=sigma, sigmaY=sigma)


def refine_alpha_guided(orig_rgb: np.ndarray, alpha: np.ndarray, radius: int = 4, eps: float = 1e-4) -> np.ndarray:
    H, W = alpha.shape
    sub = max(1, int(round(max(H, W) / 2500.0)))
    sH, sW = max(1, H // sub), max(1, W // sub)

    guide_gray = cv2.cvtColor(orig_rgb, cv2.COLOR_RGB2GRAY).astype(np.float32) / 255.0
    I_sub = cv2.resize(guide_gray, (sW, sH), interpolation=cv2.INTER_AREA) if sub > 1 else guide_gray
    p_sub = cv2.resize(alpha, (sW, sH), interpolation=cv2.INTER_AREA) if sub > 1 else alpha

    ksize = (2 * radius + 1, 2 * radius + 1)
    mean_I = cv2.boxFilter(I_sub, -1, ksize)
    mean_p = cv2.boxFilter(p_sub, -1, ksize)
    corr_I = cv2.boxFilter(I_sub * I_sub, -1, ksize)
    corr_Ip = cv2.boxFilter(I_sub * p_sub, -1, ksize)

    var_I = np.maximum(corr_I - mean_I * mean_I, 0.0)
    cov_Ip = corr_Ip - mean_I * mean_p

    a = cov_Ip / (var_I + eps)
    b = mean_p - a * mean_I

    mean_a = cv2.boxFilter(a, -1, ksize)
    mean_b = cv2.boxFilter(b, -1, ksize)

    if sub > 1:
        mean_a = cv2.resize(mean_a, (W, H), interpolation=cv2.INTER_LINEAR)
        mean_b = cv2.resize(mean_b, (W, H), interpolation=cv2.INTER_LINEAR)

    q = np.clip(mean_a * guide_gray + mean_b, 0.0, 1.0)
    edge_mask = (alpha > 0.03) & (alpha < 0.97)
    return np.where(edge_mask, q, alpha).astype(np.float32)


def shrink_alpha_edge(alpha: np.ndarray, shrink_px: float) -> np.ndarray:
    if shrink_px <= 0:
        return alpha
    k = max(3, int(round(shrink_px * 2)) | 1)
    kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (k, k))
    eroded = cv2.erode(alpha, kernel)
    if shrink_px < 1.0:
        eroded = alpha * (1.0 - shrink_px) + eroded * shrink_px
    return cv2.GaussianBlur(eroded, (0, 0), sigmaX=0.6, sigmaY=0.6).astype(np.float32)


def detect_sku_note_mask(orig_rgb: np.ndarray, fg_alpha: np.ndarray) -> np.ndarray:
    H, W = fg_alpha.shape
    work_max = 1200
    scale = min(1.0, work_max / max(H, W))
    sH, sW = max(64, int(round(H * scale))), max(64, int(round(W * scale)))

    rgb_s = cv2.resize(orig_rgb, (sW, sH), interpolation=cv2.INTER_AREA)
    alpha_s = cv2.resize(fg_alpha, (sW, sH), interpolation=cv2.INTER_AREA)

    fg_bin = (alpha_s > 0.08).astype(np.uint8)
    pad_fg = max(9, int(round(min(sH, sW) * 0.025)) | 1)
    exclude = cv2.dilate(fg_bin, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (pad_fg, pad_fg)))

    margin_y = max(4, int(sH * 0.01))
    margin_x = max(4, int(sW * 0.01))
    valid_bg = np.zeros((sH, sW), dtype=np.uint8)
    valid_bg[margin_y:sH - margin_y, margin_x:sW - margin_x] = 1
    valid_bg = (valid_bg & (exclude == 0)).astype(bool)

    gray = cv2.cvtColor(rgb_s, cv2.COLOR_RGB2GRAY)
    bh_k = max(15, int(round(min(sH, sW) * 0.025)) | 1)
    blackhat = cv2.morphologyEx(gray, cv2.MORPH_BLACKHAT, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (bh_k, bh_k)))
    ink = ((blackhat > 35) & (gray < 175) & valid_bg).astype(np.uint8)

    num_s, labels_s, stats_s, _ = cv2.connectedComponentsWithStats(ink, connectivity=8)
    clean_ink = np.zeros_like(ink)
    for i in range(1, num_s):
        area = stats_s[i, cv2.CC_STAT_AREA]
        if 6 <= area <= (sH * sW * 0.01):
            clean_ink[labels_s == i] = 1

    if not np.any(clean_ink):
        return np.zeros((H, W), dtype=np.float32)

    merge_k = max(21, int(round(min(sH, sW) * 0.045)) | 1)
    merged = cv2.dilate(clean_ink, cv2.getStructuringElement(cv2.MORPH_RECT, (merge_k, merge_k)))
    num_c, labels_c, stats_c, _ = cv2.connectedComponentsWithStats(merged, connectivity=8)

    note_mask_s = np.zeros((sH, sW), dtype=np.float32)
    found_count = 0

    for i in range(1, num_c):
        x = stats_c[i, cv2.CC_STAT_LEFT]
        y = stats_c[i, cv2.CC_STAT_TOP]
        cw = stats_c[i, cv2.CC_STAT_WIDTH]
        ch = stats_c[i, cv2.CC_STAT_HEIGHT]

        if max(cw, ch) < 25 or cw > sW * 0.35 or ch > sH * 0.30:
            continue
        if cw * ch > sH * sW * 0.08:
            continue

        roi_ink = clean_ink[y:y + ch, x:x + cw]
        ink_pixels = int(roi_ink.sum())
        stroke_cnt, _ = cv2.connectedComponents(roi_ink)
        stroke_cnt -= 1
        if stroke_cnt < 2 and ink_pixels < 60:
            continue

        ys, xs = np.where(roi_ink > 0)
        tx0, tx1 = x + int(xs.min()), x + int(xs.max())
        ty0, ty1 = y + int(ys.min()), y + int(ys.max())
        tw, th = max(1, tx1 - tx0), max(1, ty1 - ty0)

        pad_x = max(14, int(tw * 0.25))
        pad_y = max(14, int(th * 0.30))
        bx0 = max(0, tx0 - pad_x)
        bx1 = min(sW, tx1 + pad_x)
        by0 = max(0, ty0 - pad_y)
        by1 = min(sH, ty1 + pad_y)

        box_region = np.zeros((sH, sW), dtype=np.float32)
        box_region[by0:by1, bx0:bx1] = 1.0
        box_region *= (exclude == 0).astype(np.float32)
        note_mask_s = np.maximum(note_mask_s, box_region)
        found_count += 1

    if found_count == 0:
        return np.zeros((H, W), dtype=np.float32)

    note_mask_s = cv2.GaussianBlur(note_mask_s, (3, 3), 0)
    return cv2.resize(note_mask_s, (W, H), interpolation=cv2.INTER_LINEAR).astype(np.float32)


def estimate_foreground_color(image_np: np.ndarray, alpha_np: np.ndarray, radius: int = 32) -> np.ndarray:
    alpha = alpha_np[..., None]
    fg_weighted = image_np * alpha
    mask = (alpha < 0.96) & (alpha > 0.01)

    for r in [radius, max(2, radius // 4), 1]:
        blur_fg = _fast_gaussian_blur(fg_weighted, float(r))
        blur_alpha = _fast_gaussian_blur(alpha_np, float(r))[..., None]
        estimated_fg = blur_fg / (blur_alpha + 1e-6)
        fg_weighted = np.where(mask, estimated_fg * alpha, fg_weighted)

    clean_fg = np.clip(fg_weighted / (alpha + 1e-6), 0.0, 1.0)
    return np.where(alpha >= 0.96, image_np, clean_fg)


def process_garment(
    orig_pil: Image.Image,
    max_side: int = 2048,
    contrast_boost: float = 0.0,
    fur_boost: float = 1.0,
    edge_shrink: float = 0.0,
    edge_sharpen: bool = False,
    keep_sku_note: bool = False,
    decontaminate: bool = True,
    export_png_alpha: bool = False,
) -> tuple[Image.Image, list[int]]:
    orig_pil = ImageOps.exif_transpose(orig_pil).convert("RGB")
    orig_rgb = np.array(orig_pil, dtype=np.uint8)
    H, W = orig_rgb.shape[:2]

    model = get_model()
    guide_rgb = make_high_contrast_guide(orig_rgb, clip_limit=contrast_boost)

    scale = min(1.0, max_side / max(H, W))
    gh = max(32, int(round(H * scale / 32) * 32))
    gw = max(32, int(round(W * scale / 32) * 32))

    alpha_np = run_model_on_rgb(model, guide_rgb, (gh, gw))

    if edge_sharpen:
        alpha_np = refine_alpha_guided(orig_rgb, alpha_np, radius=4, eps=1e-4)

    if edge_shrink > 0:
        alpha_np = shrink_alpha_edge(alpha_np, edge_shrink)

    # 强制背景底噪清零 + 主体实心锁定，确保纯白底严格为 RGB(255, 255, 255)
    low_t, high_t = 0.03, 0.98
    alpha_np = np.clip((alpha_np - low_t) / (high_t - low_t), 0.0, 1.0).astype(np.float32)

    if fur_boost != 1.0:
        edge_mask = (alpha_np > 0.0) & (alpha_np < 1.0)
        alpha_np = np.where(edge_mask, np.power(alpha_np, fur_boost), alpha_np).astype(np.float32)

    if keep_sku_note:
        note_mask = detect_sku_note_mask(orig_rgb, alpha_np)
        alpha_np = np.maximum(alpha_np, note_mask)

    orig_float = orig_rgb.astype(np.float32) / 255.0
    fg_np = estimate_foreground_color(orig_float, alpha_np, radius=32) if decontaminate else orig_float

    if export_png_alpha:
        rgba = np.dstack([
            np.rint(np.clip(fg_np * 255.0, 0.0, 255.0)).astype(np.uint8),
            np.rint(np.clip(alpha_np * 255.0, 0.0, 255.0)).astype(np.uint8),
        ])
        corner = [int(x) for x in rgba[0, 0]]
        return Image.fromarray(rgba), corner
    else:
        alpha_3d = alpha_np[..., None]
        composited = fg_np * alpha_3d + 1.0 * (1.0 - alpha_3d)
        out_uint8 = np.rint(np.clip(composited * 255.0, 0.0, 255.0)).astype(np.uint8)
        corner = [int(x) for x in out_uint8[0, 0]]
        return Image.fromarray(out_uint8), corner


def save_output_image(
    img: Image.Image,
    src_path: Path,
    out_dir: Path,
    is_png: bool,
    overwrite: bool = False,
) -> tuple[Path, bool]:
    """保存成片，返回 (实际路径, 是否因重名被改名)。

    overwrite=False（默认）：目标已存在时依次尝试 `名-1`、`名-2`…，绝不覆盖已有成片。
    overwrite=True：直接覆盖同名文件。
    """
    if is_png:
        save_name = src_path.name if src_path.suffix.lower() == ".png" else f"{src_path.stem}.png"
    else:
        save_name = src_path.name if src_path.suffix.lower() in {".jpg", ".jpeg"} else f"{src_path.stem}.jpg"

    save_file = out_dir / save_name
    renamed = False

    # APFS 默认不区分大小写，Path.exists() 已能正确识别 A.JPG 与 a.jpg 视为同一文件
    if not overwrite and save_file.exists():
        stem, suffix = save_file.stem, save_file.suffix
        n = 1
        while True:
            candidate = out_dir / f"{stem}-{n}{suffix}"
            if not candidate.exists():
                save_file = candidate
                renamed = True
                break
            n += 1
            if n > 10000:
                raise RuntimeError(f"同名文件过多，无法为 {save_name} 生成不冲突的文件名")

    if is_png:
        img.save(save_file, compress_level=3)
    else:
        img.save(save_file, quality=98, subsampling=0)
    return save_file, renamed


def _batch_worker(files: list[Path], out_path: Path, params: dict):
    is_png = params.get("output_format", "jpg") == "png"
    max_side = int(params.get("max_side", 2048))
    contrast_boost = float(params.get("contrast_boost", 0.0))
    fur_boost = float(params.get("fur_boost", 1.0))
    edge_shrink = float(params.get("edge_shrink", 0.0))
    edge_sharpen = bool(params.get("edge_sharpen", False))
    keep_sku_note = bool(params.get("keep_sku_note", False))
    decontaminate = bool(params.get("decontaminate", True))
    overwrite = bool(params.get("overwrite", False))

    t_all = time.time()
    total = len(files)

    for idx, f in enumerate(files):
        if STOP_BATCH_EVENT.is_set():
            with BATCH_LOCK:
                BATCH_STATE["stopped"] = True
                BATCH_STATE["running"] = False
                BATCH_STATE["current_file"] = ""
                BATCH_STATE["elapsed"] = round(time.time() - t_all, 1)
                BATCH_STATE["eta_sec"] = 0.0
                BATCH_STATE["summary"] = f"已手动中断 · 已保存 {BATCH_STATE['success']}/{total} 张"
            return

        with BATCH_LOCK:
            BATCH_STATE["current_file"] = f.name

        t_one = time.time()
        try:
            with Image.open(f) as im:
                res_im, _ = process_garment(
                    im,
                    max_side=max_side,
                    contrast_boost=contrast_boost,
                    fur_boost=fur_boost,
                    edge_shrink=edge_shrink,
                    edge_sharpen=edge_sharpen,
                    keep_sku_note=keep_sku_note,
                    decontaminate=decontaminate,
                    export_png_alpha=is_png,
                )
                save_file, renamed = save_output_image(res_im, f, out_path, is_png, overwrite=overwrite)
            dt = round(time.time() - t_one, 2)
            item = {
                "name": f.name,
                "status": "ok",
                "elapsed": dt,
                "error": "",
                "saved_name": save_file.name,
                "renamed": renamed,
            }
            with BATCH_LOCK:
                BATCH_STATE["success"] += 1
                if renamed:
                    BATCH_STATE["renamed"] += 1
        except Exception as exc:
            dt = round(time.time() - t_one, 2)
            item = {
                "name": f.name,
                "status": "error",
                "elapsed": dt,
                "error": str(exc),
                "saved_name": "",
                "renamed": False,
            }
            with BATCH_LOCK:
                BATCH_STATE["failed"] += 1
                # 失败文件单独记录，不受 items 的 200 条上限影响，供批次结束后一键重试
                BATCH_STATE["failed_files"].append(str(f))

        elapsed = time.time() - t_all
        done = idx + 1
        avg_sec = elapsed / done
        eta_sec = avg_sec * (total - done)

        with BATCH_LOCK:
            BATCH_STATE["done"] = done
            BATCH_STATE["elapsed"] = round(elapsed, 1)
            BATCH_STATE["avg_sec"] = round(avg_sec, 2)
            BATCH_STATE["eta_sec"] = round(eta_sec, 1)
            BATCH_STATE["items"].insert(0, item)
            if len(BATCH_STATE["items"]) > 200:
                BATCH_STATE["items"] = BATCH_STATE["items"][:200]

        if STOP_BATCH_EVENT.is_set():
            with BATCH_LOCK:
                BATCH_STATE["stopped"] = True
                BATCH_STATE["running"] = False
                BATCH_STATE["current_file"] = ""
                BATCH_STATE["eta_sec"] = 0.0
                BATCH_STATE["summary"] = f"已手动中断 · 已保存 {BATCH_STATE['success']}/{total} 张"
            return

    with BATCH_LOCK:
        BATCH_STATE["running"] = False
        BATCH_STATE["current_file"] = ""
        BATCH_STATE["elapsed"] = round(time.time() - t_all, 1)
        BATCH_STATE["eta_sec"] = 0.0
        renamed_n = BATCH_STATE["renamed"]
        tail = f"，其中 {renamed_n} 张因重名已加后缀保存" if renamed_n > 0 else ""
        if BATCH_STATE["failed"] > 0:
            BATCH_STATE["summary"] = f"全部完成 · 成功 {BATCH_STATE['success']} 张，失败 {BATCH_STATE['failed']} 张{tail}"
        else:
            BATCH_STATE["summary"] = f"全部完成 · 共导出 {BATCH_STATE['success']} 张{tail}"


class EngineHandler(BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        return

    def _send_json(self, code: int, payload: dict):
        data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def _read_json(self) -> dict:
        length = int(self.headers.get("Content-Length", "0"))
        if length <= 0:
            return {}
        raw = self.rfile.read(length)
        return json.loads(raw.decode("utf-8"))

    def do_GET(self):
        if self.path == "/health":
            self._send_json(200, ENGINE_STATE)
            return
        if self.path == "/batch/status":
            with BATCH_LOCK:
                self._send_json(200, dict(BATCH_STATE))
            return
        self._send_json(404, {"ok": False, "error": "Not found"})

    def do_POST(self):
        try:
            body = self._read_json()
        except Exception as exc:
            self._send_json(400, {"ok": False, "error": f"Invalid JSON: {exc}"})
            return

        if self.path == "/process_single":
            input_path = Path(body.get("input_path", "")).expanduser()
            if not input_path.exists() or not input_path.is_file():
                self._send_json(400, {"ok": False, "error": f"找不到原图文件：{input_path}"})
                return

            is_png = body.get("output_format", "jpg") == "png"
            t0 = time.time()
            try:
                with Image.open(input_path) as im:
                    res_im, corner = process_garment(
                        im,
                        max_side=int(body.get("max_side", 2048)),
                        contrast_boost=float(body.get("contrast_boost", 0.0)),
                        fur_boost=float(body.get("fur_boost", 1.0)),
                        edge_shrink=float(body.get("edge_shrink", 0.0)),
                        edge_sharpen=bool(body.get("edge_sharpen", False)),
                        keep_sku_note=bool(body.get("keep_sku_note", False)),
                        decontaminate=bool(body.get("decontaminate", True)),
                        export_png_alpha=is_png,
                    )
                run_dir = Path(tempfile.mkdtemp(dir=SESSION_TEMP_DIR, prefix="single_"))
                save_file, _ = save_output_image(res_im, input_path, run_dir, is_png)

                # 同时保存一份最大边 2200px 的快速预览图，让 UI 秒开无卡顿，同时导出时使用 100% 原始无损大图
                preview_file = run_dir / ("preview.png" if is_png else "preview.jpg")
                w, h = res_im.size
                if max(w, h) > 2200:
                    preview_im = res_im.copy()
                    preview_im.thumbnail((2200, 2200), Image.Resampling.LANCZOS)
                else:
                    preview_im = res_im
                if is_png:
                    preview_im.save(preview_file, compress_level=1)
                else:
                    preview_im.save(preview_file, quality=92)

                self._send_json(200, {
                    "ok": True,
                    "output_path": str(save_file),
                    "preview_path": str(preview_file),
                    "suggested_name": save_file.name,
                    "width": w,
                    "height": h,
                    "elapsed": round(time.time() - t0, 2),
                    "file_size_bytes": save_file.stat().st_size,
                    "corner_rgb": corner,
                    "is_png": is_png,
                })
            except Exception as exc:
                self._send_json(500, {"ok": False, "error": str(exc)})
            return

        if self.path == "/batch/start":
            with BATCH_LOCK:
                if BATCH_STATE["running"]:
                    self._send_json(409, {"ok": False, "error": "当前已有批量任务正在运行"})
                    return

            in_path = Path(os.path.expanduser(str(body.get("input_dir", "")).strip()))
            out_path = Path(os.path.expanduser(str(body.get("output_dir", "")).strip()))

            if not in_path.exists() or not in_path.is_dir():
                self._send_json(400, {"ok": False, "error": f"找不到原图文件夹：{in_path}"})
                return
            if not str(out_path).strip():
                self._send_json(400, {"ok": False, "error": "请选择输出文件夹"})
                return
            if in_path.resolve() == out_path.resolve():
                self._send_json(400, {"ok": False, "error": "为避免覆盖原图，输出文件夹不能与原图文件夹相同"})
                return

            files = sorted([
                p for p in in_path.iterdir()
                if p.is_file() and p.suffix.lower() in VALID_EXTS and not p.name.startswith(".")
            ])
            if not files:
                self._send_json(400, {"ok": False, "error": "原图文件夹内没有找到支持的图片文件"})
                return

            out_path.mkdir(parents=True, exist_ok=True)
            STOP_BATCH_EVENT.clear()

            # 预检重名：统计输出目录里已存在的同名文件数量，供 UI 提示
            is_png = body.get("output_format", "jpg") == "png"
            conflicts = 0
            for f in files:
                if is_png:
                    nm = f.name if f.suffix.lower() == ".png" else f"{f.stem}.png"
                else:
                    nm = f.name if f.suffix.lower() in {".jpg", ".jpeg"} else f"{f.stem}.jpg"
                if (out_path / nm).exists():
                    conflicts += 1

            with BATCH_LOCK:
                BATCH_STATE.update({
                    "running": True,
                    "stopped": False,
                    "done": 0,
                    "total": len(files),
                    "success": 0,
                    "failed": 0,
                    "renamed": 0,
                    "current_file": files[0].name,
                    "elapsed": 0.0,
                    "avg_sec": 0.0,
                    "eta_sec": 0.0,
                    "output_dir": str(out_path),
                    "input_dir": str(in_path),
                    "summary": "",
                    "items": [],
                    "failed_files": [],
                    "last_params": dict(body),
                })

            threading.Thread(target=_batch_worker, args=(files, out_path, body), daemon=True).start()
            self._send_json(200, {
                "ok": True,
                "total": len(files),
                "conflicts": conflicts,
                "overwrite": bool(body.get("overwrite", False)),
            })
            return

        if self.path == "/batch/retry":
            with BATCH_LOCK:
                if BATCH_STATE["running"]:
                    self._send_json(409, {"ok": False, "error": "当前已有批量任务正在运行"})
                    return
                failed_raw = list(BATCH_STATE["failed_files"])
                out_dir_raw = BATCH_STATE["output_dir"]
                last_params = dict(BATCH_STATE["last_params"])

            if not failed_raw:
                self._send_json(400, {"ok": False, "error": "没有需要重试的失败文件"})
                return
            if not out_dir_raw:
                self._send_json(400, {"ok": False, "error": "找不到输出目录，请重新开始批量任务"})
                return

            # 只保留仍然存在的原图（用户可能中途删过文件）
            files = [Path(p) for p in failed_raw if Path(p).is_file()]
            if not files:
                self._send_json(400, {"ok": False, "error": "失败的原图已不存在，无法重试"})
                return

            # 重试沿用本轮全部参数，仅覆盖开关取本次请求的值
            retry_params = dict(last_params)
            retry_params["overwrite"] = bool(body.get("overwrite", False))

            out_path = Path(out_dir_raw)
            out_path.mkdir(parents=True, exist_ok=True)
            STOP_BATCH_EVENT.clear()

            with BATCH_LOCK:
                BATCH_STATE.update({
                    "running": True,
                    "stopped": False,
                    "done": 0,
                    "total": len(files),
                    "success": 0,
                    "failed": 0,
                    "renamed": 0,
                    "current_file": files[0].name,
                    "elapsed": 0.0,
                    "avg_sec": 0.0,
                    "eta_sec": 0.0,
                    "summary": "",
                    "items": [],
                    "failed_files": [],
                })

            threading.Thread(target=_batch_worker, args=(files, out_path, retry_params), daemon=True).start()
            self._send_json(200, {"ok": True, "total": len(files)})
            return

        if self.path == "/batch/stop":
            STOP_BATCH_EVENT.set()
            self._send_json(200, {"ok": True})
            return

        if self.path == "/shutdown":
            self._send_json(200, {"ok": True})
            threading.Thread(target=self.server.shutdown, daemon=True).start()
            return

        self._send_json(404, {"ok": False, "error": "Not found"})


def _is_process_alive(pid: int) -> bool:
    """判断指定进程是否存活，跨平台。

    POSIX 用 os.kill(pid, 0) 做纯探测（不发送信号）。
    Windows 必须完全绕开 os.kill —— 它的任何信号值都会走 TerminateProcess，
    os.kill(pid, 0) 会直接把目标进程杀掉。这里改用 WaitForSingleObject 探测。
    """
    if pid <= 0:
        return False

    if os.name == "nt":
        import ctypes
        from ctypes import wintypes

        PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
        SYNCHRONIZE = 0x00100000
        WAIT_TIMEOUT = 0x00000102
        ERROR_ACCESS_DENIED = 5

        kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
        kernel32.OpenProcess.restype = wintypes.HANDLE
        kernel32.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
        kernel32.WaitForSingleObject.restype = wintypes.DWORD
        kernel32.WaitForSingleObject.argtypes = [wintypes.HANDLE, wintypes.DWORD]
        kernel32.CloseHandle.argtypes = [wintypes.HANDLE]

        handle = kernel32.OpenProcess(
            PROCESS_QUERY_LIMITED_INFORMATION | SYNCHRONIZE, False, pid
        )
        if not handle:
            # 打不开：进程已退出，或存在但无权限（后者仍算存活）
            return ctypes.get_last_error() == ERROR_ACCESS_DENIED
        try:
            # 句柄可等待且仍在等待中 => 进程还在跑；有信号 => 已退出
            return kernel32.WaitForSingleObject(handle, 0) == WAIT_TIMEOUT
        finally:
            kernel32.CloseHandle(handle)

    try:
        os.kill(pid, 0)
        return True
    except PermissionError:
        # 进程存在，只是当前用户没权限给它发信号
        return True
    except OSError:
        return False


def _parent_watchdog(parent_pid: int, server: ThreadingHTTPServer):
    if parent_pid <= 1:
        return
    while True:
        time.sleep(2.0)
        if _is_process_alive(parent_pid):
            continue
        try:
            server.shutdown()
        except Exception:
            pass
        os._exit(0)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=18923)
    parser.add_argument("--parent-pid", type=int, default=0)
    args = parser.parse_args()

    # 后台预热加载模型，让 App 启动后秒级进入就绪状态
    threading.Thread(target=lambda: _safe_preload(), daemon=True).start()

    server = ThreadingHTTPServer(("127.0.0.1", args.port), EngineHandler)
    if args.parent_pid > 1:
        threading.Thread(target=_parent_watchdog, args=(args.parent_pid, server), daemon=True).start()

    print(f"ENGINE_LISTENING 127.0.0.1:{args.port}", flush=True)
    try:
        server.serve_forever()
    finally:
        server.server_close()
        shutil.rmtree(SESSION_TEMP_DIR, ignore_errors=True)


def _safe_preload():
    try:
        get_model()
    except Exception as exc:
        print(f"[引擎] 模型预加载失败: {exc}", file=sys.stderr, flush=True)


if __name__ == "__main__":
    main()
