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

## 三种用法

### 1. 绿色版（给最终用户，推荐）

拿到 `白底精修台-win64.zip` 后：

1. 解压到任意目录（建议非系统盘，路径别带特殊符号）
2. 双击 `白底精修台.exe`
3. 首次启动要加载 430MB 模型，等 3–8 秒出现「引擎就绪」即可用

**免安装、不写注册表、可整体拷到别的电脑**。删掉文件夹即卸载。

> 为什么不默认打成单个 exe 文件？
> 单文件 exe 每次启动都要把 ~1.4GB 解压到临时目录，首启 1–2 分钟、还占双份磁盘。
> 目录版是"一个文件夹 + 一个 exe"，体验一样是双击即用，但启动快得多（3–8 秒）。
> **确实需要单文件**时，执行 `build_windows.bat onefile`，产物是 `dist\白底精修台.exe`。

### 2. 源码运行（开发调试）

```bat
run_dev.bat
```

首次会自动建虚拟环境装依赖（10–20 分钟），之后秒开。改完代码直接重启脚本即可。

### 3. 自己打包

```bat
build_windows.bat
```

流程：建 `.venv-win` → 装依赖 → 校验 `hf_cache` → PyInstaller 打包 → 生成 zip。
产物在 `dist\白底精修台\`。

## 环境要求

| 项目 | 要求 |
|---|---|
| 系统 | Windows 10 64 位 及以上 |
| Python（仅开发/打包时需要） | 3.11 |
| 内存 | 建议 8GB 以上（模型推理峰值约 3GB） |
| 磁盘 | 绿色版约 2GB，打包过程额外需要 4GB |
| 显卡 | **不需要**。有 NVIDIA 显卡可换 CUDA 版加速 |

## 把模型从 Mac 搬到 Windows（关键一步，别跳过）

HuggingFace 缓存里的 `model.safetensors` **不是普通文件，而是符号链接**。
直接把 `hf_cache` 拖到 U 盘 / 网盘 / 压缩包，链接会变成 **0 字节死链** ——
现象是「程序能启动，但一直卡在模型加载」，排查起来极费时间。

正确做法：**先在 Mac 上拍平，再拷贝**。

```bash
# 在 Mac 的仓库根目录执行（约 1 分钟，产出 424MB 普通文件）
runtime/python/bin/python3 pc_app/tools/stage_hf_cache.py
```

脚本会：

1. 把所有符号链接解开，写成真实文件
2. 跳过 `blobs/`（避免重复占用 424MB）
3. 校验权重是否为完整的 424MB、是否还有残留链接

产出 `hf_cache_win/`（注意：**没有 `hub` 以外的冗余，可直接拷贝**）。
把这个目录连同整个仓库一起拷到 Windows，放在仓库根目录即可——
`build_windows.bat` 会自动识别 `hf_cache_win/`，失败时再回退到 `hf_cache/`。

> 也可以只拷 `hf_cache_win` + `pc_app` + `engine_server.py` 到 Windows，
> 不必搬整个仓库（`runtime/` 是 macOS 专用的，Windows 用不到）。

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

**Q：双击 exe 弹「Windows 已保护你的电脑」**
A：因为没有代码签名。点「更多信息」→「仍要运行」。或用 `build_windows.bat` 自己打的包，通常不会拦。

**Q：启动后一直显示「模型加载中」**
A：多半是 `hf_cache` 没打包进去。确认 `dist\白底精修台\_internal\hf_cache\hub` 存在；
源码运行时确认仓库根目录有 `hf_cache\hub`。

**Q：报错 `DLL load failed` 或缺少 `VCRUNTIME140.dll`**
A：装一次 [Microsoft VC++ 2015-2022 运行库](https://aka.ms/vs/17/release/vc_redist.x64.exe)（多数电脑已自带）。

**Q：中文路径出问题**
A：代码全程用 `pathlib`，正常支持中文。若遇到异常，先把图片目录换成纯英文路径复现一次。

**Q：打包后启动，日志里报 `operator torchvision::nms does not exist`**
A：说明 torchvision 的 C++ 扩展没被正确收进包。spec 里已加
`collect_dynamic_libs("torchvision")`；若仍出现，把 `build_win.spec` 里的
`binaries=...` 换成 `--collect-all torchvision`（命令行）或
`from PyInstaller.utils.hooks import collect_all; d,b,h = collect_all("torchvision")`。
**源码方式（`run_dev.bat`）不会触发这个问题**，可先用它确认功能正常。

**Q：杀毒软件报毒**
A：PyInstaller 打包的程序常被误报。可加白名单，或改用源码运行。

## 目录结构

```
pc_app/
├─ main.py                 入口：启界面 + 后台拉起引擎
├─ core/
│  ├─ paths.py             资源路径（兼容开发/打包）
│  ├─ engine_host.py       在后台线程启动 engine_server 的 HTTP 服务
│  ├─ api.py               HTTP 客户端（仅标准库）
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
├─ build_win.spec          PyInstaller 配置（目录版，推荐）
├─ build_win_onefile.spec  PyInstaller 配置（单文件 exe）
├─ build_windows.bat       一键打包（加参数 onefile 出单文件）
├─ run_dev.bat             源码运行
├─ tools/make_ico.py       生成图标
├─ tools/stage_hf_cache.py 拍平模型缓存（Mac → Windows 必做）
└─ requirements-win.txt    锁定版本（与 macOS 内置 runtime 一致）
```
