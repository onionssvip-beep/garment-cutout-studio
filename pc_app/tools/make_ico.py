"""生成 Windows 程序图标 assets/app.ico（白色衣架/衣身 + 深蓝底）。

用仓库内置 runtime 跑：
    runtime/python/bin/python3 pc_app/tools/make_ico.py
"""

from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets" / "app.ico"
SIZE = 512


def rounded(size, radius, color):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, size - 1, size - 1], radius=radius, fill=color)
    return img


def garment(size):
    """简洁的衣身轮廓：圆领 T 恤。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    s = size / 512.0
    body = [
        (168 * s, 150 * s), (344 * s, 150 * s),      # 肩线
        (452 * s, 232 * s), (402 * s, 300 * s),      # 右袖
        (344 * s, 268 * s), (344 * s, 392 * s),      # 右下摆
        (168 * s, 392 * s), (168 * s, 268 * s),      # 左摆
        (110 * s, 300 * s), (60 * s, 232 * s),       # 左袖
    ]
    d.polygon(body, fill=(255, 255, 255, 255))
    # 领口
    d.ellipse([(216 * s, 128 * s), (296 * s, 186 * s)], fill=(30, 58, 138, 255))
    return img


def build():
    base = rounded(SIZE, int(SIZE * 0.22), (30, 58, 138, 255))
    base.alpha_composite(garment(SIZE))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    base.save(OUT, format="ICO",
              sizes=[(256, 256), (128, 128), (64, 64), (48, 48), (32, 32), (16, 16)])
    # 顺带留一张 PNG 便于预览
    base.resize((256, 256), Image.LANCZOS).save(OUT.with_suffix(".png"))
    print(f"已生成 {OUT} ({OUT.stat().st_size} 字节)")


if __name__ == "__main__":
    build()
