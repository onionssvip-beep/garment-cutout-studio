@echo off
chcp 65001 >nul
cd /d "%~dp0"

echo 白底精修台 - 源码运行（不打包，改代码后可直接重启查看）
echo.

if not exist ".venv-win" (
    echo 首次运行：创建虚拟环境并安装依赖，约 10-20 分钟 ...
    py -3.11 -m venv .venv-win || goto :fail
    ".venv-win\Scripts\python.exe" -m pip install -q -U pip
    ".venv-win\Scripts\python.exe" -m pip install -r requirements-win.txt -i https://pypi.tuna.tsinghua.edu.cn/simple || goto :fail
)

".venv-win\Scripts\python.exe" main.py
goto :eof

:fail
echo.
echo [错误] 初始化失败，请检查是否已安装 Python 3.11。
pause
