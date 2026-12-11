import SwiftUI
import UniformTypeIdentifiers

struct BatchWorkspaceView: View {
    @ObservedObject var engine: StudioEngine
    let settings: MattingSettings
    let palette: ThemePalette

    @State private var isDropInputTargeted = false
    @State private var isDropOutputTargeted = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                // 文件夹选择卡片组
                HStack(spacing: 14) {
                    folderCard(
                        title: "原图文件夹",
                        subtitle: engine.batchInputDir.isEmpty
                            ? "拖入文件夹，或点击选择原图目录"
                            : "检测到 \(engine.batchInputImageCount) 张图片",
                        path: engine.batchInputDir,
                        icon: "folder.badge.plus",
                        isTargeted: $isDropInputTargeted,
                        onPick: {
                            if let picked = engine.pickFolder(title: "选择原图文件夹", initialPath: engine.batchInputDir) {
                                engine.setBatchInputFolder(picked)
                            }
                        },
                        onDropFolder: { path in
                            engine.setBatchInputFolder(path)
                        }
                    )

                    folderCard(
                        title: "输出文件夹",
                        subtitle: engine.batchOutputDir.isEmpty
                            ? "请手动选择，不会自动填入"
                            : (settings.overwriteExisting
                                ? "保留原始文件名 · 同名将被覆盖"
                                : "保留原始文件名 · 同名自动加后缀"),
                        path: engine.batchOutputDir,
                        icon: "tray.and.arrow.down",
                        isTargeted: $isDropOutputTargeted,
                        onPick: {
                            if let picked = engine.pickFolder(title: "选择输出文件夹", initialPath: engine.batchOutputDir.isEmpty ? engine.batchInputDir : engine.batchOutputDir) {
                                engine.setBatchOutputFolder(picked)
                            }
                        },
                        onDropFolder: { path in
                            engine.setBatchOutputFolder(path)
                        }
                    )
                }

