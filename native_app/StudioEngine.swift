import AppKit
import Foundation
import Network
import SwiftUI

@MainActor
final class StudioEngine: ObservableObject {
    @Published var engineStatus: String = "starting"
    @Published var deviceName: String = "MPS"
    @Published var loadTime: Double = 0
    @Published var engineError: String = ""

    @Published var singleInputURL: URL? = nil
    @Published var singleOriginalImage: NSImage? = nil
    @Published var singleResultImage: NSImage? = nil
    @Published var singleOutputFileURL: URL? = nil
    @Published var singleSuggestedName: String = ""
    @Published var singleWidth: Int = 0
    @Published var singleHeight: Int = 0
    @Published var singleElapsed: Double = 0
    @Published var singleFileSize: Int = 0
    @Published var singleCornerRGB: [Int] = []
    @Published var singleIsPNG: Bool = false
    @Published var isProcessingSingle: Bool = false
    @Published var singleError: String = ""
    @Published var toastMessage: String = ""

    @Published var batchInputDir: String = ""
    @Published var batchOutputDir: String = ""
    @Published var batchInputImageCount: Int = 0
    @Published var batchStatus: BatchStatus = .idle
    @Published var batchError: String = ""

    private var backendProcess: Process?
    private var api = StudioAPIClient(port: 18923)
    private var healthTask: Task<Void, Never>?
    private var batchPollTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    init() {
        startEngine()
    }

