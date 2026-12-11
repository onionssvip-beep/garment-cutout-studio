#!/usr/bin/env python3
"""把 Windows 版所需的一切（Python 运行时 + 全部依赖轮子）下载到本机缓存。

这一步**只在 Mac 上跑一次**，需要联网。跑完之后目标 Windows 电脑全程离线可用。

产物（默认在仓库根目录 build_cache/win_runtime/）：
    wheels/torch/  torch、torchvision 的 CPU 版轮子（来自 pytorch 官方 cpu 源）
    wheels/rest/   其余依赖，全部是 win_amd64 轮子（来自 PyPI / 国内镜像）
    python-3.11.9-embed-amd64.zip  Windows 免安装版 Python

缓存命中就直接跳过，可以反复执行。
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

PY_VERSION = "3.11.9"
EMBED_FILE = f"python-{PY_VERSION}-embed-amd64.zip"

EMBED_URLS = [
    f"https://registry.npmmirror.com/-/binary/python/{PY_VERSION}/{EMBED_FILE}",
    f"https://www.python.org/ftp/python/{PY_VERSION}/{EMBED_FILE}",
]

# torch / torchvision 单独走 cpu 源：体积小 10 倍，且不需要目标机有 N 卡
TORCH_INDEX = "https://download.pytorch.org/whl/cpu"
TORCH_PKGS = ["torch==2.15.0", "torchvision==0.29.2"]

# 这些不走 pip download：torch 系已单独处理，pyinstaller 是打包工具不进运行时
SKIP_FROM_REQ = {"torch", "torchvision", "pyinstaller"}

PYPI_MIRRORS = [
    None,  # 默认源
    "https://pypi.tuna.tsinghua.edu.cn/simple",
    "https://mirrors.aliyun.com/pypi/simple",
]

# 每个目录完成后写一个标记，避免重复下载
MARKER = ".done"


def _pkg_name(spec: str) -> str:
    return re.split(r"[=<>!~\[; ]", spec, maxsplit=1)[0].strip().lower()


def read_requirements(req_file: Path) -> list[str]:
    """从 requirements-win.txt 里取出要下载的包（排除 torch 系与打包工具）。"""
    pkgs: list[str] = []
    for raw in req_file.read_text(encoding="utf-8").splitlines():
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        if _pkg_name(line) in SKIP_FROM_REQ:
            continue
        pkgs.append(line)
    return pkgs


def _run(cmd: list[str]) -> tuple[bool, str]:
    proc = subprocess.run(cmd, capture_output=True, text=True)
    out = (proc.stdout or "") + (proc.stderr or "")
    return proc.returncode == 0, out.strip()


def download_embed(dest_dir: Path) -> Path:
    target = dest_dir / EMBED_FILE
    if target.exists() and target.stat().st_size > 1_000_000:
        print(f"      已有 {EMBED_FILE}（{target.stat().st_size / 1048576:.1f} MB），跳过")
        return target

    last_err = ""
    for url in EMBED_URLS:
        print(f"      下载 {url}")
        try:
            with urllib.request.urlopen(url, timeout=60) as resp:
                data = resp.read()
        except Exception as exc:  # noqa: BLE001
            last_err = f"{type(exc).__name__}: {exc}"
            print(f"      失败（{last_err}），换下一个源")
            continue
        if len(data) < 1_000_000:
            last_err = f"文件太小（{len(data)} 字节），不像正常安装包"
            print(f"      失败（{last_err}），换下一个源")
            continue
        tmp = target.with_suffix(".part")
        tmp.write_bytes(data)
        tmp.replace(target)
        print(f"      完成（{len(data) / 1048576:.1f} MB）")
        return target

    raise SystemExit(f"下载 Windows 版 Python 失败：{last_err}\n请手动下载 {EMBED_FILE} 放到 {dest_dir}")


def pip_download(pkgs: list[str], dest: Path, index_url: str | None, tag: str) -> None:
    marker = dest / MARKER
    if marker.exists():
        print(f"      {tag} 已下载过，跳过（删掉 {marker} 可强制重下）")
        return

    dest.mkdir(parents=True, exist_ok=True)
    base = [
        sys.executable, "-m", "pip", "download",
        "--dest", str(dest),
        "--only-binary=:all:",
        "--platform", "win_amd64",
        "--python-version", "3.11",
        "--implementation", "cp",
        "--abi", "cp311",
        "--disable-pip-version-check",
    ]
    if index_url:
        base += ["--index-url", index_url]

    last_err = ""
    for mirror in PYPI_MIRRORS:
        cmd = list(base)
        if mirror and not index_url:
            cmd += ["--index-url", mirror]
        label = mirror or index_url or "默认源"
        print(f"      从 {label} 下载 {len(pkgs)} 个包 ...")
        ok, out = _run(cmd + pkgs)
        if ok:
            marker.write_text("ok\n", encoding="utf-8")
            count = len(list(dest.glob("*.whl")))
            size = sum(p.stat().st_size for p in dest.glob("*.whl")) / 1048576
            print(f"      完成：{count} 个轮子，共 {size:.0f} MB")
            return
        last_err = out.splitlines()[-1] if out else "未知错误"
        # 已经是官方源索引（torch cpu）时不再换镜像
        if index_url:
            break
        print(f"      失败（{last_err}），换下一个源")

    raise SystemExit(f"{tag} 下载失败：{last_err}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--cache", default=None, help="缓存目录，默认 仓库根/build_cache/win_runtime")
    ap.add_argument("--req", default=None, help="requirements-win.txt 路径")
    args = ap.parse_args()

    repo = Path(__file__).resolve().parents[2]
    cache = Path(args.cache) if args.cache else repo / "build_cache" / "win_runtime"
    req_file = Path(args.req) if args.req else repo / "pc_app" / "requirements-win.txt"

    if not req_file.exists():
        raise SystemExit(f"找不到 {req_file}")

    cache.mkdir(parents=True, exist_ok=True)
    print(f"缓存目录：{cache}")

    print("[1/3] Windows 版 Python 运行时")
    download_embed(cache)

    print("[2/3] torch / torchvision（CPU 版）")
    pip_download(TORCH_PKGS, cache / "wheels" / "torch", TORCH_INDEX, "torch")

    print("[3/3] 其余依赖")
    rest = read_requirements(req_file)
    print(f"      共 {len(rest)} 项：{', '.join(_pkg_name(p) for p in rest)}")
    pip_download(rest, cache / "wheels" / "rest", None, "其余依赖")

    total = sum(p.stat().st_size for p in cache.rglob("*") if p.is_file())
    print()
    print(f"缓存就绪，共 {total / 1048576:.0f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
