"""把 HuggingFace 缓存「拍平」成不含符号链接的普通目录。

为什么需要这一步：
    hf_cache/hub/models--*/snapshots/* 下的所有文件都是指向 ../../blobs/ 的**符号链接**。
    · PyInstaller 打包时会跟随链接，但 Windows 上解不开；
    · 用 U 盘 / 网盘 / zip 把 hf_cache 从 Mac 拷到 Windows，符号链接会变成 0 字节死链；
    · Windows 默认不允许普通用户创建符号链接。
    结果就是「模型文件在、但打不开」。

本脚本把链接指向的真实内容复制成普通文件，跳过大块 blobs/ 目录避免重复占用，
并做完整性校验。产出的目录可直接拷到 Windows 使用。

用法：
    runtime/python/bin/python3 pc_app/tools/stage_hf_cache.py
    runtime/python/bin/python3 pc_app/tools/stage_hf_cache.py --dest /Volumes/U盘/hf_cache
"""

import argparse
import shutil
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
DEFAULT_SRC = REPO / "hf_cache"
DEFAULT_DEST = REPO / "hf_cache_win"

# 这些是 HF 的下载中间产物，运行时不需要
SKIP_DIRS = {"blobs", ".locks"}
SKIP_SUFFIX = {".lock", ".incomplete"}

MIN_WEIGHT_BYTES = 300 * 1024 * 1024      # 权重应约 424MB，低于 300MB 视为异常


def flatten(src: Path, dest: Path) -> dict:
    stats = {"files": 0, "links": 0, "bytes": 0, "skipped": 0}

    if dest.exists():
        shutil.rmtree(dest)
    dest.mkdir(parents=True)

    for item in src.rglob("*"):
        rel = item.relative_to(src)
        if any(part in SKIP_DIRS for part in rel.parts):
            stats["skipped"] += 1
            continue
        if item.suffix in SKIP_SUFFIX:
            stats["skipped"] += 1
            continue

        target = dest / rel
        if item.is_symlink():
            real = item.resolve()
            if not real.exists():
                print(f"  !! 死链，已跳过：{rel}")
                stats["skipped"] += 1
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(real, target)          # 跟随链接，写成普通文件
            stats["links"] += 1
            stats["files"] += 1
            stats["bytes"] += target.stat().st_size
        elif item.is_dir():
            target.mkdir(parents=True, exist_ok=True)
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(item, target)
            stats["files"] += 1
            stats["bytes"] += target.stat().st_size

    return stats


def verify(dest: Path) -> bool:
    ok = True
    weights = list(dest.rglob("model.safetensors")) + list(dest.rglob("*.bin"))
    if not weights:
        print("  ✗ 没找到模型权重文件（model.safetensors）")
        return False

    for w in weights:
        size = w.stat().st_size
        flag = "✓" if size >= MIN_WEIGHT_BYTES else "✗"
        print(f"  {flag} 权重 {size / 1024 / 1024:.0f} MB  {w.relative_to(dest)}")
        if size < MIN_WEIGHT_BYTES:
            print("     → 文件过小，多半是符号链接没解开或原缓存不完整")
            ok = False

    links = [p for p in dest.rglob("*") if p.is_symlink()]
    if links:
        print(f"  ✗ 仍残留 {len(links)} 个符号链接")
        ok = False
    else:
        print("  ✓ 没有残留符号链接")

    required = ["config.json"]
    for name in required:
        if not list(dest.rglob(name)):
            print(f"  ✗ 缺少 {name}")
            ok = False
    return ok


def main():
    parser = argparse.ArgumentParser(description="拍平 hf_cache，去掉符号链接")
    parser.add_argument("--src", default=str(DEFAULT_SRC))
    parser.add_argument("--dest", default=str(DEFAULT_DEST))
    args = parser.parse_args()

    src = Path(args.src).expanduser().resolve()
    dest = Path(args.dest).expanduser().resolve()

    if not (src / "hub").is_dir():
        print(f"✗ 源目录无效：{src}\n  应包含 hub/ 子目录", file=sys.stderr)
        return 1

    print(f"源: {src}")
    print(f"目标: {dest}")
    stats = flatten(src, dest)
    print(f"已复制 {stats['files']} 个文件（其中解开 {stats['links']} 个链接），"
          f"共 {stats['bytes'] / 1024 / 1024:.0f} MB，跳过 {stats['skipped']} 项")

    print("完整性校验：")
    if not verify(dest):
        print("\n✗ 校验未通过，请不要用这个目录打包或拷贝", file=sys.stderr)
        return 1

    print(f"\n✓ 完成。可把这个目录整体拷到 Windows：{dest}")
    print("  然后在 Windows 上把 build_windows.bat 里的 hf_cache 指向它，")
    print(f"  或设环境变量 WHITEBG_HF_DIR={dest}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
