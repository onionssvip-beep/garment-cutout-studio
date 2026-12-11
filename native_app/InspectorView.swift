import SwiftUI

struct InspectorView: View {
    @Binding var settings: MattingSettings
    let palette: ThemePalette
    let isDisabled: Bool

    private let resOptions: [Int] = [1536, 2048, 2304, 2560]

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                // 面板标题
                Text("精修设置")
                    .font(.system(size: TypeScale.panelTitle, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                    .padding(.bottom, Space.s)

                groupBlock(title: "推理分辨率", subtitle: settings.resolutionHint) {
                    resolutionGrid
                }

                groupDivider

                groupBlock(title: "边缘与细节", subtitle: nil) {
                    VStack(spacing: Space.l) {
                        sliderRow(
                            title: "边缘微收去灰边",
                            valueText: String(format: "%.1f px", settings.edgeShrink),
                            hint: "外圈有细灰线时调 0.5–1.5",
                            value: $settings.edgeShrink,
                            range: 0.0...3.0,
                            step: 0.5
                        )
                        sliderRow(
                            title: "毛绒边缘蓬松度",
                            valueText: String(format: "%.2f", settings.furBoost),
                            hint: "默认 1.00，毛绒偏细调 0.85–0.90",
                            value: $settings.furBoost,
                            range: 0.70...1.20,
                            step: 0.05
                        )
                        sliderRow(
                            title: "白衣白墙防吞色",
                            valueText: String(format: "%.1f", settings.contrastBoost),
                            hint: "默认 0.0，白衣融进白墙时调 1.0–2.0",
                            value: $settings.contrastBoost,
                            range: 0.0...4.0,
                            step: 0.5
                        )
                    }
                }

                groupDivider

                groupBlock(title: "智能后处理", subtitle: nil) {
                    VStack(spacing: Space.m) {
                        toggleRow(
                            title: "极速色彩去污",
                            subtitle: "剥离毛绒缝隙透出的灰黄底色",
                            isOn: $settings.decontaminate
                        )
                        toggleRow(
                            title: "保留墙面货号纸",
                            subtitle: "兼容黄纸/白纸黑字，不伤衣服边缘",
                            isOn: $settings.keepSkuNote
                        )
                        toggleRow(
                            title: "灰度边缘引导滤波",
                            subtitle: "浅色衣配白墙建议保持关闭",
                            isOn: $settings.edgeSharpen
                        )
                    }
                }

                groupDivider

                groupBlock(title: "导出格式", subtitle: settings.outputFormat.detailLabel) {
                    VStack(spacing: Space.m) {
                        formatPicker
                        // 仅在开启覆盖时提示风险，默认不显示红色
                        if settings.overwriteExisting {
                            overwriteWarning
                        }
                        toggleRow(
                            title: "覆盖同名成片",
                            subtitle: settings.overwriteExisting
                                ? "已开启：同名文件将被直接替换"
                                : "默认关闭：同名文件自动加 -1、-2 后缀",
                            isOn: $settings.overwriteExisting
                        )
                    }
                }

                // 低强调恢复按钮，不与主操作竞争
                Button {
                    withAnimation(.easeInOut(duration: Motion.fast)) {
                        settings.reset()
                    }
                } label: {
                    HStack(spacing: Space.xs) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: TypeScale.caption, weight: .regular))
                        Text("恢复推荐默认参数")
                            .font(.system(size: TypeScale.caption, weight: .regular))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: ControlSize.secondary)
                    .background(
                        RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                            .fill(palette.elevatedBg)
                    )
                    .foregroundStyle(palette.subtleText)
                }
                .buttonStyle(.plain)
                .padding(.top, Space.xl)
            }
            .padding(Space.l)
        }
        .background(palette.sidebarBg)
        .overlay(alignment: .top) {
            // 处理中提示：只锁定控件，标题与说明保持原始对比度
            if isDisabled {
                HStack(spacing: Space.s) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: TypeScale.caption, weight: .medium))
                    Text("处理中，参数已锁定")
                        .font(.system(size: TypeScale.caption, weight: .medium))
                }
                .padding(.horizontal, Space.m)
                .padding(.vertical, Space.s)
                .background(
                    Capsule()
                        .fill(palette.accentSoft)
                        .overlay(Capsule().stroke(palette.accent.opacity(0.35), lineWidth: 1))
                )
                .foregroundStyle(palette.accent)
                .padding(.top, Space.s)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: Motion.normal), value: isDisabled)
    }

    // MARK: - 分组容器

    private func groupBlock<Content: View>(
        title: String,
        subtitle: String?,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title)
                    .font(.system(size: TypeScale.cardTitle, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: TypeScale.caption, weight: .regular))
                        .foregroundStyle(palette.subtleText)
                }
            }
            content()
        }
        .padding(.vertical, Space.l)
    }

    private var groupDivider: some View {
        Rectangle()
            .fill(palette.border)
            .frame(height: 1)
    }

    // MARK: - 分辨率 2×2

    private var resolutionGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: Space.s), GridItem(.flexible(), spacing: Space.s)],
            spacing: Space.s
        ) {
            ForEach(resOptions, id: \.self) { size in
                let isSelected = settings.maxSide == size
                Button {
                    settings.maxSide = size
                } label: {
                    VStack(spacing: 2) {
                        HStack(spacing: Space.xs) {
                            Text("\(size)")
                                .font(.system(size: TypeScale.body, weight: isSelected ? .semibold : .regular, design: .rounded))
                                .monospacedDigit()
                            if size == 2048 {
                                Text("推荐")
                                    .font(.system(size: TypeScale.badge, weight: .medium))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(
                                        Capsule().fill(isSelected ? Color.white.opacity(0.22) : palette.accentSoft)
                                    )
                                    .foregroundStyle(isSelected ? Color.white : palette.accent)
                            }
                        }
                        Text(resolutionLabel(size))
                            .font(.system(size: TypeScale.caption, weight: .regular))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: ControlSize.primary + 10)
                    .background(
                        RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                            .fill(isSelected ? palette.accent : palette.elevatedBg)
                            .overlay(
                                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                                    .stroke(isSelected ? palette.accent : palette.border, lineWidth: 1)
                            )
                    )
                    .foregroundStyle(isSelected ? Color.white : palette.primaryText)
                }
                .buttonStyle(.plain)
                .disabled(isDisabled)
            }
        }
    }

    private func resolutionLabel(_ size: Int) -> String {
        switch size {
        case 1536: return "快速"
        case 2048: return "均衡"
        case 2304: return "精细"
        case 2560: return "极致"
        default: return ""
        }
    }

    // MARK: - 导出格式

    private var formatPicker: some View {
        HStack(spacing: Space.s) {
            ForEach(OutputFormat.allCases) { fmt in
                let isSelected = settings.outputFormat == fmt
                Button {
                    settings.outputFormat = fmt
                } label: {
                    Text(fmt.shortLabel)
                        .font(.system(size: TypeScale.body, weight: isSelected ? .semibold : .regular))
                        .frame(maxWidth: .infinity)
                        .frame(height: ControlSize.secondary)
                        .background(
                            RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                                .fill(isSelected ? palette.accent : palette.elevatedBg)
                                .overlay(
                                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                                        .stroke(isSelected ? palette.accent : palette.border, lineWidth: 1)
                                )
                        )
                        .foregroundStyle(isSelected ? Color.white : palette.primaryText)
                }
                .buttonStyle(.plain)
                .disabled(isDisabled)
            }
        }
    }

    private var overwriteWarning: some View {
        HStack(alignment: .top, spacing: Space.s) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: TypeScale.caption, weight: .medium))
                .foregroundStyle(palette.warning)
            Text("覆盖会直接替换输出文件夹中已有的同名成片，且无法撤销。")
                .font(.system(size: TypeScale.caption, weight: .regular))
                .foregroundStyle(palette.warning)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                .fill(palette.warning.opacity(0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .stroke(palette.warning.opacity(0.30), lineWidth: 1)
                )
        )
    }

    // MARK: - 行组件

    private func sliderRow(
        title: String,
        valueText: String,
        hint: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack {
                Text(title)
                    .font(.system(size: TypeScale.body, weight: .regular))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                // 数值用主文字色，主色只留给滑杆与选中项
                Text(valueText)
                    .font(.system(size: TypeScale.body, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.primaryText)
            }
            Slider(value: value, in: range, step: step)
                .controlSize(.small)
                .tint(palette.accent)
                .disabled(isDisabled)
            Text(hint)
                .font(.system(size: TypeScale.caption, weight: .regular))
                .foregroundStyle(palette.subtleText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func toggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: TypeScale.body, weight: .regular))
                    .foregroundStyle(palette.primaryText)
                Text(subtitle)
                    .font(.system(size: TypeScale.caption, weight: .regular))
                    .foregroundStyle(palette.subtleText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(palette.accent)
                .disabled(isDisabled)
        }
    }
}
