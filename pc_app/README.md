# 白底精修台 · Windows 版

macOS 版（SwiftUI + 独立引擎进程）的 Windows 移植。界面用 PySide6 重写，
**算法一行未改** —— 复用仓库根目录 `engine_server.py` 的全部逻辑。

## 与 macOS 版的关系

```
macOS 版                              Windows 版（本目录）
──────────                            ──────────────────
SwiftUI 界面  ──HTTP──▶ 引擎进程        PySide6 界面 ──HTTP──▶ 引擎线程（同进程）
                                            ↑
                                    同一份 engine_server.py
```

Windows 版把引擎放进**同一个进程**的后台线程：端口交给系统分配（不会撞车），
进程退出引擎即消失（不需要看门狗）。算法、参数、批量状态机、重名保护、
失败重试全部来自 `engine_server.py`，两端行为一致。

## 怎么用（推荐路线）

在 **Mac** 上双击 `一键准备Windows版.command`，仓库根目录会生成
`Windows版-拷贝这个/`（约 1.5 GB）。整个文件夹拷到 Windows 电脑，
双击里面的 `2-启动.bat` 就能用。

**目标电脑需要什么？** Windows 10 / 11 64 位。
**不需要联网、不需要装 Python、不需要装 VC++ 运行库。**

| 路径 | 作用 |
|---|---|
| `python/` | 免安装的 Windows Python 3.11 + 全部依赖（torch CPU 版、PySide6、OpenCV…），VC++ 运行库已补齐 |
| `hf_cache/` | 拍平成普通文件的模型缓存（符号链接拷到 Windows 会变 0 字节死链） |
| `pc_app/` + `engine_server.py` | 界面代码与推理引擎 |
| `2-启动.bat` / `3-自检.bat` | 双击运行 / 出问题先跑自检 |

第一次生成需要联网下载约 360 MB 的 win_amd64 轮子，之后走 `build_cache/` 缓存。
装配完会逐文件对照每个轮子的 RECORD 清单校验，漏一个就报错，不会生成半个包。

## 开发调试（在 Windows 上）

```bat
run_dev.bat
```

首次会自动建 `.venv-win` 并装依赖（10–20 分钟，需要联网），之后秒开。
改完代码直接重启脚本即可。

## 自己打包 exe（可选，需在 Windows 上）

```bat
build_windows.bat
```

