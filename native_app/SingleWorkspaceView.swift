import SwiftUI
import UniformTypeIdentifiers

struct SingleWorkspaceView: View {
    @ObservedObject var engine: StudioEngine
    let settings: MattingSettings
    let palette: ThemePalette

    @State private var viewMode: CanvasViewMode = .split
    @State private var splitRatio: CGFloat = 0.5
    @State private var zoomScale: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero
    @State private var lastPanOffset: CGSize = .zero
    @State private var isDropTargeted: Bool = false

    var body: some View {
        ZStack {
            palette.canvasBg.ignoresSafeArea()

            if let original = engine.singleOriginalImage {
                VStack(spacing: 0) {
                    // 画布顶部轻量状态条
                    canvasTopBar
                        .padding(.horizontal, 18)
                        .padding(.top, 12)
                        .padding(.bottom, 8)

                    // 主预览画布（支持前后对比滑杆、缩放、棋盘格透明底）
                    GeometryReader { geo in
                        ZStack {
                            canvasContent(original: original, in: geo.size)
                                .scaleEffect(zoomScale)
                                .offset(panOffset)
                                .gesture(panGesture)

                            if engine.isProcessingSingle {
                                processingOverlay
                            }
                        }
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                    }
                    .padding(.horizontal, 18)

                    // 底部悬浮控制条
                    bottomActionBar
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)
                }
            } else {
                emptyDropZone
                    .padding(28)
            }

            if !engine.singleError.isEmpty {
                VStack {
                    Spacer()
                    errorBanner(engine.singleError)
                        .padding(.bottom, 76)
                }
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleFileDrop(providers: providers)
        }
    }

    private var emptyDropZone: some View {
        // 整个画布就是投放区：拖入时整区高亮，不画虚线框
        ZStack {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(palette.accentSoft)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(palette.accent, lineWidth: 2)
                    )
                    .padding(20)
                    .transition(.opacity)
            }

