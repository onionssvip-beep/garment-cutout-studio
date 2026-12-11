<div align="center">

<img src="docs/hero.svg" alt="白底精修台 — 商业服装白底抠图工作台" width="100%" />

### 白底精修台 · Garment Cutout Studio

**商业服装白底抠图 · macOS 原生 App · 100% 本地离线**

![macOS 14+](https://img.shields.io/badge/macOS-14.0%2B-1d1d1f?style=for-the-badge&logo=apple&logoColor=white)
![通用二进制](https://img.shields.io/badge/通用二进制-arm64%20%2B%20Intel-2b6cb0?style=for-the-badge)
![SwiftUI](https://img.shields.io/badge/SwiftUI-原生界面-0a84ff?style=for-the-badge)
![Python 3.11](https://img.shields.io/badge/Python-3.11-3776ab?style=for-the-badge&logo=python&logoColor=white)
![PyTorch MPS](https://img.shields.io/badge/PyTorch-MPS%20FP32-ee4c2c?style=for-the-badge&logo=pytorch&logoColor=white)
![BiRefNet](https://img.shields.io/badge/BiRefNet-dynamic-6f42c1?style=for-the-badge)
![100% 离线](https://img.shields.io/badge/网络-完全离线-2f855a?style=for-the-badge)

[快速开始](#-快速开始) · [功能亮点](#-功能亮点) · [处理链路](#-处理链路) · [架构](#-架构) · [迁移到另一台电脑](#-迁移到另一台电脑) · [技术细节](#-技术细节)

</div>

---

<details>
<summary><b>📖 展开完整目录</b></summary>

- [✨ 这是什么](#-这是什么)
- [🎯 功能亮点](#-功能亮点)
- [🚀 快速开始](#-快速开始)
- [🔬 处理链路](#-处理链路)
- [🧩 架构](#-架构)
- [📦 迁移到另一台电脑](#-迁移到另一台电脑)
- [🛠 技术细节](#-技术细节)
- [⚠️ 已知事项](#%EF%B8%8F-已知事项)
- [🙏 致谢](#-致谢)

</details>

## ✨ 这是什么

电商服装图批量转 **纯白底 JPG** 或 **透明底 PNG** 的本地工具。SwiftUI 原生界面负责操作和预览，Python 推理引擎跑在 Apple Silicon 的 MPS 上 —— 图片不出本机、不联网、不上传。

| 拍摄现场常见的麻烦 | 这里怎么处理 |
| :--- | :--- |
| 白墙拍白衣，主体和背景粘在一起 | 可选 CLAHE 引导增强 + 导向滤波细化边缘 |
| 毛绒、针织边缘发糊或带白边 | `fur_boost` 幂次调节 + 三级高斯去色溢 |
| 背景墙上的手写货号纸被一起抠掉 | 自动检测并保留货号纸 |
| 背景残留灰噪点、主体半透明 | 阈值截断（`0.03 / 0.98`）清零底噪、锁定实心 |
| 超大图（5000 万 ~ 1 亿像素） | 分档推理边长 + 双三次放大回原尺寸 |
| 商品图不能传给第三方服务 | 强制离线，模型与运行时都在本地 |

## 🎯 功能亮点

| 能力 | 说明 |
| :--- | :--- |
| 🖼 单张精修 | 「前后对比 / 成片 / 原图」三种画布视图，参数实时可调 |
| 📚 批量队列 | 进度、成功数、平均耗时与 ETA；失败图片一键重试 |
| 🎚 可调参数 | 推理边长 1536 / 2048 / 2304 / 2560、边缘内缩、对比增强、毛绒增强、边缘锐化、去色溢、货号纸保留 |
| 📤 双格式输出 | JPG 严格 `RGB(255,255,255)` 最高画质无抽样；PNG 完整 RGBA 透明通道 |
| 🎨 四套外观 | 跟随系统 / 纯净浅灰 / 中性灰暗室 / 深邃暗黑，暗室便于检视白边 |
| 🛡 不覆盖成片 | 同名文件自动重命名，批量处理不会静默覆盖已有图片 |
| 🔌 完全离线 | 强制 `HF_HUB_OFFLINE=1`，启动后无任何网络请求 |

## 🚀 快速开始

> [!IMPORTANT]
> 本仓库是**源码快照**：`.gitignore` 排除了 `runtime/`（1.6 GB 便携 Python）、`hf_cache/`（430 MB 模型权重）和 `白底精修台.app`。所以 **clone 下来不能直接双击运行**，请按下面两条路径二选一。

### 路径 A · 已有完整工作目录（最常见）

双击 `白底精修台.app`，界面右上角显示「就绪 / MPS」即可开工。
备用方案：双击 `legacy/启动抠图工具.command`，浏览器打开 `http://127.0.0.1:7860`（上一代 Gradio 界面）。

### 路径 B · 从本仓库源码构建

前置条件：macOS 14.0+、Apple Silicon、Python 3.11、Xcode Command Line Tools（提供 `swiftc`）。

```bash
# 1. 虚拟环境 + 依赖（venv/ 已被忽略，引擎会自动识别）
python3 -m venv venv
venv/bin/pip install -r requirements.txt

# 2. 首次下载模型到本地缓存（约 430 MB）
export HF_HOME="$(pwd)/hf_cache"
venv/bin/python -c "from transformers import AutoModelForImageSegmentation; \
  AutoModelForImageSegmentation.from_pretrained('ZhengPeng7/BiRefNet_dynamic', trust_remote_code=True)"

# 3. 让构建脚本的图标步骤也能找到 Python，然后编译
mkdir -p runtime && ln -s ../venv runtime/python
./native_app/build_app.sh
```

> [!NOTE]
> `build_app.sh` 第 2 步固定调用 `runtime/python/bin/python3` 生成 `AppIcon.icns`，上面的软链是为了兼容这一路径；引擎本身会在 `runtime/python` 与 `venv` 之间自动回退。
> 编译出的 `白底精修台.app` 靠**同级目录**定位 `engine_server.py` 与 `runtime/python`，**请勿单独移动 `.app` 文件**。

## 🔬 处理链路

<img src="docs/pipeline.svg" alt="输入规范化 → BiRefNet 推理 → 边缘精修 → 成片输出" width="100%" />

<details>
<summary><b>展开 10 步文字版</b></summary>

1. EXIF 转正 → 强制 RGB
2. 可选 CLAHE 引导增强（白衣 + 白墙粘连时启用）
3. BiRefNet 推理 → sigmoid alpha，双三次放大回原图尺寸
4. 可选导向滤波细化边缘
5. 可选边缘内缩
6. 阈值截断（`0.03 / 0.98`）→ 背景底噪清零、主体实心锁定
7. `fur_boost` 幂次调节毛绒边缘
8. 检测背景墙面手写货号纸并保留
9. 三级高斯去色溢
10. 输出 JPG 纯白底 `RGB(255,255,255)` 或 PNG 透明通道

</details>

## 🧩 架构

```text
白底精修台.app            SwiftUI 原生界面（主力）
      │  本地 HTTP · 127.0.0.1 随机端口
      ▼
engine_server.py          推理引擎（纯标准库 ThreadingHTTPServer）
      │
      ├─ BiRefNet_dynamic 抠图模型（MPS，强制 FP32）
      └─ 后处理链路        导向滤波 / 去色溢 / 货号纸保留
```

`legacy/` 是上一代 Gradio 浏览器界面，本地保留作备用方案，不纳入版本控制。

`pc_app/` 是 **Windows 版**（跨平台原生界面）：界面用 PySide6 重写，算法复用同一份
`engine_server.py`，可打包为免安装绿色版。详见 [pc_app/README.md](pc_app/README.md)。

### Windows 版：一次生成，离线可用

双击 `pc_app/一键准备Windows版.command`，会在仓库根目录生成 **`Windows版-拷贝这个/`**（约 1.5 GB）：

| 内容 | 作用 |
| :--- | :--- |
| `python/` | 免安装的 Windows Python 3.11 + 全部依赖（torch CPU 版、PySide6、OpenCV…），连 VC++ 运行库都已补齐 |
| `hf_cache/` | 拍平成普通文件的模型缓存（符号链接直接拷到 Windows 会变成 0 字节死链） |
| `pc_app/` + `engine_server.py` | 界面代码与推理引擎 |
| `2-启动.bat` / `3-自检.bat` | 双击运行 / 出问题先跑自检 |

**目标 Windows 电脑不需要联网、不需要装 Python、不需要装 VC++ 运行库。** 轮子在 Mac 上交叉下载，装配时逐文件校验。

第一次生成需要联网下载约 360 MB 的 win_amd64 轮子，之后走 `build_cache/` 缓存（不进 git）。

## 📦 迁移到另一台电脑

<details>
<summary><b>展开：必须一起拷贝的四样东西 + Gatekeeper 处理</b></summary>

不需要安装 Python、不需要 `pip install` —— 依赖已内置在 `runtime/`。

| 项目 | 体积 | 缺失后果 |
| :--- | :--- | :--- |
| `白底精修台.app` | 1.6 MB | — |
| `engine_server.py` | 29 KB | App 找不到引擎，启动超时 |
| `runtime/` | 1.6 GB | 无 Python，引擎起不来 |
| `hf_cache/` | 430 MB | 模型无法离线加载，卡在启动超时 |

> ⚠️ **不能只拷 `.app`**。App 靠同级目录定位 `engine_server.py`，单独拖走必然打不开。

### 到新电脑后的标准顺序（顺序错了必失败）

**第 1 步：拷** —— 整个文件夹一起拷（不能只拷 `.app`）。

**第 2 步：双击 `首次打开.command`**（不用终端）。第一次会被 Gatekeeper 拦一次，放行即可：

1. 弹窗「无法打开…因为 Apple 无法检查」→ 点 **「好」**（**不要点「移到废纸篓」**）
2. 打开 **系统设置 → 隐私与安全性**，往下滚到「安全性」，会看到「已阻止使用「首次打开.command」」
   → 点 **「仍要打开」** → 输密码 / 指纹
3. **再双击一次** `首次打开.command` → 弹「确定要打开吗？」→ 点 **「打开」**

之后它会自动：清隔离 → 复查 → 运行时自检 → 启动 App。**不需要再开终端**，以后这个脚本也能直接双击。

> 如果双击后被**文本编辑**打开了，说明执行权限在传输中丢了：
> 右键 →「打开方式」→「终端.app」，或终端里 `chmod +x 首次打开.command`。

**终端备用方案**（不信任脚本时用）：

```bash
cd "/路径/这个文件夹"
xattr -dr com.apple.quarantine .
bash 首次打开.command
```

> [!CAUTION]
> **⛔ 千万不要先双击 `.app`。** 带隔离标记的未公证 App 首次双击会被 macOS 复制到只读容器运行
> （App Translocation，路径形如 `/var/folders/.../T/AppTranslocation/<UUID>/d/`），
> 那里没有同级的 `runtime`，必然报引擎异常；对它执行 `xattr` 还会报
> `[Errno 30] Read-only file system`。一旦发生：⌘Q 退出 → 按上面第 2 步放行脚本 → 重来。

**目标机要求**

- Apple Silicon（arm64）。`runtime/python` 是 arm64 二进制
- macOS 14.0 及以上（App 要求；`runtime` 本身最低 11.0）

> [!TIP]
> **Intel Mac 也能用**：`白底精修台.app` 现已编译为 **通用二进制**（arm64 + x86_64），
> Intel 机器会自动改走 `intel_mac/runtime_x86_64`（torch 2.2.2）。有 AMD 独显时仍可用 MPS 加速，
> 集显则回落 CPU。但两套运行时互不通用，Intel 机器必须用 `intel_mac/` 整个目录，详见
> [`intel_mac/README.md`](intel_mac/README.md)（PyTorch 自 2.3.0 起不再发布 macOS x86_64 版本，最后支持的是 2.2.2）。


**首次打开被 Gatekeeper 拦截**（几乎必遇）

经 AirDrop、网盘、邮件、浏览器下载传输会**给每个文件**打上隔离属性；本 App 是本地 ad-hoc 签名，在别的机器上不受信任。

> [!WARNING]
> 只清 `.app` 是不够的。`runtime/python` 里有 **51 个 `.dylib` + 254 个 `.so`**，
> Python 启动时会逐个弹「无法验证开发者」，点不完也没意义（每点一次只放行一个文件）。
> **必须对整个文件夹清一次**。

最省事：双击文件夹里的 **`修复隔离.command`**（没有终端操作，几秒钟清完并自检）。

或终端手动执行（作用于**整个文件夹**，不是 `.app`）：

```bash
xattr -dr com.apple.quarantine "$(pwd)"
```

清完再双击 App。若仍有个别弹窗，去 **系统设置 → 隐私与安全性**，底部点「仍要打开」放行即可（通常只剩 1～2 个）。
App 异常时状态栏也有「修复隔离」按钮，效果相同。

> [!CAUTION]
> **顺序很重要：必须先清隔离、再双击。** 如果直接双击一个带隔离标记的 App，
> macOS 会把它复制到只读的临时容器里运行（App Translocation，
> 路径形如 `/var/folders/.../T/AppTranslocation/<UUID>/d/`），
> 此时它看不到同级的 `engine_server.py` / `runtime`，还会报
> `xattr: [Errno 30] Read-only file system`。
> 遇到这种情况：退出 App → 在真实文件夹里执行 `xattr -dr com.apple.quarantine .` → 重新双击。

用 U 盘或局域网 `scp` 拷贝通常不打隔离标记，可跳过这一步。

**验证**：双击 App，右上角状态显示「已就绪 · MPS 加速」即正常（Intel 集显机器显示「已就绪 · CPU 推理」，也能用，只是慢）。

</details>

## 🛠 技术细节

<details>
<summary><b>展开：环境依赖、实现要点、引擎 HTTP 端点</b></summary>

**环境依赖**

| 组件 | 说明 |
| :--- | :--- |
| macOS | 14.0+，arm64 或 x86_64（通用二进制） |
| Python | 3.11（正式分发内置于 `runtime/python` 与 `intel_mac/runtime_x86_64`） |
| torch | arm64：2.15.x；Intel：2.2.2。设备由 `_mps_selftest()` 实算后决定（MPS / CPU） |
| 模型 | `ZhengPeng7/BiRefNet_dynamic`（430 MB） |

App 为通用二进制：`swiftc` 分别编译 `arm64-apple-macosx14.0` 与 `x86_64-apple-macosx14.0`，再 `lipo` 合并；
运行时目录按 `uname -m` 选择，arm64 与 x86_64 各用一套独立依赖。

依赖范围锁见 `requirements.txt`，精确到补丁号的清单见 `requirements.lock.txt`。

**实现要点**

- **MPS 上必须用 FP32**：FP16 会溢出产生 NaN 黑块
- **离线运行**：强制 `HF_HUB_OFFLINE=1`，模型内置
- **父进程看门狗**：App 退出后引擎自动退出，不留孤儿进程（跨平台存活检测，避免 Windows 下误杀）
- **超大图**：支持 5000 万 ~ 1 亿像素
- **端口占用检测**：引擎启动前先探测，避免 63 秒盲等

**引擎 HTTP 端点**（仅监听 `127.0.0.1`）

| 方法 | 路径 | 用途 |
| :--- | :--- | :--- |
| GET | `/health` | 状态、设备、模型、加载耗时 |
| POST | `/process_single` | 单张处理 |
| POST | `/batch/start` `/batch/status` `/batch/retry` `/batch/stop` | 批量队列 |
| POST | `/shutdown` | 关闭引擎 |

</details>

## ⚠️ 已知事项

- `engine_server.py` 与 `legacy/app.py` 存在重复算法代码。当前只维护 `engine_server.py`；修改算法时如需旧版同步，请一并更新 `legacy/app.py`。
- `legacy/app.py` 中针对 Gradio 4.x 的兼容补丁在 5.x 下无害。
- `build_app.sh` 生成图标时依次尝试 `runtime/python` → `intel_mac/runtime_x86_64/python` → `venv`，都找不到则跳过图标继续编译。
- 仓库尚未添加 `LICENSE` 文件。

## 🙏 致谢

- [BiRefNet](https://github.com/ZhengPeng7/BiRefNet) · `ZhengPeng7/BiRefNet_dynamic` 抠图模型
- [PyTorch](https://pytorch.org/) · [Transformers](https://huggingface.co/docs/transformers) · [Pillow](https://python-pillow.org/) · [OpenCV](https://opencv.org/)

---

<div align="center">

白底精修台 · SwiftUI + BiRefNet · 本地运行，图片不出本机

</div>
