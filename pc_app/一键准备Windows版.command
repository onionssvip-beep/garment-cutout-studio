#!/bin/bash
# 一键准备 Windows 版：双击即可。全程在这台 Mac 上完成。
#
# 产出「Windows版-拷贝这个」文件夹。里面有完整的 Windows 版 Python 与全部依赖，
# 目标 Windows 电脑**不需要联网、不需要装 Python、不需要装任何东西**，
# 整个文件夹拷过去双击 2-启动.bat 就能用。
#
# 只有第一次需要联网（下载约 360MB 的 Windows 轮子），之后走本机缓存。

set -e
cd "$(dirname "$0")/.."          # 仓库根目录
REPO="$(pwd)"
OUT="$REPO/Windows版-拷贝这个"
CACHE="$REPO/build_cache/win_runtime"

PY="$REPO/runtime/python/bin/python3"
[ -x "$PY" ] || { echo "找不到 runtime/python，请确认在本项目目录内运行"; read -r _; exit 1; }

echo "=============================================="
echo "  白底精修台 · 准备 Windows 版"
echo "=============================================="
echo

# 1. 下载 Windows 版 Python 与全部依赖轮子（有缓存就跳过）
echo "[1/5] 准备 Windows 运行时安装包"
"$PY" "$REPO/pc_app/tools/fetch_win_wheels.py" --cache "$CACHE"
echo

# 2. 拍平模型缓存（符号链接拷到 Windows 会变成 0 字节死链）
if [ -d "$REPO/hf_cache_win/hub" ]; then
    echo "[2/5] 复用已准备好的模型目录（hf_cache_win）"
else
    echo "[2/5] 处理模型文件（约 1 分钟，424MB）..."
    "$PY" "$REPO/pc_app/tools/stage_hf_cache.py" --src "$REPO/hf_cache" --dest "$REPO/hf_cache_win" >/dev/null
    echo "      完成"
fi
echo

# 3. 组装待拷贝文件夹（按白名单逐个拷，避免把构建残留带进去）
echo "[3/5] 组装文件夹 ..."
rm -rf "$OUT"
mkdir -p "$OUT/pc_app"
for item in core ui assets main.py requirements-win.txt README.md; do
    cp -R "$REPO/pc_app/$item" "$OUT/pc_app/$item"
done
# tools 里只有 doctor.py 是给目标机用的，其余是 Mac 侧构建工具
mkdir -p "$OUT/pc_app/tools"
cp "$REPO/pc_app/tools/doctor.py" "$OUT/pc_app/tools/doctor.py"
cp "$REPO/engine_server.py" "$OUT/engine_server.py"
mkdir -p "$OUT/hf_cache/hub"
cp -R "$REPO/hf_cache_win/hub/." "$OUT/hf_cache/hub/"
find "$OUT/pc_app" -name "__pycache__" -type d -prune -exec rm -rf {} + 2>/dev/null || true
echo "      代码与模型就位"
echo

# 4. 装配自包含的 Windows Python（免安装 + 全部依赖）
echo "[4/5] 装配 Windows 版 Python（含全部依赖，约 1-3 分钟）"
"$PY" "$REPO/pc_app/tools/build_win_python.py" --dest "$OUT/python" --cache "$CACHE"
echo

# 5. 放启动脚本和说明，并统一成 Windows 换行
echo "[5/5] 生成启动脚本"
cat > "$OUT/1-先看我.txt" <<'TXT'
白底精修台 · Windows 版
========================

不需要安装任何东西，也不需要联网。Python 和全部依赖都在这文件夹里。

【怎么用】
  双击  2-启动.bat
  第一次启动要加载模型，约 10-40 秒。窗口里出现「引擎就绪」就能拖图进去了。

【出问题怎么办】
  双击  3-自检.bat，它会一项一项告诉你是哪里不对。
  把窗口里的文字整段复制发我，比截图清楚。

【需要知道的】
  · 整个文件夹拷到任何 Windows 10 / 11 的 64 位电脑都能直接用，不用装 Python。
  · 文件夹约 1.4 GB，可以随便移动、改名，但不要拆开只拷一部分。
    尤其 python\ 和 hf_cache\ 两个子目录必须完整。
  · 启动时会有一个黑色命令行窗口，那是程序的运行日志，不要关掉它。
  · 图片只在本机处理，不联网、不上传。
  · 第一次双击如果被 Windows 拦下来（蓝色提示框），点「更多信息」→「仍要运行」。
TXT

cat > "$OUT/2-启动.bat" <<'BAT'
@echo off
chcp 65001 >nul
cd /d "%~dp0"
title 白底精修台

rem 用随包的 Python：不依赖这台电脑装没装 Python，也不读它的全局环境变量
set "PYTHONHOME="
set "PYTHONPATH="
set "PYTHONNOUSERSITE=1"
set "PYTHONUTF8=1"

if not exist "python\python.exe" (
    echo.
    echo [文件不完整] 找不到 python\python.exe
    echo 这个文件夹要整个拷过来，不能只拷一部分。
    echo.
    pause
    exit /b 1
)
if not exist "hf_cache\hub" (
    echo.
    echo [文件不完整] 找不到 hf_cache\hub，模型文件缺失。
    echo 这个文件夹要整个拷过来，不能只拷一部分。
    echo.
    pause
    exit /b 1
)

"python\python.exe" "pc_app\main.py"
set "CODE=%ERRORLEVEL%"
if not "%CODE%"=="0" (
    echo.
    echo [启动失败] 退出码 %CODE%
    echo 把上面的内容整段复制发我；或者先双击 3-自检.bat 看看哪一步不对。
    echo.
    pause
)
BAT

cat > "$OUT/3-自检.bat" <<'BAT'
@echo off
chcp 65001 >nul
cd /d "%~dp0"
title 白底精修台 · 自检

set "PYTHONHOME="
set "PYTHONPATH="
set "PYTHONNOUSERSITE=1"
set "PYTHONUTF8=1"

if not exist "python\python.exe" (
    echo [错误] 找不到 python\python.exe，文件夹可能没拷全。
    pause
    exit /b 1
)

"python\python.exe" "pc_app\tools\doctor.py"
echo.
pause
BAT

# Windows 记事本 / cmd 对 LF 换行不友好，统一成 CRLF
"$PY" - "$OUT" <<'PYEOF'
import pathlib
import sys

root = pathlib.Path(sys.argv[1])
for pattern in ("*.bat", "*.txt"):
    for p in root.glob(pattern):
        data = p.read_bytes().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
        p.write_bytes(data)
PYEOF

SIZE=$(du -sh "$OUT" | cut -f1)
echo
echo "=============================================="
echo "  文件夹已生成：$OUT"
echo "  大小：$SIZE"
echo "=============================================="
echo
echo "接下来：把这个文件夹整个拷到 Windows 电脑（U盘/网盘都行），"
echo "        双击里面的 2-启动.bat 就能用。目标是台不能联网的机器也没问题。"
echo
open "$OUT" 2>/dev/null || true
read -r -p "按回车关闭本窗口" _
