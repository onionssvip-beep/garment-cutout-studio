# 白底精修台 (GarmentWhiteBG)

商业服装白底抠图工具。macOS (Apple Silicon) 原生应用，本地离线运行。

## 架构

```
白底精修台.app          SwiftUI 原生界面（主力）
    │  本地 HTTP (127.0.0.1 随机端口)
    ▼
engine_server.py        推理引擎（纯标准库 ThreadingHTTPServer）
    │
    ├─ BiRefNet_dynamic   抠图模型（MPS，强制 FP32）
    └─ 后处理链路         导向滤波 / 去色溢 / 货号纸保留
```

`legacy/` 是上一代 Gradio 浏览器界面，作为备用方案保留，可直接双击运行。

## 依赖

| 组件 | 说明 |
|---|---|
| macOS | 14.0+，arm64 |
| Python | 3.11（内置于 `runtime/python`，便携） |
| torch | 2.15.0，MPS 加速 |
| 模型 | `ZhengPeng7/BiRefNet_dynamic`（430MB） |

Python 依赖见 `requirements.txt`。

## 准备模型

模型不随仓库分发，首次使用需下载到 `hf_cache/`：

```bash
export HF_HOME="$(pwd)/hf_cache"
python -c "from transformers import AutoModelForImageSegmentation; \
  AutoModelForImageSegmentation.from_pretrained('ZhengPeng7/BiRefNet_dynamic', trust_remote_code=True)"
```

## 构建 App

```bash
./native_app/build_app.sh
```

脚本用 `swiftc` 直接编译 `native_app/*.swift`，生成 `白底精修台.app` 并做本地 ad-hoc 签名。

> **注意**：`白底精修台.app` 依赖与项目根目录同级查找 `engine_server.py` 与 `runtime/python`，
> 请勿单独移动 `.app` 文件。

## 运行

- **主力**：双击 `白底精修台.app`
- **备用**：双击 `legacy/启动抠图工具.command`（浏览器打开 `http://127.0.0.1:7860`）

## 迁移到另一台电脑

不需要安装 Python、不需要 `pip install`——依赖已内置在 `runtime/` 里。

**必须一起拷贝的四样东西**（缺一不可）：

| 项目 | 体积 | 缺失后果 |
|---|---|---|
| `白底精修台.app` | 1.6MB | — |
| `engine_server.py` | 29KB | App 找不到引擎，启动超时 |
| `runtime/` | 1.6GB | 无 Python，引擎起不来 |
| `hf_cache/` | 430MB | 模型无法离线加载，卡在启动超时 |

> ⚠️ **不能只拷 `.app`**。App 靠同级目录定位 `engine_server.py`，单独拖走必然打不开。

**目标机要求**

- Apple Silicon（arm64）。`runtime/python` 是 arm64 二进制，**Intel Mac 无法运行**
  （PyTorch 自 2.3.0 起已不再发布 macOS x86_64 版本，最后一个支持版本是 2.2.2）
- macOS 14.0 及以上（App 要求；`runtime` 本身最低 11.0）

**首次打开被 Gatekeeper 拦截**（几乎必遇）

通过 U 盘、网盘、AirDrop 传输会带上隔离属性，本 App 是本地 ad-hoc 签名，
在别的机器上不受信任，双击会提示"来自身份不明的开发者"。两种解法：

- 图形界面：右键点 App →「打开」→ 再次确认
- 终端（更彻底）：

```bash
xattr -dr com.apple.quarantine 白底精修台.app
```

**验证是否成功**：双击 App，界面右上角状态显示"就绪 / MPS"即正常。

## 核心处理链路

1. EXIF 转正 → 强制 RGB
2. 可选 CLAHE 引导增强（白衣 + 白墙粘连时启用）
3. BiRefNet 推理 → sigmoid alpha，双三次放大回原图尺寸
4. 可选导向滤波细化边缘
5. 可选边缘内缩
6. 阈值截断（0.03 / 0.98）→ 背景底噪清零、主体实心锁定
7. `fur_boost` 幂次调节毛绒边缘
8. 检测背景墙面手写货号纸并保留
9. 三级高斯去色溢
10. 输出 JPG 纯白底 RGB(255,255,255) 或 PNG 透明通道

## 实现要点

- **MPS 上必须使用 FP32**：FP16 会溢出产生 NaN 黑块
- 离线运行：强制 `HF_HUB_OFFLINE=1`，模型内置
- 父进程看门狗：App 退出后引擎自动退出，不留孤儿进程
- 支持 5000 万~1 亿像素超大图

## 已知事项

- `engine_server.py` 与 `legacy/app.py` 存在重复算法代码。
  当前只维护 `engine_server.py`；修改算法时如需旧版同步，请一并更新 `legacy/app.py`。
- `legacy/app.py` 中针对 Gradio 4.x 的兼容补丁在 Gradio 5.x 下无害。
