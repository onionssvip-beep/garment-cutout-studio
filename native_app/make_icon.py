import math
import subprocess
import sys
from pathlib import Path
from PIL import Image, ImageDraw


def draw_icon(size: int) -> Image.Image:
    # 2x 超采样绘制，保证锯齿极度细腻
    s = size * 2
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    pad = int(s * 0.08)
    box = [pad, pad, s - pad, s - pad]
    radius = int((s - 2 * pad) * 0.225)

    # 创建圆角矩形遮罩（Apple macOS 现代图标风格）
    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle(box, radius=radius, fill=255)

    # 背景：左上深邃工作室炭黑 -> 右下纯净柔和白灰（呼应“原图 -> 纯白底”）
    bg = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    bg_draw = ImageDraw.Draw(bg)
    for y in range(s):
        t = y / max(1, s - 1)
        r = int(24 + t * 20)
        g = int(26 + t * 22)
        b = int(32 + t * 26)
        bg_draw.line([(0, y), (s, y)], fill=(r, g, b, 255))

    # 右半侧纯白背景板（象征 255 纯白精修）
    split_x = int(s * 0.50)
    bg_draw.rectangle([split_x, 0, s, s], fill=(248, 249, 252, 255))

    # 微妙的中间分割光束
    bg_draw.rectangle([split_x - int(s * 0.008), 0, split_x + int(s * 0.008), s], fill=(54, 132, 255, 235))

    # 极简服装衣架轮廓（居中，左侧浅银白、右侧深炭黑，形成极简双色反差）
    cx = s * 0.50
    cy = s * 0.53
    w = s * 0.54
    h = s * 0.26
    stroke = max(4, int(s * 0.036))

    # 绘制左半衣架（亮白）与右半衣架（深墨）
    def draw_hanger_layer(color):
        layer = Image.new("RGBA", (s, s), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        # 顶部挂钩弧线
        hook_r = s * 0.068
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

    left_hanger = draw_hanger_layer((245, 247, 252, 255))
    right_hanger = draw_hanger_layer((28, 30, 36, 255))

    left_crop = left_hanger.crop((0, 0, split_x, s))
    right_crop = right_hanger.crop((split_x, 0, s, s))
    bg.alpha_composite(left_crop, (0, 0))
    bg.alpha_composite(right_crop, (split_x, 0))

    # 极细高光外描边
    border_layer = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(border_layer).rounded_rectangle(
        [pad + 2, pad + 2, s - pad - 2, s - pad - 2],
        radius=radius,
        outline=(255, 255, 255, 45),
        width=max(2, int(s * 0.008)),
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