    func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            if !Task.isCancelled {
                toastMessage = ""
            }
        }
    }

    private func locateBaseDirectory() -> URL {
        let fm = FileManager.default
        let siblingDir = Bundle.main.bundleURL.deletingLastPathComponent()
        if fm.fileExists(atPath: siblingDir.appendingPathComponent("engine_server.py").path) {
            return siblingDir
        }
        if let resURL = Bundle.main.resourceURL,
           fm.fileExists(atPath: resURL.appendingPathComponent("engine_server.py").path) {
            return resURL
        }
        return URL(fileURLWithPath: fm.currentDirectoryPath)
    }

    /// 找到一个本机可用的端口，被占用则重挑，避免引擎启动即崩溃。
    private func findAvailablePort() -> Int? {
        for _ in 0..<60 {
            let candidate = Int.random(in: 18910...19890)
            if !Self.isPortInUse(candidate) {
                return candidate
            }
        }
        return nil
    }

    /// 判断端口是否已被占用：尝试连接本机该端口。
    /// 能连上说明有程序在监听（端口被占）；连不上说明空闲。
    /// 使用 Network.framework 而非裸 socket：App 沙箱下 socket() 可能受限导致误判。
    private static func isPortInUse(_ port: Int) -> Bool {
        final class Box: @unchecked Sendable {
            private let lock = NSLock()
            private var value = false
            var isSet: Bool {
                lock.lock(); defer { lock.unlock() }
                return value
            }
            func set() {
                lock.lock(); defer { lock.unlock() }
                value = true
            }
        }

        let semaphore = DispatchSemaphore(value: 0)
        let box = Box()
        let queue = DispatchQueue(label: "port.check")
        let connection = NWConnection(
            host: .ipv4(.loopback),
            port: NWEndpoint.Port(rawValue: UInt16(port))!,
            using: .tcp
        )
        connection.stateUpdateHandler = { state in
            switch state {
            case .ready:
                box.set()
                semaphore.signal()
            case .failed, .waiting, .cancelled:
                semaphore.signal()
            default:
                break
            }
        }
        connection.start(queue: queue)
        // 最多等 0.4 秒，超时视为空闲
        _ = semaphore.wait(timeout: .now() + 0.4)
        connection.cancel()
        return box.isSet
    }

    func startEngine() {
        let baseDir = locateBaseDirectory()
        let scriptURL = baseDir.appendingPathComponent("engine_server.py")
        let portablePython = baseDir.appendingPathComponent("runtime/python/bin/python3")
        let venvPython = baseDir.appendingPathComponent("venv/bin/python3")

        let pythonURL: URL
        if FileManager.default.isExecutableFile(atPath: portablePython.path) {
            pythonURL = portablePython
        } else if FileManager.default.isExecutableFile(atPath: venvPython.path) {
            pythonURL = venvPython
        } else {
            engineStatus = "error"
            engineError = "未找到便携 Python 环境（runtime/python）。"
            return
        }

        guard FileManager.default.fileExists(atPath: scriptURL.path) else {
            engineStatus = "error"
            engineError = "未找到 engine_server.py。"
            return
        }

        guard let port = findAvailablePort() else {
            engineStatus = "error"
            engineError = "连续 60 次都找不到可用端口（18910–19890 似乎都被占用），请关闭其他占用程序后重试。"
            return
        }
        api = StudioAPIClient(port: port)
        engineStatus = "loading"
        engineError = ""

        let task = Process()
        task.executableURL = pythonURL
        task.currentDirectoryURL = baseDir
        task.arguments = [
            scriptURL.path,
            "--port", "\(port)",
            "--parent-pid", "\(ProcessInfo.processInfo.processIdentifier)"
        ]

        var env = ProcessInfo.processInfo.environment
        env["HF_HOME"] = baseDir.appendingPathComponent("hf_cache").path
        env["HF_HUB_OFFLINE"] = "1"
        env["HF_HUB_DISABLE_XET"] = "1"
        env["PYTORCH_ENABLE_MPS_FALLBACK"] = "1"
        env["PYTHONUNBUFFERED"] = "1"
        task.environment = env

        do {
            try task.run()
            backendProcess = task
            startHealthPolling()
        } catch {
            engineStatus = "error"
            engineError = "启动本地推理引擎失败：\(error.localizedDescription)"
        }
    }

    func shutdownEngine() {
        healthTask?.cancel()
        batchPollTask?.cancel()
        if let proc = backendProcess, proc.isRunning {
            proc.terminate()
        }
        backendProcess = nil
    }

    private func startHealthPolling() {
        healthTask?.cancel()
        let client = api
        healthTask = Task {
            for _ in 0..<180 {
                if Task.isCancelled { return }
                // 引擎进程已退出（常见于端口绑定失败）——立即报错，不必等超时
                if let proc = self.backendProcess, !proc.isRunning {
                    if self.engineStatus != "ready" {
                        self.engineStatus = "error"
                        self.engineError = "推理引擎启动后立即退出（可能是端口被占用或 Python 环境异常）。"
                    }
                    return
                }
                if let health = try? await client.fetchHealth() {
                    self.deviceName = health.device
                    self.loadTime = health.load_time
                    self.engineStatus = health.status
                    self.engineError = health.error
                    if health.status == "ready" || health.status == "error" {
                        return
                    }
                }
                try? await Task.sleep(nanoseconds: 350_000_000)
            }
            if self.engineStatus != "ready" {
                self.engineStatus = "error"
                self.engineError = "本地推理引擎启动超时。"
            }
        }
    }

    func loadSingleInput(url: URL) {
        let ext = url.pathExtension.lowercased()
        guard StudioFileHelper.validExts.contains(ext) else {
            singleError = "不支持的图片格式：.\(ext)"
            return
        }
        singleInputURL = url
        singleError = ""
        singleResultImage = nil
        singleOutputFileURL = nil
        singleSuggestedName = ""
        singleCornerRGB = []
        singleElapsed = 0
        singleFileSize = 0

        Task.detached(priority: .userInitiated) {
            let img = StudioFileHelper.loadDisplayImage(from: url, maxPixel: 2400)
            let dims = StudioFileHelper.readPixelDimensions(from: url)
            await MainActor.run {
                if self.singleInputURL == url {
                    self.singleOriginalImage = img
                    if let d = dims {
                        self.singleWidth = d.width
                        self.singleHeight = d.height
                    }
                }
            }
        }
    }

    func processSingle(settings: MattingSettings) {
        guard let inputURL = singleInputURL, !isProcessingSingle else { return }
        isProcessingSingle = true
        singleError = ""
        let client = api

        let payload: [String: Any] = [
            "input_path": inputURL.path,
            "max_side": settings.maxSide,
            "edge_shrink": settings.edgeShrink,
            "contrast_boost": settings.contrastBoost,
            "fur_boost": settings.furBoost,
            "decontaminate": settings.decontaminate,
            "edge_sharpen": settings.edgeSharpen,
            "keep_sku_note": settings.keepSkuNote,
            "output_format": settings.outputFormat.rawValue
        ]

        Task {
            do {
                let resp = try await client.processSingle(payload: payload)
                if resp.ok, let outPath = resp.output_path, let previewPath = resp.preview_path {
                    let previewURL = URL(fileURLWithPath: previewPath)
                    let loadedPreview = await Task.detached(priority: .userInitiated) {
                        NSImage(contentsOf: previewURL)
                    }.value
                    self.singleResultImage = loadedPreview
                    self.singleOutputFileURL = URL(fileURLWithPath: outPath)
                    self.singleSuggestedName = resp.suggested_name ?? URL(fileURLWithPath: outPath).lastPathComponent
                    self.singleWidth = resp.width ?? self.singleWidth
                    self.singleHeight = resp.height ?? self.singleHeight
                    self.singleElapsed = resp.elapsed ?? 0
                    self.singleFileSize = resp.file_size_bytes ?? 0
                    self.singleCornerRGB = resp.corner_rgb ?? []
                    self.singleIsPNG = resp.is_png ?? (settings.outputFormat == .png)
                } else {
                    self.singleError = resp.error ?? "处理失败"
                }
            } catch {
                self.singleError = "请求引擎失败：\(error.localizedDescription)"
            }
            self.isProcessingSingle = false
        }
    }

    func exportSingleResult() {
        guard let sourceFile = singleOutputFileURL else { return }
        do {
            if let savedName = try StudioFileHelper.saveResultFile(source: sourceFile, suggestedName: singleSuggestedName) {
                showToast("已保存原图尺寸成片：\(savedName)")
            }
        } catch {
            singleError = "保存失败：\(error.localizedDescription)"
        }
    }

    func pickSingleFile() {
        if let url = StudioFileHelper.pickSingleImage() {
            loadSingleInput(url: url)
        }
    }

    func setBatchInputFolder(_ path: String) {
        let cleaned = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        // 换了原图文件夹就必须重新选择输出文件夹，避免误写入上一批的目录
        if batchInputDir != cleaned {
            batchOutputDir = ""
        }
        batchInputDir = cleaned
        batchError = ""
        Task.detached(priority: .utility) {
            let count = StudioFileHelper.countImages(in: cleaned)
            await MainActor.run {
                if self.batchInputDir == cleaned {
                    self.batchInputImageCount = count
                }
            }
        }
    }

    func setBatchOutputFolder(_ path: String) {
        let cleaned = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        batchOutputDir = cleaned
        batchError = ""
    }

    func pickFolder(title: String, initialPath: String) -> String? {
        StudioFileHelper.pickFolder(title: title, initialPath: initialPath)
    }

    func startBatch(settings: MattingSettings) {
        batchError = ""
        let client = api
        let payload: [String: Any] = [
            "input_dir": batchInputDir,
            "output_dir": batchOutputDir,
            "max_side": settings.maxSide,
            "edge_shrink": settings.edgeShrink,
            "contrast_boost": settings.contrastBoost,
            "fur_boost": settings.furBoost,
            "decontaminate": settings.decontaminate,
            "edge_sharpen": settings.edgeSharpen,
            "keep_sku_note": settings.keepSkuNote,
            "overwrite": settings.overwriteExisting,
            "output_format": settings.outputFormat.rawValue
        ]

        Task {
            do {
                let resp = try await client.startBatch(payload: payload)
                if resp.ok {
                    if let n = resp.conflicts, n > 0 {
                        if resp.overwrite == true {
                            showToast("将覆盖 \(n) 个同名文件")
                        } else {
                            showToast("\(n) 个同名文件将自动加后缀保存")
                        }
                    }
                    startBatchPolling()
                } else {
                    self.batchError = resp.error ?? "无法启动批量任务"
                }
            } catch {
                self.batchError = "无法连接引擎：\(error.localizedDescription)"
            }
        }
    }

    func stopBatch() {
        let client = api
        Task {
            await client.stopBatch()
            showToast("已发送停止指令，当前图片完成后将立即停止")
        }
    }

    /// 批次结束后，只重跑失败的图片。沿用本轮参数，覆盖开关取当前设置。
    func retryFailed(settings: MattingSettings) {
        guard !batchStatus.running else { return }
        batchError = ""
        let client = api
        let payload: [String: Any] = ["overwrite": settings.overwriteExisting]

        Task {
            do {
                let resp = try await client.retryBatch(payload: payload)
                if resp.ok {
                    showToast("正在重试 \(resp.total ?? 0) 张失败图片")
                    startBatchPolling()
                } else {
                    self.batchError = resp.error ?? "无法重试"
                }
            } catch {
                self.batchError = "无法连接引擎：\(error.localizedDescription)"
            }
        }
    }

    func revealOutputFolder() {
        let target = batchOutputDir.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else { return }
        let url = URL(fileURLWithPath: target)
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.open(url)
        } else {
            showToast("输出文件夹尚未创建")
        }
    }

    private func startBatchPolling() {
        batchPollTask?.cancel()
        let client = api
        batchPollTask = Task {
            while !Task.isCancelled {
                if let st = try? await client.fetchBatchStatus() {
                    self.batchStatus = st
                    if !st.running { return }
                }
                try? await Task.sleep(nanoseconds: 400_000_000)
            }
        }
    }
}
