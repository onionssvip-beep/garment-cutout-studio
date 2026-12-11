#!/bin/bash
# 一键准备 Windows 版：双击即可。
# 产出「Windows版-拷贝这个」文件夹，整个拷到 Windows 电脑就能跑。

set -e
cd "$(dirname "$0")/.."          # 仓库根目录
REPO="$(pwd)"
OUT="$REPO/Windows版-拷贝这个"

echo "=============================================="
echo "  白底精修台 · 准备 Windows 版"
echo "=============================================="
echo

PY="$REPO/runtime/python/bin/python3"
[ -x "$PY" ] || { echo "找不到 runtime/python，请确认在本项目目录内运行"; read -r _; exit 1; }

# 1. 拍平模型缓存（符号链接拷到 Windows 会失效）
if [ -d "$REPO/hf_cache_win/hub" ]; then
    echo "[1/3] 复用已准备好的模型目录（hf_cache_win）"
else
    echo "[1/3] 处理模型文件（约 1 分钟，424MB）..."
    "$PY" "$REPO/pc_app/tools/stage_hf_cache.py" --src "$REPO/hf_cache" --dest "$REPO/hf_cache_win" >/dev/null
    echo "      完成"
fi

# 2. 组装待拷贝文件夹
echo "[2/3] 组装文件夹 ..."
rm -rf "$OUT"
mkdir -p "$OUT/pc_app"
for item in core ui tools assets main.py requirements-win.txt build_win.spec build_win_onefile.spec README.md; do
    cp -R "$REPO/pc_app/$item" "$OUT/pc_app/$item"
done
cp "$REPO/engine_server.py" "$OUT/engine_server.py"
mkdir -p "$OUT/hf_cache/hub"
cp -R "$REPO/hf_cache_win/hub/." "$OUT/hf_cache/hub/"
# 清掉缓存与构建残留，避免体积虚胖
find "$OUT/pc_app" -name "__pycache__" -type d -prune -exec rm -rf {} + 2>/dev/null || true

# 3. 放一个双击即用的启动脚本和说明
cat > "$OUT/1-先看我.txt" <<'TXT'
白底精修台 · Windows 版
========================

第一次使用，按顺序做两件事：

【第 1 步】装 Python（只需装一次）
  · 下载：https://www.python.org/downloads/release/python-3119/
  · 选 "Windows installer (64-bit)"
  · 安装时务必勾选最下面那个 "Add python.exe to PATH"

【第 2 步】双击本文件夹里的  2-启动.bat
  · 第一次会自动下载依赖，约 10-20 分钟（看网速），之后秒开
  · 窗口里出现「引擎就绪」就能用了

如果出错
  · 双击 3-自检.bat，它会告诉你是哪一步有问题
  · 把窗口里的内容截图发我

说明
  · 不需要安装本程序，整个文件夹可以随便移动/删除
  · 图片只在本机处理，不联网、不上传
TXT

cat > "$OUT/2-启动.bat" <<'BAT'
@echo off
chcp 65001 >nul
cd /d "%~dp0"
title 白底精修台

where py >nul 2>nul
if errorlevel 1 (
    echo.
    echo [需要先装 Python]
    echo   1. 打开 https://www.python.org/downloads/release/python-3119/
    echo   2. 下载 "Windows installer (64-bit)"
    echo   3. 安装时勾选 "Add python.exe to PATH"
    echo   4. 装完重新双击本文件
    echo.
    pause
    exit /b 1
)

if not exist ".venv" (
    echo 首次运行：正在安装依赖，约 10-20 分钟，请勿关闭窗口...
    echo.
    py -3.11 -m venv .venv
    if errorlevel 1 (
        echo [错误] 创建环境失败，可能没装 Python 3.11。
        pause
        exit /b 1
    )
    ".venv\Scripts\python.exe" -m pip install -q --upgrade pip
    ".venv\Scripts\python.exe" -m pip install -r pc_app\requirements-win.txt -i https://pypi.tuna.tsinghua.edu.cn/simple
    if errorlevel 1 (
        echo.
        echo [错误] 依赖安装失败，请检查网络后重试。
        pause
        exit /b 1
    )
    echo.
    echo 安装完成。
    echo.
)

".venv\Scripts\python.exe" pc_app\main.py
if errorlevel 1 pause
BAT

cat > "$OUT/3-自检.bat" <<'BAT'
@echo off
chcp 65001 >nul
cd /d "%~dp0"
title 白底精修台 · 自检
if not exist ".venv\Scripts\python.exe" (
    echo [提示] 还没装依赖，请先双击 2-启动.bat
    pause
    exit /b 1
)
".venv\Scripts\python.exe" pc_app\tools\doctor.py
pause
BAT

echo "[3/3] 完成"
echo
SIZE=$(du -sh "$OUT" | cut -f1)
echo "=============================================="
echo "  文件夹已生成：$OUT"
echo "  大小：$SIZE"
echo "=============================================="
echo
echo "接下来：把这个文件夹整体拷到 Windows 电脑（U盘/网盘都行），"
echo "        然后按里面 1-先看我.txt 的两步操作。"
echo
open "$OUT" 2>/dev/null || true
read -r -p "按回车关闭本窗口" _
