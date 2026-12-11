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

echo [3/4] 检查模型文件 ...
if not exist "..\hf_cache\hub" (
    echo [错误] 找不到 ..\hf_cache\ ，打包后无法离线加载模型。
    echo        请从 macOS 机器把整个 hf_cache 文件夹拷到仓库根目录。
    pause
    exit /b 1
)

echo [4/4] 打包（约 3-8 分钟）...
".venv-win\Scripts\pyinstaller.exe" build_win.spec --noconfirm --clean
if errorlevel 1 (
    echo [错误] 打包失败，请把上面的报错发给开发者。
    pause
    exit /b 1
)

echo.
echo ============================================
echo   打包完成
echo ============================================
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
echo.
choice /c YN /m "现在就试运行一次吗"
if errorlevel 2 goto :eof
start "" "dist\白底精修台\白底精修台.exe"
