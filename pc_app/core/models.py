"""数据模型与请求体构造（字段与 macOS 版完全一致）。"""

from dataclasses import dataclass, field


@dataclass
class MattingSettings:
    max_side: int = 2048
    edge_shrink: float = 0.0
    contrast_boost: float = 0.0
    fur_boost: float = 1.0
    decontaminate: bool = True
    edge_sharpen: bool = False
    keep_sku_note: bool = False
    overwrite_existing: bool = False
    output_format: str = "jpg"          # jpg | png

    def reset(self):
        self.__dict__.update(MattingSettings().__dict__)

    def single_payload(self, input_path: str) -> dict:
        return {
            "input_path": input_path,
            "max_side": self.max_side,
            "edge_shrink": self.edge_shrink,
            "contrast_boost": self.contrast_boost,
            "fur_boost": self.fur_boost,
            "decontaminate": self.decontaminate,
            "edge_sharpen": self.edge_sharpen,
            "keep_sku_note": self.keep_sku_note,
            "output_format": self.output_format,
        }

    def batch_payload(self, input_dir: str, output_dir: str) -> dict:
        payload = self.single_payload(input_dir)
        payload.pop("input_path")
        payload.update({
            "input_dir": input_dir,
            "output_dir": output_dir,
            "overwrite": self.overwrite_existing,
        })
        return payload


RESOLUTIONS = [
    (1536, "1536", "长边 1536 · 快速，适合大批量"),
    (2048, "2048", "长边 2048 · 推荐，精度与速度均衡"),
    (2304, "2304", "长边 2304 · 精细，适合毛绒与蕾丝"),
    (2560, "2560", "长边 2560 · 极致，最高边缘细节"),
]

RESOLUTION_HINT = {
    1536: "快速 · 适合大批量",
    2048: "推荐 · 精度与速度均衡",
    2304: "精细 · 适合毛绒与蕾丝",
    2560: "极致 · 最高边缘细节，耗时最长",
}

FORMATS = [
    ("jpg", "JPG 纯白底", "纯白底 RGB(255,255,255)"),
    ("png", "PNG 透明底", "RGBA 透明通道 · 原始分辨率"),
]

HELP_TEXT = {
    "edge_shrink": (
        "向内收窄抠图边缘，去掉主体外圈残留的细灰线或白边。\n\n"
        "· 默认 0.0（不收）\n· 外圈有明显灰边时调到 0.5–1.5\n"
        "· 调过大会吃掉衣服本身的边缘，让衣服显小"
    ),
    "fur_boost": (
        "控制毛绒、羽绒、蕾丝等蓬松材质的边缘保留程度。\n\n"
        "· 1.00 为标准\n· 毛绒边缘偏细、发虚时调到 0.85–0.90\n"
        "· 调低于 0.80 边缘会变硬，毛绒感消失"
    ),
    "contrast_boost": (
        "白色衣服挂在白墙前拍摄时，模型容易把衣服和背景混为一体。\n\n"
        "· 默认 0.0（关闭）\n· 出现衣服缺块、被\"吃掉\"时调到 1.0–2.0\n"
        "· 仅在白底白墙场景需要，其他场景保持 0"
    ),
    "decontaminate": (
        "剥离毛绒缝隙、边缘半透明区透出的原背景灰黄底色。\n\n"
        "· 建议保持开启\n· 关闭后边缘容易残留拍摄现场的杂色"
    ),
    "keep_sku_note": (
        "背景墙上贴的手写货号纸，默认会被当作背景抠掉。\n\n"
        "· 开启后会自动识别并保留黄纸、白纸黑字的货号纸\n"
        "· 纸贴在衣服上时不会被误判为背景\n· 墙上没有货号纸时开不开都一样"
    ),
    "edge_sharpen": (
        "用原图灰度信息细化抠图边缘，让轮廓更贴合实物。\n\n"
        "· 浅色衣服配白墙时建议关闭，容易把背景纹理误认成边缘\n"
        "· 深色衣服或背景对比明显时开启可获得更锐利的轮廓"
    ),
    "overwrite": (
        "批量导出时，输出文件夹里已存在同名成片该如何处理。\n\n"
        "· 关闭（默认）：自动加 -1、-2 后缀保存，原有成片不会被改动\n"
        "· 开启：直接替换同名成片，无法撤销"
    ),
}
