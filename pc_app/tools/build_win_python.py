#!/usr/bin/env python3
"""把 Windows 版 Python 运行时装配到出包目录的 python/ 子目录。

完全离线：轮子由 fetch_win_wheels.py 事先下载好，本脚本只做解压与拼装，
不联网、不调用 pip、不需要目标机器装任何东西。

装配结果（以「Windows版-拷贝这个/python/」为例）：
    python.exe              随包的解释器（免安装 embed 版）
    python311._pth          已改好，指向 Lib\\site-packages
    python311.zip           标准库
    Lib/site-packages/      全部第三方依赖，已解压成普通文件

解压一律走系统 unzip 命令：torch 一个轮子就有一万两千多个文件，
用 Python 的 zipfile 逐个解会慢得多，也容易撞上单进程文件配额。

用法：
    runtime/python/bin/python3 pc_app/tools/build_win_python.py --dest "Windows版-拷贝这个/python"
"""

from __future__ import annotations

import argparse
import fnmatch
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

# ._pth 里的路径相对于 python.exe 所在目录。
# 必须写成 Windows 反斜杠 + CRLF，否则 embed 版解释器会当成单个文件名字符串。
PTH_CONTENT = (
    "python311.zip\r\n"
    ".\r\n"
    "Lib\\site-packages\r\n"
    "..\\pc_app\r\n"
    "..\r\n"
    "import site\r\n"
)

# 解压时直接排除的开发用文件。先排除再解压，比解完再删快得多，
# 也不会让拷到 U 盘的文件数白白多出九千多个。
#   torch/include、torch/share  只有编译 C++ 扩展时才需要
#   *.lib                       静态链接库，给 C++ 链接器用；运行时只加载 .dll
EXCLUDES = {
    "torch": ["torch/include/*", "torch/share/*", "torch/lib/*.lib"],
}

# 装配完成后必须存在的关键文件，缺一个就说明包不完整
MUST_HAVE = [
    "python.exe",
    "python311.dll",
    "python311.zip",
    "Lib/site-packages/torch/__init__.py",
    "Lib/site-packages/torch/lib/torch_cpu.dll",
    "Lib/site-packages/torchvision/__init__.py",
    # 0.29 起 C++ 扩展改用「稳定 ABI」构建，文件名是 _C_stable.pyd 而不是 _C.pyd
    "Lib/site-packages/torchvision/_C_stable.pyd",
    "Lib/site-packages/transformers/__init__.py",
    "Lib/site-packages/PySide6/__init__.py",
    "Lib/site-packages/PySide6/QtWidgets.pyd",
    "Lib/site-packages/cv2/__init__.py",
    "Lib/site-packages/numpy/__init__.py",
    "Lib/site-packages/PIL/__init__.py",
    # VC++ 运行库，见 ensure_msvc_runtime
    "msvcp140.dll",
]


def dir_size(path: Path) -> int:
    """用 du 算目录大小，比 Python 逐文件 stat 快一个数量级。"""
    if not path.exists():
        return 0
    out = subprocess.run(["du", "-sk", str(path)], capture_output=True, text=True)
    if not out.stdout.strip():
        return 0
    return int(out.stdout.split()[0]) * 1024


def unzip_into(archive: Path, dest: Path, excludes: list[str] | None = None) -> None:
    dest.mkdir(parents=True, exist_ok=True)
    cmd = ["unzip", "-q", "-o", str(archive), "-d", str(dest)]
    if excludes:
        cmd.append("-x")
        cmd.extend(excludes)
    proc = subprocess.run(cmd, capture_output=True, text=True)
    # 轮子里有少量怪字符文件名时 unzip 会返回 1，但内容通常是全的
    if proc.returncode not in (0, 1):
        raise SystemExit(f"解压失败（{archive.name}）：{proc.stderr.strip()[:400]}")


def extract_embed(embed_zip: Path, dest: Path) -> None:
    print(f"      解压 {embed_zip.name}（{embed_zip.stat().st_size / 1048576:.1f} MB）")
    unzip_into(embed_zip, dest)

    pth = dest / "python311._pth"
    if not pth.exists():
        raise SystemExit(f"embed 包里没有 python311._pth，包可能不对：{embed_zip}")
    # 默认的 ._pth 只认工作目录、不加载 site-packages，必须自己写进去
    pth.write_bytes(PTH_CONTENT.encode("ascii"))
    print("      已改写 python311._pth（启用 site-packages）")


# Windows 上 torch / opencv 这些 C++ 扩展依赖 VC++ 运行库（msvcp140.dll 等），
# 而干净的 Windows 系统默认不带（要另装 VC++ 2015-2022 运行库）。
# PySide6 轮子里自带一整套，拷到 python/ 根目录（也就是 python.exe 旁边，
# DLL 搜索优先级最高的位置）就能让所有包都用上。
MSVC_DLLS = (
    "msvcp140.dll",
    "msvcp140_1.dll",
    "msvcp140_2.dll",
    "msvcp140_codecvt_ids.dll",
    "concrt140.dll",
    "vcruntime140.dll",
    "vcruntime140_1.dll",
)


def ensure_msvc_runtime(dest: Path) -> None:
    src = dest / "Lib" / "site-packages" / "PySide6"
    if not src.is_dir():
        print("      没找到 PySide6，跳过 VC++ 运行库补齐")
        return
    copied = 0
    for name in MSVC_DLLS:
        dll = src / name
        if dll.exists():
            shutil.copyfile(dll, dest / name)
            copied += 1
    print(f"      补齐 VC++ 运行库 {copied} 个 DLL（目标机没装 VC++ 也能跑）")