PyInstaller 目录版产物在 `dist\白底精修台\`，加参数 `onefile` 出单个 exe。

> 为什么不默认打成单个 exe？
> 单文件 exe 每次启动都要把 ~1.4GB 解压到临时目录，首启 1–2 分钟、还占双份磁盘。
> 目录版是「一个文件夹 + 一个 exe」，体验一样是双击即用，但启动快得多（3–8 秒）。

## 环境要求

| 项目 | 要求 |
|---|---|
| 系统 | Windows 10 64 位 及以上 |
| Python（仅开发/打包时需要） | 3.11 |
| 内存 | 建议 8GB 以上（模型推理峰值约 3GB） |
| 磁盘 | 拷贝包约 1.5GB |
| 显卡 | **不需要**。有 NVIDIA 显卡可换 CUDA 版 torch 加速 |

## 把模型从 Mac 搬到 Windows（一键脚本已自动处理）

HuggingFace 缓存里的 `model.safetensors` **不是普通文件，而是符号链接**。
直接把 `hf_cache` 拖到 U 盘 / 网盘 / 压缩包，链接会变成 **0 字节死链** ——
现象是「程序能启动，但一直卡在模型加载」，排查起来极费时间。

`一键准备Windows版.command` 会自动调用 `tools/stage_hf_cache.py` 拍平：
解开全部符号链接写成真实文件 → 跳过 `blobs/`（避免重复占 424MB）→
校验权重是否为完整的 424MB、是否还有残留链接。产出 `hf_cache_win/`。

单独执行也可以：

```bash
# 在 Mac 的仓库根目录执行（约 1 分钟，产出 424MB 普通文件）
runtime/python/bin/python3 pc_app/tools/stage_hf_cache.py --src hf_cache --dest hf_cache_win
```

## 速度预期

| 硬件 | 单张 900×1200 | 100 张批量 |
|---|---|---|
| 纯 CPU（i5 / i7 近几代） | 约 8–20 秒 | 15–35 分钟 |
| NVIDIA 独显（CUDA 版） | 约 0.5–2 秒 | 1–4 分钟 |

分辨率设置（1536/2048/2304/2560）直接决定耗时，批量建议先用 1536 试跑。

## 界面功能对照

| 功能 | macOS 版 | Windows 版 |
|---|---|---|
| 单张精修 + 前后对比 | ✓ | ✓ |
| 批量队列 + 进度 + ETA | ✓ | ✓ |
| 暂停（当前张完成后停） | ✓ | ✓ |
| 失败一键重试 | ✓ | ✓ |
| 重名自动加后缀 / 覆盖开关 | ✓ | ✓ |
| 拖拽图片或文件夹进窗口 | ✓ | ✓ |
| 精修参数（分辨率/三滑杆/三开关/格式） | ✓ | ✓ |
| 三套主题（浅灰/中性灰/暗黑） | ✓ | ✓ |
| 另存为 / 打开所在文件夹 | ✓ | ✓ |

## 常见问题

**Q：双击 `2-启动.bat`，Windows 弹蓝色提示框说「已保护你的电脑」**
A：因为脚本没有代码签名。点「更多信息」→「仍要运行」。

**Q：启动后一直显示「模型加载中」，超过 90 秒**
A：多半是 `hf_cache` 没拷全。确认拷贝包里存在 `hf_cache\hub\`，且里面没有 0 字节文件。
拷贝包里 `python\` 和 `hf_cache\` 两个目录必须完整，不能只拷一部分。

**Q：报错 `DLL load failed` 或缺少 `VCRUNTIME140.dll` / `MSVCP140.dll`**
A：正常不会发生 —— 装配脚本已把整套 VC++ 运行库放进 `python\` 目录。
若仍出现，说明拷贝包不完整（`python\msvcp140.dll` 丢了），重新拷一次整个文件夹。

**Q：中文路径出问题**
A：代码全程用 `pathlib`，正常支持中文。若遇到异常，先把图片目录换成纯英文路径复现一次。

**Q：用 PyInstaller 打包后启动，报 `operator torchvision::nms does not exist`**
A：torchvision 的 C++ 扩展没被收进包。`build_win.spec` 里已显式收集
`torchvision` 下的 `.pyd` / `.dll`；若仍出现，改用 `collect_all("torchvision")`。
**直接跑拷贝包（`2-启动.bat`）不会触发这个问题。**

## 目录结构

```
pc_app/
├─ main.py                 入口：启界面 + 后台线程拉起引擎 HTTP 服务
├─ core/
│  ├─ paths.py             资源路径（兼容开发目录与打包环境）
│  ├─ engine_host.py       在后台线程启动 engine_server 的 HTTP 服务（端口由系统分配）
│  ├─ api.py               HTTP 客户端（仅标准库，显式禁用系统代理）
│  └─ models.py            参数模型与请求体（字段与 macOS 版一致）
├─ ui/
│  ├─ main_window.py       主窗口 / 侧栏 / 状态栏 / 主题
│  ├─ single_view.py       单张视图 + 画布
│  ├─ batch_view.py        批量视图 + 进度表
│  ├─ inspector.py         右侧精修设置
│  ├─ widgets.py           自绘控件（分段选择/开关/滑杆）
│  ├─ theme.py             三套配色与样式表
│  └─ worker.py            线程任务封装
├─ assets/app.ico          程序图标
├─ tools/
│  ├─ fetch_win_wheels.py  下载 Windows 轮子与 embed 版 Python（Mac 侧，需联网）
│  ├─ build_win_python.py  装配 python/ 运行时并逐文件校验（Mac 侧，离线）
│  ├─ stage_hf_cache.py    拍平模型缓存（Mac → Windows 必做）
│  ├─ doctor.py            目标机自检（烤进拷贝包，对应 3-自检.bat）
│  └─ make_ico.py          生成图标
├─ 一键准备Windows版.command   Mac 侧一键出包
├─ build_win.spec          PyInstaller 配置（目录版）
├─ build_win_onefile.spec  PyInstaller 配置（单文件 exe）
├─ build_windows.bat       一键打包（加参数 onefile 出单文件）
├─ run_dev.bat             源码运行
└─ requirements-win.txt    版本锁定（与 macOS 内置 runtime 一致）
```
