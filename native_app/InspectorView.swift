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

                section("推理分辨率", help: resolutionSectionHelp) {
                    VStack(alignment: .leading, spacing: 8) {
                        segmentPicker
                        Text(resolutionHint)
                            .font(.system(size: 11))
                            .foregroundStyle(palette.subtleText)
                    }
                }

                section("边缘与细节", help: "调整抠图边缘的精细程度。鼠标悬停在各项标题上可查看具体用法。") {
                    VStack(spacing: 16) {
                        slider(
                            title: "边缘微收",
                            value: $settings.edgeShrink,
                            range: 0...3,
                            step: 0.5,
                            format: { String(format: "%.1f", $0) },
                            help: """
                            向内收窄抠图边缘，去掉主体外圈残留的细灰线或白边。

                            · 默认 0.0（不收）
                            · 外圈有明显灰边时调到 0.5–1.5
                            · 调过大会吃掉衣服本身的边缘，让衣服显小
                            """
                        )
                        slider(
                            title: "毛绒蓬松度",
                            value: $settings.furBoost,
                            range: 0.70...1.20,
                            step: 0.05,
                            format: { String(format: "%.2f", $0) },
                            help: """
                            控制毛绒、羽绒、蕾丝等蓬松材质的边缘保留程度。

                            · 1.00 为标准
                            · 毛绒边缘偏细、发虚时调到 0.85–0.90
                            · 调低于 0.80 边缘会变硬，毛绒感消失
                            """
                        )
                        slider(
                            title: "白墙防吞色",
                            value: $settings.contrastBoost,
                            range: 0...4,
                            step: 0.5,
                            format: { String(format: "%.1f", $0) },
                            help: """
                            白色衣服挂在白墙前拍摄时，模型容易把衣服和背景混为一体。

                            · 默认 0.0（关闭）
                            · 出现衣服缺块、被"吃掉"时调到 1.0–2.0
                            · 仅在白底白墙场景需要，其他场景保持 0
                            """
                        )
                    }
                }

                section("智能后处理", help: "模型推理完成后的自动修正开关。鼠标悬停在各项标题上可查看具体用法。") {
                    VStack(spacing: 10) {
                        toggle(
                            "极速色彩去污",
                            $settings.decontaminate,
                            help: """
                            剥离毛绒缝隙、边缘半透明区透出的原背景灰黄底色。

                            · 建议保持开启
                            · 关闭后边缘容易残留拍摄现场的杂色
                            """
                        )
                        toggle(
                            "保留墙面货号纸",
                            $settings.keepSkuNote,
                            help: """
                            背景墙上贴的手写货号纸，默认会被当作背景抠掉。

                            · 开启后会自动识别并保留黄纸、白纸黑字的货号纸
                            · 纸贴在衣服上时不会被误判为背景
                            · 墙上没有货号纸时开不开都一样
                            """
                        )
                        toggle(
                            "边缘引导滤波",
                            $settings.edgeSharpen,
                            help: """
                            用原图灰度信息细化抠图边缘，让轮廓更贴合实物。

                            · 浅色衣服配白墙时建议关闭，容易把背景纹理误认成边缘
                            · 深色衣服或背景对比明显时开启可获得更锐利的轮廓
                            """
                        )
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

                        toggle(
                            "覆盖同名成片",
                            $settings.overwriteExisting,
                            help: """
                            批量导出时，输出文件夹里已存在同名成片该如何处理。

                            · 关闭（默认）：自动加 -1、-2 后缀保存，原有成片不会被改动
                            · 开启：直接替换同名成片，无法撤销
                            """
                        )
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
        help: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(palette.subtleText)
                .tracking(0.3)
                .help(help ?? "")
            content()
        }
        .padding(.vertical, 16)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
        }
    }

    /// 分辨率标题悬停说明：解释数字究竟代表什么。
    private var resolutionSectionHelp: String {
        """
        数字是"推理时缩放到的长边像素数"，不是输出尺寸。

        原图会先缩小到该长边再做模型推理，推理完成后再放大回原始分辨率输出。
        数值越大边缘越精细，但耗时与显存占用也随之增加。

        成片始终是原图完整分辨率，不受此处设置影响。
        """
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
        format: (Double) -> String,
        help: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.primaryText)
                    .help(help)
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

    // MARK: - 开关

    private func toggle(_ title: String, _ isOn: Binding<Bool>, help: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(palette.primaryText)
                .help(help)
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
