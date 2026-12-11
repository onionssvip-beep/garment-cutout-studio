import SwiftUI

struct InspectorView: View {
    @Binding var settings: MattingSettings
    let palette: ThemePalette
    let isDisabled: Bool

    private let resOptions: [Int] = [1536, 2048, 2304, 2560]

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                // 面板标题：极轻，不与内容争抢
                HStack {
                    Text("精修设置")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.primaryText)
                    Spacer()
                    if isDisabled {
                        HStack(spacing: 4) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 9, weight: .semibold))
                            Text("已锁定")
                                .font(.system(size: 10, weight: .medium))
                        }
                        .foregroundStyle(palette.subtleText)
                        .transition(.opacity)
                    }
                }
                .padding(.bottom, 14)

                section("推理分辨率") {
                    VStack(alignment: .leading, spacing: 8) {
                        segmentPicker
                        Text(resolutionHint)
                            .font(.system(size: 11))
                            .foregroundStyle(palette.subtleText)
                    }
                }

                section("边缘与细节") {
                    VStack(spacing: 16) {
                        slider(
                            title: "边缘微收",
                            value: $settings.edgeShrink,
                            range: 0...3,
                            step: 0.5,
                            format: { String(format: "%.1f", $0) }
                        )
                        slider(
                            title: "毛绒蓬松度",
                            value: $settings.furBoost,
                            range: 0.70...1.20,
                            step: 0.05,
                            format: { String(format: "%.2f", $0) }
                        )
                        slider(
                            title: "白墙防吞色",
                            value: $settings.contrastBoost,
                            range: 0...4,
                            step: 0.5,
                            format: { String(format: "%.1f", $0) }
                        )
                    }
                }

                section("智能后处理") {
                    VStack(spacing: 10) {
                        toggle("极速色彩去污", $settings.decontaminate)
                        toggle("保留墙面货号纸", $settings.keepSkuNote)
                        toggle("边缘引导滤波", $settings.edgeSharpen)
                    }
                }

                section("导出") {
                    VStack(alignment: .leading, spacing: 10) {
                        formatSegment
                        Text(settings.outputFormat.detailLabel)
                            .font(.system(size: 11))
                            .foregroundStyle(palette.subtleText)

                        if settings.overwriteExisting {
                            HStack(spacing: 6) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 10))
                                Text("同名成片将被直接替换，无法撤销")
                                    .font(.system(size: 11))
                            }
                            .foregroundStyle(palette.warning)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(palette.warning.opacity(0.12))
                            )
                            .transition(.opacity)
                        }

                        toggle("覆盖同名成片", $settings.overwriteExisting)
                    }
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        settings.reset()
                    }
                } label: {
                    Text("恢复默认")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.subtleText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                }
                .buttonStyle(.plain)
                .padding(.top, 18)
            }
            .padding(16)
        }
        .background(palette.sidebarBg)
        .animation(.easeInOut(duration: 0.18), value: isDisabled)
    }

    // MARK: - 分组

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(palette.subtleText)
                .tracking(0.3)
            content()
        }
        .padding(.vertical, 16)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
        }
    }

    // MARK: - 分段控件（分辨率）

    private var segmentPicker: some View {
        HStack(spacing: 0) {
            ForEach(resOptions, id: \.self) { size in
                let isSelected = settings.maxSide == size
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        settings.maxSide = size
                    }
                } label: {
                    Text("\(size)")
                        .font(.system(size: 12, weight: isSelected ? .semibold : .regular, design: .rounded))
                        .monospacedDigit()
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .foregroundStyle(isSelected ? palette.primaryText : palette.subtleText)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? palette.elevatedBg : Color.clear)
                                .shadow(
                                    color: isSelected ? Color.black.opacity(palette.isDark ? 0.35 : 0.10) : .clear,
                                    radius: 2, y: 1
                                )
                        )
                        .overlay(alignment: .top) {
                            // 推荐项用极细的顶部标记，不用蓝色胶囊
                            if size == 2048 {
                                RoundedRectangle(cornerRadius: 1, style: .continuous)
                                    .fill(isSelected ? palette.accent : palette.subtleText.opacity(0.35))
                                    .frame(width: 12, height: 2)
                                    .offset(y: -3)
                            }
                        }
                }
                .buttonStyle(.plain)
                .disabled(isDisabled)
                .help(resolutionTooltip(size))
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(palette.trackBg)
        )
    }

    private var resolutionHint: String {
        switch settings.maxSide {
        case 1536: return "快速 · 适合大批量"
        case 2048: return "推荐 · 精度与速度均衡"
        case 2304: return "精细 · 适合毛绒与蕾丝"
        case 2560: return "极致 · 最高边缘细节，耗时最长"
        default: return ""
        }
    }

    private func resolutionTooltip(_ size: Int) -> String {
        switch size {
        case 1536: return "长边 1536 · 快速"
        case 2048: return "长边 2048 · 推荐"
        case 2304: return "长边 2304 · 精细"
        case 2560: return "长边 2560 · 极致"
        default: return ""
        }
    }

    // MARK: - 格式分段

    private var formatSegment: some View {
        HStack(spacing: 0) {
            ForEach(OutputFormat.allCases) { fmt in
                let isSelected = settings.outputFormat == fmt
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        settings.outputFormat = fmt
                    }
                } label: {
                    Text(fmt.shortLabel)
                        .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .foregroundStyle(isSelected ? palette.primaryText : palette.subtleText)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? palette.elevatedBg : Color.clear)
                                .shadow(
                                    color: isSelected ? Color.black.opacity(palette.isDark ? 0.35 : 0.10) : .clear,
                                    radius: 2, y: 1
                                )
                        )
                }
                .buttonStyle(.plain)
                .disabled(isDisabled)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(palette.trackBg)
        )
    }

    // MARK: - 滑杆

    private func slider(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        format: (Double) -> String
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                Text(format(value.wrappedValue))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.primaryText)
            }
            // 自绘加粗滑杆：轨道有填充、把手有描边
            GeometryReader { geo in
                let progress = (value.wrappedValue - range.lowerBound) / (range.upperBound - range.lowerBound)
                let knobSize: CGFloat = 14
                let usable = max(1, geo.size.width - knobSize)
                let knobX = usable * progress

                ZStack(alignment: .leading) {
                    // 轨道底色：用 border 而非 trackBg，保证深色主题下依然可辨
                    Capsule()
                        .fill(palette.border)
                        .frame(height: 5)
                    Capsule()
                        .fill(palette.primaryText.opacity(0.7))
                        .frame(width: knobX + knobSize / 2, height: 5)
                    Circle()
                        .fill(palette.cardBg)
                        .frame(width: knobSize, height: knobSize)
                        .overlay(Circle().stroke(palette.primaryText.opacity(0.25), lineWidth: 1))
                        .shadow(color: Color.black.opacity(palette.isDark ? 0.45 : 0.18), radius: 2, y: 1)
                        .offset(x: knobX)
                }
                .frame(height: knobSize)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { g in
                            guard !isDisabled else { return }
                            let ratio = min(max((g.location.x - knobSize / 2) / usable, 0), 1)
                            let raw = range.lowerBound + ratio * (range.upperBound - range.lowerBound)
                            let snapped = (raw / step).rounded() * step
                            value.wrappedValue = min(max(snapped, range.lowerBound), range.upperBound)
                        }
                )
            }
            .frame(height: 14)
        }
    }

    // MARK: - 开关（副标题默认不显示，减少文字噪声）

    private func toggle(_ title: String, _ isOn: Binding<Bool>) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(palette.primaryText)
            Spacer()
            // 自绘开关：关闭态用中性灰，开启态用文字色而非蓝色，避免到处是蓝
            ZStack(alignment: isOn.wrappedValue ? .trailing : .leading) {
                Capsule()
                    .fill(isOn.wrappedValue ? palette.primaryText.opacity(0.85) : palette.trackBg)
                    .frame(width: 28, height: 16)
                Circle()
                    .fill(palette.cardBg)
                    .frame(width: 12, height: 12)
                    .shadow(color: Color.black.opacity(0.25), radius: 1, y: 0.5)
                    .padding(.horizontal, 2)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                guard !isDisabled else { return }
                withAnimation(.easeInOut(duration: 0.16)) {
                    isOn.wrappedValue.toggle()
                }
            }
            .opacity(isDisabled ? 0.45 : 1)
        }
        .frame(height: 22)
    }
}