            VStack(spacing: 0) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(palette.sidebarBg)
                        .frame(width: 72, height: 72)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(palette.border, lineWidth: 1)
                        )
                    Image(systemName: isDropTargeted ? "arrow.down" : "photo")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(isDropTargeted ? palette.accent : palette.primaryText.opacity(0.8))
                }

                Text(isDropTargeted ? "松开即可导入" : "拖入服装原图")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                    .padding(.top, 18)

                Text("或点击此处选择文件")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.subtleText)
                    .padding(.top, 6)

                HStack(spacing: 6) {
                    ForEach(["JPG", "PNG", "TIFF", "WEBP"], id: \.self) { fmt in
                        Text(fmt)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(palette.subtleText)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(palette.sidebarBg)
                            )
                    }
                }
                .padding(.top, 22)

                Text("全程本地处理 · 图片不上传")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.subtleText.opacity(0.8))
                    .padding(.top, 14)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            engine.pickSingleFile()
        }
        .animation(.easeInOut(duration: 0.16), value: isDropTargeted)
    }

    private var canvasTopBar: some View {
        HStack(spacing: Space.m) {
            if let url = engine.singleInputURL {
                HStack(spacing: Space.s) {
                    Image(systemName: "doc.richtext")
                        .font(.system(size: TypeScale.caption))
                        .foregroundStyle(palette.subtleText)
                    // 文件名限宽，超长中间省略，完整名称悬停可见
                    Text(url.lastPathComponent)
                        .font(.system(size: TypeScale.caption, weight: .medium))
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: 300, alignment: .leading)
                        .help(url.lastPathComponent)
                    if engine.singleWidth > 0 && engine.singleHeight > 0 {
                        Text("\(engine.singleWidth) × \(engine.singleHeight)")
                            .font(.system(size: TypeScale.caption, design: .rounded))
                            .monospacedDigit()
                            .padding(.horizontal, Space.s)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(palette.elevatedBg))
                            .foregroundStyle(palette.subtleText)
                    }
                }
            }

            Spacer()

            // 视图模式切换（仅有成片时显示对比切换）
            if engine.singleResultImage != nil {
                HStack(spacing: 2) {
                    ForEach(CanvasViewMode.allCases) { mode in
                        Button {
                            viewMode = mode
                        } label: {
                            Text(mode.rawValue)
                                .font(.system(size: TypeScale.caption, weight: viewMode == mode ? .semibold : .regular))
                                .padding(.horizontal, Space.m)
                                .frame(height: ControlSize.iconHit)
                                .background(
                                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                                        .fill(viewMode == mode ? palette.cardBg : Color.clear)
                                )
                                .foregroundStyle(viewMode == mode ? palette.primaryText : palette.subtleText)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .fill(palette.elevatedBg)
                )
            }

            // 缩放控制
            HStack(spacing: Space.xs) {
                Button {
                    zoomScale = max(0.5, zoomScale - 0.25)
                    if zoomScale <= 1.0 { panOffset = .zero; lastPanOffset = .zero }
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: TypeScale.caption, weight: .medium))
                        .frame(width: ControlSize.iconHit, height: ControlSize.iconHit)
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(.easeOut(duration: Motion.fast)) {
                        zoomScale = 1.0
                        panOffset = .zero
                        lastPanOffset = .zero
                    }
                } label: {
                    Text(zoomLabel)
                        .font(.system(size: TypeScale.caption, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .frame(minWidth: 44)
                        .frame(height: ControlSize.iconHit)
                }
                .buttonStyle(.plain)
                .help("适合窗口 · 按实际像素 100% 显示原图细节")

                Button {
                    zoomScale = min(4.0, zoomScale + 0.25)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: TypeScale.caption, weight: .medium))
                        .frame(width: ControlSize.iconHit, height: ControlSize.iconHit)
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(palette.primaryText)
            .padding(.horizontal, Space.xs)
            .background(
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .fill(palette.elevatedBg)
            )
        }
    }

    /// 明确区分"适合窗口"与"实际像素 100%"，避免把适配后的比例误认为原始像素比例。
    private var zoomLabel: String {
        let pct = Int(round(zoomScale * 100))
        return pct == 100 ? "适合窗口" : "\(pct)%"
    }

    @ViewBuilder
    private func canvasContent(original: NSImage, in containerSize: CGSize) -> some View {
        let fitted = aspectFitSize(imageSize: original.size, container: containerSize)

        ZStack {
            // 透明底 PNG 时绘制细腻棋盘格
            if engine.singleResultImage != nil && engine.singleIsPNG && viewMode != .original {
                CheckerboardPattern(isDark: palette.isDark)
                    .frame(width: fitted.width, height: fitted.height)
            }

            if let result = engine.singleResultImage {
                switch viewMode {
                case .original:
                    Image(nsImage: original)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: fitted.width, height: fitted.height)

                case .result:
                    Image(nsImage: result)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: fitted.width, height: fitted.height)

                case .split:
                    ZStack(alignment: .leading) {
                        // 右侧：成片
                        Image(nsImage: result)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: fitted.width, height: fitted.height)

                        // 左侧：原图（按 splitRatio 裁切）
                        Image(nsImage: original)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: fitted.width, height: fitted.height)
                            .mask(
                                HStack(spacing: 0) {
                                    Rectangle()
                                        .frame(width: max(0, fitted.width * splitRatio))
                                    Spacer(minLength: 0)
                                }
                            )

                        // 分割线与抓手
                        let lineX = fitted.width * splitRatio
                        Rectangle()
                            .fill(Color.white.opacity(0.92))
                            .frame(width: 1.5, height: fitted.height)
                            .shadow(color: .black.opacity(0.35), radius: 2)
                            .offset(x: lineX - 0.75)

                        ZStack {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 28, height: 28)
                                .shadow(color: .black.opacity(0.28), radius: 4, y: 1)
                            Image(systemName: "chevron.left.chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color.black.opacity(0.75))
                        }
                        .offset(x: lineX - 14)

                        // 角落小标签
                        VStack {
                            HStack {
                                badgePill("原图")
                                Spacer()
                                badgePill(engine.singleIsPNG ? "透明 PNG" : "纯白 255")
                            }
                            .padding(10)
                            Spacer()
                        }
                    }
                    .frame(width: fitted.width, height: fitted.height)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let ratio = value.location.x / max(1, fitted.width)
                                splitRatio = min(max(ratio, 0.02), 0.98)
                            }
                    )
                }
            } else {
                Image(nsImage: original)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: fitted.width, height: fitted.height)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
        .shadow(color: .black.opacity(palette.isDark ? 0.35 : 0.08), radius: 14, y: 4)
    }

    private var processingOverlay: some View {
        VStack(spacing: Space.m) {
            ProgressView()
                .controlSize(.regular)
            // 不显示伪造百分比：没有真实进度数据
            Text("正在高精度精修…")
                .font(.system(size: TypeScale.body, weight: .medium))
                .foregroundStyle(palette.primaryText)
            if engine.singleWidth * engine.singleHeight > 20_000_000 {
                Text("大图处理中，请稍候")
                    .font(.system(size: TypeScale.caption, weight: .regular))
                    .foregroundStyle(palette.subtleText)
            }
        }
        .padding(.horizontal, Space.xl)
        .padding(.vertical, Space.l)
        .background(
            RoundedRectangle(cornerRadius: Radius.overlay, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.overlay, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
        )
    }

    private var bottomActionBar: some View {
        HStack(spacing: 12) {
            // 次要操作：无背景纯文字，不与主按钮争视觉重量
            Button {
                engine.pickSingleFile()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "photo")
                        .font(.system(size: 12))
                    Text("更换原图")
                        .font(.system(size: 13))
                }
                .foregroundStyle(palette.subtleText)
                .frame(height: 32)
                .padding(.horizontal, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // 结果指标：辅助信息，用极轻的字
            if engine.singleElapsed > 0 {
                HStack(spacing: 14) {
                    metricChip(icon: "clock", text: String(format: "%.2fs", engine.singleElapsed))
                    if engine.singleFileSize > 0 {
                        metricChip(icon: "internaldrive", text: formatBytes(engine.singleFileSize))
                    }
                    if engine.singleCornerRGB.count >= 3 {
                        let txt = engine.singleIsPNG && engine.singleCornerRGB.count >= 4
                            ? "Alpha \(engine.singleCornerRGB[3])"
                            : "白底 \(engine.singleCornerRGB[0])·\(engine.singleCornerRGB[1])·\(engine.singleCornerRGB[2])"
                        metricChip(icon: "checkmark.seal.fill", text: txt, state: .success)
                    }
                }
                .padding(.leading, 6)
            }

            Spacer()

            if engine.singleOutputFileURL != nil {
                // 已出结果：保存成片是唯一实心主按钮
                ghostButton(title: "重新精修", icon: "arrow.clockwise") {
                    engine.processSingle(settings: settings)
                }
                solidButton(title: "保存成片", icon: "arrow.down") {
                    engine.exportSingleResult()
                }
            } else {
                solidButton(
                    title: engine.isProcessingSingle ? "正在精修…" : "开始精修",
                    icon: "sparkles",
                    enabled: engine.engineStatus == "ready" && !engine.isProcessingSingle
                ) {
                    engine.processSingle(settings: settings)
                }
                .disabled(engine.engineStatus != "ready" || engine.isProcessingSingle)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(palette.cardBg)
                .shadow(color: Color.black.opacity(palette.isDark ? 0.30 : 0.08), radius: 8, y: 2)
        )
    }

    /// 实心主按钮：每个阶段最多一个。
    private func solidButton(
        title: String,
        icon: String,
        enabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(height: 36)
            .padding(.horizontal, 18)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(enabled ? palette.accent : palette.accent.opacity(0.35))
            )
        }
        .buttonStyle(.plain)
    }

    /// 幽灵次按钮：无背景，悬停时轻微着色。
    private func ghostButton(
        title: String,
        icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                Text(title)
                    .font(.system(size: 13))
            }
            .foregroundStyle(palette.primaryText)
            .frame(height: 32)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(palette.elevatedBg)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func badgePill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: TypeScale.badge, weight: .medium))
            .padding(.horizontal, Space.s)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.black.opacity(0.55)))
            .foregroundStyle(Color.white)
    }

    /// 指标状态：成功状态用图标 + 语义色，不单靠颜色区分。
    private enum MetricState {
        case normal
        case success
    }

    private func metricChip(icon: String, text: String, state: MetricState = .normal) -> some View {
        HStack(spacing: Space.xs) {
            Image(systemName: icon)
                .font(.system(size: TypeScale.caption))
            Text(text)
                .font(.system(size: TypeScale.caption, weight: .medium, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(state == .success ? palette.success : palette.subtleText)
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: Space.s) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(palette.warning)
            Text(text)
                .font(.system(size: TypeScale.body, weight: .regular))
                .foregroundStyle(palette.primaryText)
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
        .background(
            RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                .fill(palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .stroke(palette.warning.opacity(0.45), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.2), radius: 8)
        )
    }

    private var panGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard zoomScale > 1.0 else { return }
                panOffset = CGSize(
                    width: lastPanOffset.width + value.translation.width,
                    height: lastPanOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                guard zoomScale > 1.0 else { return }
                lastPanOffset = panOffset
            }
    }

    private func aspectFitSize(imageSize: CGSize, container: CGSize) -> CGSize {
        guard imageSize.width > 0, imageSize.height > 0, container.width > 0, container.height > 0 else {
            return container
        }
        let maxW = max(100, container.width - 12)
        let maxH = max(100, container.height - 12)
        let ratio = min(maxW / imageSize.width, maxH / imageSize.height)
        return CGSize(width: imageSize.width * ratio, height: imageSize.height * ratio)
    }

    private func formatBytes(_ bytes: Int) -> String {
        let mb = Double(bytes) / (1024.0 * 1024.0)
        if mb >= 1.0 {
            return String(format: "%.1f MB", mb)
        }
        return String(format: "%.0f KB", Double(bytes) / 1024.0)
    }

    private func handleFileDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.canLoadObject(ofClass: URL.self) }) else {
            return false
        }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            DispatchQueue.main.async {
                engine.loadSingleInput(url: url)
            }
        }
        return true
    }
}

struct CheckerboardPattern: View {
    let isDark: Bool
    var body: some View {
        Canvas { context, size in
            let tile: CGFloat = 12
            let c1 = isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08)
            let c2 = isDark ? Color.white.opacity(0.05) : Color.white
            let cols = Int(ceil(size.width / tile))
            let rows = Int(ceil(size.height / tile))
            for r in 0..<rows {
                for c in 0..<cols {
                    let rect = CGRect(x: CGFloat(c) * tile, y: CGFloat(r) * tile, width: tile, height: tile)
                    context.fill(Path(rect), with: .color((r + c).isMultiple(of: 2) ? c1 : c2))
                }
            }
        }
    }
}
