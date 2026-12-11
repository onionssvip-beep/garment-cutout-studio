import math
import subprocess
import sys
from pathlib import Path
from PIL import Image, ImageDraw


def draw_icon(size: int) -> Image.Image:
    # 2x 超采样绘制，保证锯齿极度细腻
    s = size * 2
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))

    pad = int(s * 0.08)
    box = [pad, pad, s - pad, s - pad]
    radius = int((s - 2 * pad) * 0.225)

    # 创建圆角矩形遮罩（Apple macOS 现代图标风格）
    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle(box, radius=radius, fill=255)

    # 背景：纯白底（呼应"白底精修"的最终产出）
    bg = Image.new("RGBA", (s, s), (255, 255, 255, 255))
    bg_draw = ImageDraw.Draw(bg)

    # 极简服装衣架，居中置入
    cx = s * 0.50
    cy = s * 0.545
    w = s * 0.56
    h = s * 0.27
    stroke = max(4, int(s * 0.038))

    ink = (26, 28, 34, 255)

    def draw_hanger_layer(color):
        layer = Image.new("RGBA", (s, s), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        # 顶部挂钩弧线
        hook_r = s * 0.070
        hook_top = cy - h * 0.5 - hook_r * 1.95
        d.arc(
            [cx - hook_r, hook_top, cx + hook_r, hook_top + hook_r * 2],
            start=160, end=20, fill=color, width=stroke
        )
        # 挂钩竖颈
        neck_top = hook_top + hook_r * 1.45
        neck_bot = cy - h * 0.42
        d.line([(cx, neck_top), (cx, neck_bot)], fill=color, width=stroke)

        # 三角肩线（圆润极简）
        left_pt = (cx - w * 0.48, cy + h * 0.34)
        right_pt = (cx + w * 0.48, cy + h * 0.34)
        top_pt = (cx, neck_bot)
        d.line([top_pt, left_pt], fill=color, width=stroke)
        d.line([top_pt, right_pt], fill=color, width=stroke)
        d.line([left_pt, right_pt], fill=color, width=stroke)

        # 圆角顶点修饰
        r_cap = stroke / 2.0
        for pt in [top_pt, left_pt, right_pt]:
            d.ellipse([pt[0] - r_cap, pt[1] - r_cap, pt[0] + r_cap, pt[1] + r_cap], fill=color)
        return layer

    bg.alpha_composite(draw_hanger_layer(ink))

    # 极细描边：白底图标在浅色桌面上需要边界才能辨认
    border_layer = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(border_layer).rounded_rectangle(
        [pad + 1, pad + 1, s - pad - 1, s - pad - 1],
        radius=radius,
        outline=(0, 0, 0, 30),
        width=max(2, int(s * 0.006)),
    )
    bg.alpha_composite(border_layer)

    img.paste(bg, (0, 0), mask)
    return img.resize((size, size), Image.Resampling.LANCZOS)


def main():
    if len(sys.argv) < 2:
        print("Usage: make_icon.py <output.icns>")
        sys.exit(1)

    out_icns = Path(sys.argv[1]).resolve()
    master = draw_icon(1024)
    master.save(
        out_icns,
        format="ICNS",
        sizes=[(16, 16), (32, 32), (64, 64), (128, 128), (256, 256), (512, 512), (1024, 1024)],
    )
    print(f"ICON_OK: {out_icns} ({out_icns.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
