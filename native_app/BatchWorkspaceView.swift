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
            VStack(alignment: .leading, spacing: Space.l) {
                // 1 输入 → 2 输出
                HStack(spacing: Space.m) {
                    folderCard(
                        step: "01",
                        title: "原图文件夹",
                        subtitle: engine.batchInputDir.isEmpty
                            ? "拖入文件夹，或点击选择原图目录"
                            : "已就绪",
                        badge: engine.batchInputDir.isEmpty ? nil : "\(engine.batchInputImageCount) 张",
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
                        step: "02",
                        title: "输出文件夹",
                        subtitle: engine.batchOutputDir.isEmpty
                            ? "选择成片保存位置"
                            : (settings.overwriteExisting ? "同名将被覆盖" : "同名自动加后缀"),
                        badge: nil,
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

                // 3 执行
                controlBar

                if !engine.batchError.isEmpty {
                    errorBanner(engine.batchError)
                }

                // 4 进度
                progressCard

                // 5 记录
                if !engine.batchStatus.items.isEmpty {
                    logListCard
                }
            }
            .padding(Space.xl)
        }
        .background(palette.canvasBg)
    }

    private var canStartBatch: Bool {
        engine.engineStatus == "ready"
            && !engine.batchStatus.running
            && !engine.batchInputDir.isEmpty
            && !engine.batchOutputDir.isEmpty
    }

    // MARK: - 3 执行

    private var controlBar: some View {
        HStack(spacing: Space.m) {
            Button {
                engine.startBatch(settings: settings)
            } label: {
                Label(engine.batchStatus.running ? "批量精修运行中…" : "开始批量精修", systemImage: "play.fill")
                    .font(.system(size: TypeScale.body, weight: .semibold))
                    .frame(height: ControlSize.primary)
                    .padding(.horizontal, Space.l)
                    .background(
                        RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                            .fill(canStartBatch ? palette.accent : palette.accent.opacity(0.38))
                    )
                    .foregroundStyle(Color.white)
            }
            .buttonStyle(.plain)
            .disabled(!canStartBatch)

            // 停止按钮与开始按钮保持间距，避免误触
            if engine.batchStatus.running {
                Button {
                    engine.stopBatch()
                } label: {
                    Label("停止任务", systemImage: "stop.fill")
                        .font(.system(size: TypeScale.body, weight: .semibold))
                        .frame(height: ControlSize.secondary)
                        .padding(.horizontal, Space.l)
                        .background(
                            RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                                .fill(palette.danger)
                        )
                        .foregroundStyle(Color.white)
                }
                .buttonStyle(.plain)
                .padding(.leading, Space.xs)
            }

            Spacer()

            Button {
                engine.revealOutputFolder()
            } label: {
                Label("在访达中打开输出目录", systemImage: "folder")
                    .font(.system(size: TypeScale.caption, weight: .medium))
                    .frame(height: ControlSize.secondary)
                    .padding(.horizontal, Space.m)
                    .background(
                        RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                            .fill(palette.cardBg)
                            .overlay(
                                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                                    .stroke(palette.border, lineWidth: 1)
                            )
                    )
                    .foregroundStyle(palette.primaryText)
            }
            .buttonStyle(.plain)
            .disabled(engine.batchOutputDir.isEmpty)
        }
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: Space.s) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: TypeScale.body))
                .foregroundStyle(palette.warning)
            Text(text)
                .font(.system(size: TypeScale.body, weight: .regular))
                .foregroundStyle(palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                .fill(palette.warning.opacity(0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .stroke(palette.warning.opacity(0.32), lineWidth: 1)
                )
        )
    }

    // MARK: - 1/2 文件夹卡片

    private func folderCard(
        step: String,
        title: String,
        subtitle: String,
        badge: String?,
        path: String,
        icon: String,
        isTargeted: Binding<Bool>,
        onPick: @escaping () -> Void,
        onDropFolder: @escaping (String) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.s) {
                Text(step)
                    .font(.system(size: TypeScale.caption, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.accent)
                Image(systemName: icon)
                    .font(.system(size: TypeScale.cardTitle, weight: .medium))
                    .foregroundStyle(palette.accent)
                Text(title)
                    .font(.system(size: TypeScale.cardTitle, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                if let badge {
                    Text(badge)
                        .font(.system(size: TypeScale.badge, weight: .medium))
                        .padding(.horizontal, Space.s)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(palette.accentSoft))
                        .foregroundStyle(palette.accent)
                }
                Spacer()
                Button("选择") {
                    onPick()
                }
                .buttonStyle(.plain)
                .font(.system(size: TypeScale.caption, weight: .medium))
                .frame(height: ControlSize.iconHit)
                .padding(.horizontal, Space.m)
                .background(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .fill(palette.elevatedBg)
                )
                .foregroundStyle(palette.primaryText)
            }

            // 路径：等宽字体，最多两行，中间省略
            Text(path.isEmpty ? "未选择文件夹" : path)
                .font(.system(size: TypeScale.caption, design: .monospaced))
                .foregroundStyle(path.isEmpty ? palette.subtleText : palette.primaryText)
                .lineLimit(2)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                .padding(.horizontal, Space.m)
                .padding(.vertical, Space.s)
                .background(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .fill(palette.elevatedBg)
                )
                .help(path.isEmpty ? "" : path)

            Text(subtitle)
                .font(.system(size: TypeScale.caption, weight: .regular))
                .foregroundStyle(palette.subtleText)
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(isTargeted.wrappedValue ? palette.accentSoft : palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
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

    // MARK: - 4 进度

    private var progressCard: some View {
        let st = engine.batchStatus
        let ratio = st.total > 0 ? Double(st.done) / Double(st.total) : 0.0

        return VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                Text("任务进度")
                    .font(.system(size: TypeScale.cardTitle, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                if st.total > 0 {
                    // 优先展示"已完成 / 总数"与百分比
                    Text("\(st.done) / \(st.total) 张")
                        .font(.system(size: TypeScale.body, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.primaryText)
                    Text("\(Int(round(ratio * 100)))%")
                        .font(.system(size: TypeScale.body, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.accent)
                } else {
                    Text("等待开始")
                        .font(.system(size: TypeScale.caption, weight: .regular))
                        .foregroundStyle(palette.subtleText)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.elevatedBg)
                    Capsule()
                        .fill(st.stopped ? palette.warning : palette.accent)
                        .frame(width: max(0, geo.size.width * ratio))
                        .animation(.easeOut(duration: Motion.normal), value: ratio)
                }
            }
            .frame(height: 8)

            if st.running && !st.current_file.isEmpty {
                HStack(spacing: Space.s) {
                    ProgressView().controlSize(.mini)
                    Text("正在精修：\(st.current_file)")
                        .font(.system(size: TypeScale.caption, weight: .regular))
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            } else if !st.summary.isEmpty {
                HStack(spacing: Space.s) {
                    Image(systemName: st.stopped ? "pause.circle.fill" : (st.failed > 0 ? "exclamationmark.circle.fill" : "checkmark.circle.fill"))
                        .font(.system(size: TypeScale.body))
                        .foregroundStyle(st.stopped ? palette.warning : (st.failed > 0 ? palette.warning : palette.success))
                    Text(st.summary)
                        .font(.system(size: TypeScale.body, weight: .medium))
                        .foregroundStyle(palette.primaryText)
                }
            } else {
                Text("选择原图文件夹与输出文件夹后，点击「开始批量精修」")
                    .font(.system(size: TypeScale.caption, weight: .regular))
                    .foregroundStyle(palette.subtleText)
            }

            // 批次完成后三项汇总：成功、失败、重名加后缀
            if !st.running && st.total > 0 && !st.summary.isEmpty {
                summaryRow(st)
            }

            // 次要指标：空间不足时换行，不压缩主操作
            HStack(spacing: Space.l) {
                if st.elapsed > 0 {
                    secondaryMetric("已耗时", String(format: "%.1fs", st.elapsed))
                }
                if st.avg_sec > 0 {
                    secondaryMetric("均速", String(format: "%.1fs/张", st.avg_sec))
                }
                if st.running && st.eta_sec > 0 {
                    secondaryMetric("预计剩余", String(format: "%.0fs", st.eta_sec))
                }
                Spacer()
                // 失败重试：结果后的明确动作
                if !st.running, let failedFiles = st.failed_files, !failedFiles.isEmpty {
                    retryButton(count: failedFiles.count)
                }
            }
        }
        .padding(Space.l)
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
    }

    private func summaryRow(_ st: BatchStatus) -> some View {
        HStack(spacing: Space.s) {
            summaryChip(icon: "checkmark.circle.fill", label: "成功", value: "\(st.success)", color: palette.success)
            summaryChip(icon: "xmark.circle.fill", label: "失败", value: "\(st.failed)", color: st.failed > 0 ? palette.danger : palette.subtleText)
            summaryChip(icon: "doc.on.doc.fill", label: "重名加后缀", value: "\(st.renamed ?? 0)", color: palette.subtleText)
        }
    }

    private func summaryChip(icon: String, label: String, value: String, color: Color) -> some View {
        HStack(spacing: Space.xs) {
            Image(systemName: icon)
                .font(.system(size: TypeScale.caption))
                .foregroundStyle(color)
            Text(label)
                .font(.system(size: TypeScale.caption, weight: .regular))
                .foregroundStyle(palette.subtleText)
            Text(value)
                .font(.system(size: TypeScale.caption, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(palette.primaryText)
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .background(
            RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                .fill(palette.elevatedBg)
        )
    }

    private func secondaryMetric(_ label: String, _ value: String) -> some View {
        HStack(spacing: Space.xs) {
            Text(label)
                .font(.system(size: TypeScale.caption, weight: .regular))
                .foregroundStyle(palette.subtleText)
            Text(value)
                .font(.system(size: TypeScale.caption, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(palette.primaryText)
        }
    }

    private func retryButton(count: Int) -> some View {
        Button {
            engine.retryFailed(settings: settings)
        } label: {
            Label("重试失败的 \(count) 张", systemImage: "arrow.clockwise")
                .font(.system(size: TypeScale.caption, weight: .medium))
                .frame(height: ControlSize.secondary)
                .padding(.horizontal, Space.m)
                .background(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .fill(palette.danger.opacity(0.12))
                        .overlay(
                            RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                                .stroke(palette.danger.opacity(0.35), lineWidth: 1)
                        )
                )
                .foregroundStyle(palette.danger)
        }
        .buttonStyle(.plain)
        .help("只重跑失败的图片，已成功的不会重复处理")
    }

    // MARK: - 5 记录（规则表格）

    private var logListCard: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                Text("导出记录")
                    .font(.system(size: TypeScale.cardTitle, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                Text("最近 \(engine.batchStatus.items.count) 条")
                    .font(.system(size: TypeScale.caption, weight: .regular))
                    .foregroundStyle(palette.subtleText)
            }

            // 表头
            HStack(spacing: Space.m) {
                Text("文件名")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("状态")
                    .frame(width: 72, alignment: .leading)
                Text("实际输出名")
                    .frame(width: 180, alignment: .leading)
                Text("耗时")
                    .frame(width: 64, alignment: .trailing)
            }
            .font(.system(size: TypeScale.caption, weight: .medium))
            .foregroundStyle(palette.subtleText)

            Divider().overlay(palette.border)

            LazyVStack(spacing: 0) {
                ForEach(engine.batchStatus.items) { item in
                    logRow(item)
                    if item.id != engine.batchStatus.items.last?.id {
                        Divider().overlay(palette.border.opacity(0.5))
                    }
                }
            }
        }
        .padding(Space.l)
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
    }

    private func logRow(_ item: BatchItem) -> some View {
        HStack(spacing: Space.m) {
            // 文件名：主文字，中间省略，悬停看全名
            Text(item.name)
                .font(.system(size: TypeScale.caption, weight: .regular))
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(item.name)

            // 状态：图标 + 文字，不单靠颜色
            HStack(spacing: Space.xs) {
                Image(systemName: item.status == "ok" ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: TypeScale.caption))
                Text(item.status == "ok" ? "成功" : "失败")
                    .font(.system(size: TypeScale.caption, weight: .regular))
            }
            .foregroundStyle(item.status == "ok" ? palette.success : palette.danger)
            .frame(width: 72, alignment: .leading)

            // 实际输出名：仅在重命名时突出
            Group {
                if item.renamed == true, let saved = item.saved_name, !saved.isEmpty {
                    Text(saved)
                        .foregroundStyle(palette.accent)
                        .help("已重命名保存为 \(saved)")
                } else if !item.error.isEmpty {
                    Text(item.error)
                        .foregroundStyle(palette.danger)
                        .help(item.error)
                } else {
                    Text("—")
                        .foregroundStyle(palette.subtleText)
                }
            }
            .font(.system(size: TypeScale.caption, weight: .regular))
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(width: 180, alignment: .leading)

            // 耗时：等宽数字，右对齐
            Text(String(format: "%.2fs", item.elapsed))
                .font(.system(size: TypeScale.caption, weight: .regular, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(palette.subtleText)
                .frame(width: 64, alignment: .trailing)
        }
        .frame(height: 34)
    }
}
