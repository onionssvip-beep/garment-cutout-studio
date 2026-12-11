<div align="center">

<img src="docs/hero.svg" alt="白底精修台 — 商业服装白底抠图工作台" width="100%" />

### 白底精修台 · Garment Cutout Studio

**商业服装白底抠图 · macOS 原生 App · 100% 本地离线**

![macOS 14+](https://img.shields.io/badge/macOS-14.0%2B-1d1d1f?style=for-the-badge&logo=apple&logoColor=white)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-2b6cb0?style=for-the-badge)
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

**目标机要求**

- Apple Silicon（arm64）。`runtime/python` 是 arm64 二进制，**Intel Mac 无法运行**（PyTorch 自 2.3.0 起不再发布 macOS x86_64 版本，最后支持的是 2.2.2）
- macOS 14.0 及以上（App 要求；`runtime` 本身最低 11.0）

**首次打开被 Gatekeeper 拦截**（几乎必遇）

经 U 盘、网盘、AirDrop 传输会带上隔离属性；本 App 是本地 ad-hoc 签名，在别的机器上不受信任。两种解法：

- 图形界面：右键点 App →「打开」→ 再次确认
- 终端（更彻底）：

```bash
xattr -dr com.apple.quarantine 白底精修台.app
```

**验证**：双击 App，右上角状态显示「就绪 / MPS」即正常。

</details>

## 🛠 技术细节

<details>
<summary><b>展开：环境依赖、实现要点、引擎 HTTP 端点</b></summary>

**环境依赖**

| 组件 | 说明 |
| :--- | :--- |
| macOS | 14.0+，arm64 |
| Python | 3.11（正式分发内置于 `runtime/python`，便携） |
| torch | 2.15.x，MPS 加速 |
| 模型 | `ZhengPeng7/BiRefNet_dynamic`（430 MB） |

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
- `build_app.sh` 依赖 `runtime/python` 生成图标，从源码构建请按[路径 B](#-快速开始)的软链方式处理。
- 仓库尚未添加 `LICENSE` 文件。

## 🙏 致谢

- [BiRefNet](https://github.com/ZhengPeng7/BiRefNet) · `ZhengPeng7/BiRefNet_dynamic` 抠图模型
- [PyTorch](https://pytorch.org/) · [Transformers](https://huggingface.co/docs/transformers) · [Pillow](https://python-pillow.org/) · [OpenCV](https://opencv.org/)

---

<div align="center">

白底精修台 · SwiftUI + BiRefNet · 本地运行，图片不出本机

</div>
