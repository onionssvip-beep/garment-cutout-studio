@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion
cd /d "%~dp0"

echo ============================================
echo   白底精修台 - Windows 打包
echo ============================================
echo.

where py >nul 2>nul
if errorlevel 1 (
    echo [错误] 没找到 py 启动器。请先安装 Python 3.11：https://www.python.org/downloads/
    echo        安装时务必勾选 "Add python.exe to PATH"。
    pause
    exit /b 1
)

if not exist ".venv-win" (
    echo [1/4] 创建虚拟环境 .venv-win ...
    py -3.11 -m venv .venv-win
    if errorlevel 1 (
        echo [错误] 创建虚拟环境失败，请确认已安装 Python 3.11。
        pause
        exit /b 1
    )
) else (
    echo [1/4] 复用已有虚拟环境 .venv-win
)

echo [2/4] 安装依赖（首次约 10-20 分钟，torch 较大）...
".venv-win\Scripts\python.exe" -m pip install -q -U pip
".venv-win\Scripts\python.exe" -m pip install -r requirements-win.txt -i https://pypi.tuna.tsinghua.edu.cn/simple
if errorlevel 1 (
    echo [错误] 依赖安装失败。可重试，或改用官方源（去掉 -i 参数）。
    pause
    exit /b 1
)

echo [3/4] 准备模型目录 ...
if not exist "..\hf_cache\hub" (
    echo [错误] 找不到 ..\hf_cache\ 。请把整个 hf_cache 文件夹从 Mac 拷到仓库根目录。
    pause
    exit /b 1
)
if not exist "..\hf_cache_win\hub" (
    echo     正在把模型缓存拍平（去掉符号链接，约 424MB，需要 1 分钟）...
    ".venv-win\Scripts\python.exe" tools\stage_hf_cache.py --src "..\hf_cache" --dest "..\hf_cache_win"
    if errorlevel 1 (
        echo [错误] 模型目录准备失败。常见原因：hf_cache 是从 Mac 拷来但符号链接已损坏，
        echo        请在 Mac 上先运行 stage_hf_cache.py 生成 hf_cache_win 再拷过来。
        pause
        exit /b 1
    )
) else (
    echo     复用已拍平的 ..\hf_cache_win
)
set WHITEBG_HF_DIR=%cd%\..\hf_cache_win

echo [4/4] 打包（约 3-8 分钟）...
if /i "%~1"=="onefile" (
    echo     模式: 单文件 exe（每次启动需解压约 1.4GB，首启 30-90 秒）
    ".venv-win\Scripts\pyinstaller.exe" build_win_onefile.spec --noconfirm
) else (
    echo     模式: 目录版（推荐，启动 3-8 秒）
    ".venv-win\Scripts\pyinstaller.exe" build_win.spec --noconfirm
)
if errorlevel 1 (
    echo [错误] 打包失败，请把上面的报错发给开发者。
    pause
    exit /b 1
)

echo.
echo ============================================
echo   打包完成
echo ============================================
if /i "%~1"=="onefile" (
    echo 单文件: %cd%\dist\白底精修台.exe
    echo.
    echo 提示: 单文件版每次启动都要解压，日常用建议改用目录版（不带参数再跑一次本脚本）。
    goto :run
)

echo 程序目录: %cd%\dist\白底精修台
echo 可执行文件: dist\白底精修台\白底精修台.exe
echo.
echo 正在生成绿色版压缩包 ...
powershell -NoProfile -Command "Compress-Archive -Path 'dist\白底精修台\*' -DestinationPath 'dist\白底精修台-win64.zip' -Force"
if errorlevel 1 (
    echo [提示] 压缩包生成失败，可手动压缩 dist\白底精修台 整个目录。
) else (
    echo 绿色版: dist\白底精修台-win64.zip
)

:run
echo.
choice /c YN /m "现在就试运行一次吗"
if errorlevel 2 goto :eof
if /i "%~1"=="onefile" (
    start "" "dist\白底精修台.exe"
) else (
    start "" "dist\白底精修台\白底精修台.exe"
)