def install_wheel(whl: Path, site_packages: Path) -> None:
    unzip_into(whl, site_packages, EXCLUDES.get(whl.name.split("-", 1)[0].lower()))

    # 少数轮子会把内容放在 <name>-<ver>.data/purelib|platlib 下，需要提到顶层。
    # data/ 里是 man page、scripts/ 里是命令行入口，运行时都用不上，直接丢掉。
    for data_dir in site_packages.glob("*.data"):
        for sub in ("purelib", "platlib"):
            src = data_dir / sub
            if src.is_dir():
                shutil.copytree(src, site_packages, dirs_exist_ok=True)
        shutil.rmtree(data_dir, ignore_errors=True)


def install_all(wheel_dirs: list[Path], site_packages: Path) -> list[Path]:
    """解压全部轮子，返回真正装进去的那些。"""
    site_packages.mkdir(parents=True, exist_ok=True)
    seen: dict[str, Path] = {}
    installed: list[Path] = []

    for folder in wheel_dirs:
        if not folder.is_dir():
            raise SystemExit(f"轮子目录不存在：{folder}")
        for whl in sorted(folder.glob("*.whl")):
            name = whl.name.split("-", 1)[0].lower().replace("_", "-")
            # 同一个包出现在多个目录时先到先得：torch 目录（+cpu 版）排在前面，
            # 后面 rest/ 里同名同版本的 PyPI 轮子会被跳过，不会互相覆盖。
            if name in seen:
                continue
            seen[name] = whl
            installed.append(whl)
            print(f"      + {whl.name}")
            install_wheel(whl, site_packages)

    return installed


def verify(wheels: list[Path], root: Path, site_packages: Path) -> None:
    """两道校验：关键文件在不在；每个轮子的 RECORD 清单是否都解出来了。

    RECORD 校验是这里唯一能自动发现「解压漏文件」的手段——
    打包产物没法在 Mac 上真的跑起来，只能靠它兜底。
    """
    missing = [rel for rel in MUST_HAVE if not (root / rel).exists()]
    if missing:
        raise SystemExit("装配不完整，缺少关键文件：\n  " + "\n  ".join(missing))

    absent: list[str] = []
    checked = 0
    for whl in wheels:
        patterns = EXCLUDES.get(whl.name.split("-", 1)[0].lower(), [])
        with zipfile.ZipFile(whl) as zf:
            members = set(zf.namelist())
            record = next((n for n in members if n.endswith(".dist-info/RECORD")), None)
            if record is None:
                continue
            for line in zf.read(record).decode("utf-8", "replace").splitlines():
                rel = line.rsplit(",", 2)[0].replace("\\", "/")
                if not rel or "/.data/" in rel or rel.split("/")[0].endswith(".data"):
                    continue  # 这些是有意丢掉的（man page / 命令行入口）
                if rel not in members:
                    continue  # 个别轮子的 RECORD 与实际内容对不上（如 setuptools 的 vendor 目录）
                if any(fnmatch.fnmatch(rel, pat) for pat in patterns):
                    continue  # 这些是有意排除的（C++ 头文件、静态库）
                checked += 1
                if not (site_packages / rel).exists():
                    absent.append(f"{whl.name}: {rel}")

    if absent:
        head = "\n  ".join(absent[:15])
        raise SystemExit(
            f"解压后缺少 {len(absent)} 个文件：\n  {head}\n\n请删掉 build_cache/win_runtime 重来。"
        )

    print(f"      RECORD 校验通过：{checked} 个文件全部就位")


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    ap = argparse.ArgumentParser()
    ap.add_argument("--dest", required=True, help="装配到哪个 python/ 目录")
    ap.add_argument("--cache", default=None, help="缓存目录，默认 仓库根/build_cache/win_runtime")
    args = ap.parse_args()

    cache = Path(args.cache) if args.cache else repo / "build_cache" / "win_runtime"
    dest = Path(args.dest).resolve()

    embed_zip = cache / "python-3.11.9-embed-amd64.zip"
    if not embed_zip.exists():
        found = sorted(cache.glob("python-*-embed-amd64.zip"))
        embed_zip = found[0] if found else None
    if not embed_zip or not embed_zip.exists():
        raise SystemExit(f"缓存里没有 Windows 版 Python 安装包：{cache}\n请先运行 fetch_win_wheels.py")

    wheel_dirs = [cache / "wheels" / "torch", cache / "wheels" / "rest"]
    for folder in wheel_dirs:
        if not folder.is_dir():
            raise SystemExit(f"缓存里没有轮子目录：{folder}\n请先运行 fetch_win_wheels.py")

    if dest.exists():
        print(f"      清理旧的 {dest.name}/ ...")
        shutil.rmtree(dest)
    dest.mkdir(parents=True, exist_ok=True)

    print("[1/3] 展开 Python 运行时")
    extract_embed(embed_zip, dest)

    print("[2/3] 展开第三方依赖（这一步最慢，约 1-3 分钟）")
    site = dest / "Lib" / "site-packages"
    wheels = install_all(wheel_dirs, site)

    ensure_msvc_runtime(dest)

    print("[3/3] 校验")
    verify(wheels, dest, site)

    print()
    print(f"      python/ 就绪：{dir_size(dest) / 1048576:.0f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