                // 操作控制栏
                HStack(spacing: 10) {
                    Button {
                        engine.startBatch(settings: settings)
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 11))
                            Text(engine.batchStatus.running ? "批量精修运行中..." : "开始批量精修导出")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(canStartBatch ? palette.accent : palette.accent.opacity(0.38))
                        )
                        .foregroundStyle(Color.white)
                    }
                    .buttonStyle(.plain)
                    .disabled(!canStartBatch)

                    if engine.batchStatus.running {
                        Button {
                            engine.stopBatch()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "stop.fill")
                                    .font(.system(size: 10.5))
                                Text("停止任务")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color.red.opacity(0.88))
                            )
                            .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    Button {
                        engine.revealOutputFolder()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "folder")
                                .font(.system(size: 12))
                            Text("在访达中打开输出目录")
                                .font(.system(size: 12.5, weight: .medium))
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.cardBg)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(palette.border, lineWidth: 1)
                                )
                        )
                        .foregroundStyle(palette.primaryText)
                    }
                    .buttonStyle(.plain)
                    .disabled(engine.batchOutputDir.isEmpty)
                }

                if !engine.batchError.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(engine.batchError)
                            .font(.system(size: 12.5))
                            .foregroundStyle(palette.primaryText)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.orange.opacity(0.12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color.orange.opacity(0.35), lineWidth: 1)
                            )
                    )
                }

                // 实时进度卡片
                progressCard

                // 处理记录列表
                if !engine.batchStatus.items.isEmpty {
                    logListCard
                }
            }
            .padding(22)
        }
        .background(palette.canvasBg)
    }

    private var canStartBatch: Bool {
        engine.engineStatus == "ready"
            && !engine.batchStatus.running
            && !engine.batchInputDir.isEmpty
            && !engine.batchOutputDir.isEmpty
    }

    private func folderCard(
        title: String,
        subtitle: String,
        path: String,
        icon: String,
        isTargeted: Binding<Bool>,
        onPick: @escaping () -> Void,
        onDropFolder: @escaping (String) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(palette.accent)
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                Button("选择") {
                    onPick()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(palette.elevatedBg)
                )
                .foregroundStyle(palette.primaryText)
            }

            Text(path.isEmpty ? "尚未选择文件夹" : path)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(path.isEmpty ? palette.subtleText : palette.primaryText)
                .lineLimit(2)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.elevatedBg.opacity(0.7))
                )

            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(palette.subtleText)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(isTargeted.wrappedValue ? palette.accent : palette.border, lineWidth: isTargeted.wrappedValue ? 2 : 1)
                )
        )
        .onDrop(of: [.fileURL], isTargeted: isTargeted) { providers in
            guard let provider = providers.first(where: { $0.canLoadObject(ofClass: URL.self) }) else {
                return false
            }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                var isDir: ObjCBool = false
                let targetPath: String
                if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                    targetPath = url.path
                } else {
                    targetPath = url.deletingLastPathComponent().path
                }
                DispatchQueue.main.async {
                    onDropFolder(targetPath)
                }
            }
            return true
        }
    }

    private var progressCard: some View {
        let st = engine.batchStatus
        let ratio = st.total > 0 ? Double(st.done) / Double(st.total) : 0.0

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("任务进度")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                if st.total > 0 {
                    Text("\(st.done) / \(st.total) 张 (\(Int(round(ratio * 100)))%)")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.accent)
                } else {
                    Text("等待开始")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.subtleText)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(palette.elevatedBg)
                    Capsule()
                        .fill(st.stopped ? Color.orange : palette.accent)
                        .frame(width: max(0, geo.size.width * ratio))
                        .animation(.easeOut(duration: 0.25), value: ratio)
                }
            }
            .frame(height: 8)

            HStack(spacing: 16) {
                if st.running && !st.current_file.isEmpty {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini)
                        Text("正在精修：\(st.current_file)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.primaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                } else if !st.summary.isEmpty {
                    Text(st.summary)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(st.stopped ? Color.orange : Color.green)

                    // 批次结束且存在失败项时，提供一键重试
                    if !st.running, let failedFiles = st.failed_files, !failedFiles.isEmpty {
                        Button {
                            engine.retryFailed(settings: settings)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text("重试失败的 \(failedFiles.count) 张")
                                    .font(.system(size: 11.5, weight: .medium))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Color.red.opacity(0.12))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .stroke(Color.red.opacity(0.35), lineWidth: 1)
                                    )
                            )
                            .foregroundStyle(Color.red)
                        }
                        .buttonStyle(.plain)
                        .help("只重跑失败的图片，已成功的不会重复处理")
                    }
                } else {
                    Text("选择原图文件夹后点击「开始批量精修导出」")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.subtleText)
                }

                Spacer()

                if st.elapsed > 0 {
                    Text(String(format: "已耗时 %.1fs", st.elapsed))
                        .font(.system(size: 11, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.subtleText)
                }
                if st.avg_sec > 0 {
                    Text(String(format: "均速 %.1fs/张", st.avg_sec))
                        .font(.system(size: 11, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.subtleText)
                }
                if st.running && st.eta_sec > 0 {
                    Text(String(format: "预计剩余 %.0fs", st.eta_sec))
                        .font(.system(size: 11, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.subtleText)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
    }

    private var logListCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("导出记录")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                Text("最近 \(engine.batchStatus.items.count) 条")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.subtleText)
            }

            Divider().overlay(palette.border)

            LazyVStack(spacing: 6) {
                ForEach(engine.batchStatus.items) { item in
                    HStack(spacing: 10) {
                        Image(systemName: item.status == "ok" ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(item.status == "ok" ? Color.green : Color.red)
                        Text(item.name)
                            .font(.system(size: 12))
                            .foregroundStyle(palette.primaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if item.renamed == true, let saved = item.saved_name, !saved.isEmpty {
                            Text("→ \(saved)")
                                .font(.system(size: 11))
                                .foregroundStyle(palette.accent)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        if !item.error.isEmpty {
                            Text(item.error)
                                .font(.system(size: 11))
                                .foregroundStyle(.red)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(String(format: "%.2fs", item.elapsed))
                            .font(.system(size: 11, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(palette.subtleText)
                    }
                    .padding(.vertical, 3)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
    }
}
