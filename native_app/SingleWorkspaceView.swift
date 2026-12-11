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
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(palette.elevatedBg)
                    .frame(width: 68, height: 68)
                Image(systemName: "photo.badge.plus")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(isDropTargeted ? palette.accent : palette.primaryText.opacity(0.75))
            }

            VStack(spacing: 6) {
                Text("拖入服装原图，或点击选择")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Text("支持 5000 万像素 JPG / PNG / TIFF / WEBP · 全程本地离线无损处理")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.subtleText)
            }

            Button {
                engine.pickSingleFile()
            } label: {
                Text("选择原图")
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(palette.accent)
                    )
                    .foregroundStyle(Color.white)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(palette.cardBg.opacity(palette.isDark ? 0.45 : 0.7))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(
                            isDropTargeted ? palette.accent : palette.border,
                            style: StrokeStyle(lineWidth: isDropTargeted ? 2 : 1.2, dash: [7, 6])
                        )
                )
        )
        .contentShape(Rectangle())
        .onTapGesture {
            engine.pickSingleFile()
        }
    }

    private var canvasTopBar: some View {
        HStack(spacing: 12) {
            if let url = engine.singleInputURL {
                HStack(spacing: 8) {
                    Image(systemName: "doc.richtext")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.subtleText)
                    Text(url.lastPathComponent)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if engine.singleWidth > 0 && engine.singleHeight > 0 {
                        Text("\(engine.singleWidth) × \(engine.singleHeight)")
                            .font(.system(size: 11, design: .rounded))
                            .monospacedDigit()
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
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
                                .font(.system(size: 11.5, weight: viewMode == mode ? .semibold : .regular))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(viewMode == mode ? palette.cardBg : Color.clear)
                                )
                                .foregroundStyle(viewMode == mode ? palette.primaryText : palette.subtleText)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.elevatedBg)
                )
            }

            // 缩放控制
            HStack(spacing: 4) {
                Button {
                    zoomScale = max(0.5, zoomScale - 0.25)
                    if zoomScale <= 1.0 { panOffset = .zero; lastPanOffset = .zero }
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        zoomScale = 1.0
                        panOffset = .zero
                        lastPanOffset = .zero
                    }
                } label: {
                    Text("\(Int(round(zoomScale * 100)))%")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .frame(minWidth: 38)
                }
                .buttonStyle(.plain)

                Button {
                    zoomScale = min(4.0, zoomScale + 0.25)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(palette.primaryText)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(palette.elevatedBg)
            )
        }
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
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
        .shadow(color: .black.opacity(palette.isDark ? 0.35 : 0.08), radius: 14, y: 4)
    }

    private var processingOverlay: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.regular)
            Text("正在高精度精修...")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.primaryText)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
    }

    private var bottomActionBar: some View {
        HStack(spacing: 12) {
            Button {
                engine.pickSingleFile()
            } label: {
                Label("更换原图", systemImage: "photo")
                    .font(.system(size: 12.5, weight: .medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(palette.elevatedBg)
                    )
                    .foregroundStyle(palette.primaryText)
            }
            .buttonStyle(.plain)

            // 结果指标
            if engine.singleElapsed > 0 {
                HStack(spacing: 10) {
                    metricChip(icon: "clock", text: String(format: "%.2fs", engine.singleElapsed))
                    if engine.singleFileSize > 0 {
                        metricChip(icon: "internaldrive", text: formatBytes(engine.singleFileSize))
                    }
                    if engine.singleCornerRGB.count >= 3 {
                        let txt = engine.singleIsPNG && engine.singleCornerRGB.count >= 4
                            ? "Alpha \(engine.singleCornerRGB[3])"
                            : "白底 \(engine.singleCornerRGB[0]),\(engine.singleCornerRGB[1]),\(engine.singleCornerRGB[2])"
                        metricChip(icon: "checkmark.seal.fill", text: txt, accent: true)
                    }
                }
            }

            Spacer()

            if engine.singleOutputFileURL != nil {
                Button {
                    engine.exportSingleResult()
                } label: {
                    Label("保存无损成片", systemImage: "arrow.down.circle.fill")
                        .font(.system(size: 12.5, weight: .semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.elevatedBg)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(palette.border, lineWidth: 1)
                                )
                        )
                        .foregroundStyle(palette.primaryText)
                }
                .buttonStyle(.plain)
            }

            Button {
                engine.processSingle(settings: settings)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 12, weight: .semibold))
                    Text(engine.singleResultImage == nil ? "开始精修" : "重新精修")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(engine.engineStatus == "ready" && !engine.isProcessingSingle ? palette.accent : palette.accent.opacity(0.4))
                )
                .foregroundStyle(Color.white)
            }
            .buttonStyle(.plain)
            .disabled(engine.engineStatus != "ready" || engine.isProcessingSingle)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
    }

    private func badgePill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(Capsule().fill(Color.black.opacity(0.55)))
            .foregroundStyle(Color.white)
    }

    private func metricChip(icon: String, text: String, accent: Bool = false) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10.5))
            Text(text)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(accent ? Color.green : palette.subtleText)
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(palette.primaryText)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            Capsule()
                .fill(palette.cardBg)
                .overlay(Capsule().stroke(Color.orange.opacity(0.45), lineWidth: 1))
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
