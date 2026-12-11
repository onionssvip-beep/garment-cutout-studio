import SwiftUI

struct InspectorView: View {
    @Binding var settings: MattingSettings
    let palette: ThemePalette
    let isDisabled: Bool

    private let resOptions: [Int] = [1536, 2048, 2304, 2560]

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                // 推理精度卡片
                inspectorCard(title: "推理分辨率", subtitle: settings.resolutionHint) {
                    HStack(spacing: 6) {
                        ForEach(resOptions, id: \.self) { size in
                            Button {
                                settings.maxSide = size
                            } label: {
                                Text("\(size)")
                                    .font(.system(size: 12, weight: settings.maxSide == size ? .semibold : .medium, design: .rounded))
                                    .monospacedDigit()
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(settings.maxSide == size ? palette.accent : palette.elevatedBg)
                                    )
                                    .foregroundStyle(settings.maxSide == size ? Color.white : palette.primaryText)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // 边缘精修卡片
                inspectorCard(title: "边缘与细节精修", subtitle: nil) {
                    VStack(spacing: 14) {
                        sliderRow(
                            title: "边缘微收去灰边",
                            valueText: String(format: "%.1f px", settings.edgeShrink),
                            hint: "外圈有细灰线时调 0.5–1.5",
                            value: $settings.edgeShrink,
                            range: 0.0...3.0,
                            step: 0.5
                        )

                        Divider().overlay(palette.border)

                        sliderRow(
                            title: "毛绒边缘蓬松度",
                            valueText: String(format: "%.2f", settings.furBoost),
                            hint: "默认 1.00，毛绒偏细调 0.85–0.90",
                            value: $settings.furBoost,
                            range: 0.70...1.20,
                            step: 0.05
                        )

                        Divider().overlay(palette.border)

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

                // 智能开关卡片
                inspectorCard(title: "智能后处理", subtitle: nil) {
                    VStack(spacing: 11) {
                        toggleRow(
                            title: "极速色彩去污",
                            subtitle: "剥离毛绒缝隙透出的灰黄底色",
                            isOn: $settings.decontaminate
                        )
                        Divider().overlay(palette.border)
                        toggleRow(
                            title: "保留墙面货号纸",
                            subtitle: "兼容黄纸/白纸黑字，不伤衣服边缘",
                            isOn: $settings.keepSkuNote
                        )
                        Divider().overlay(palette.border)
                        toggleRow(
                            title: "灰度边缘引导滤波",
                            subtitle: "浅色衣配白墙建议保持关闭",
                            isOn: $settings.edgeSharpen
                        )
                    }
                }

                // 导出格式卡片
                inspectorCard(title: "导出格式", subtitle: settings.outputFormat.detailLabel) {
                    VStack(spacing: 11) {
                        HStack(spacing: 6) {
                            ForEach(OutputFormat.allCases) { fmt in
                                Button {
                                    settings.outputFormat = fmt
                                } label: {
                                    Text(fmt.shortLabel)
                                        .font(.system(size: 12, weight: settings.outputFormat == fmt ? .semibold : .medium))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(settings.outputFormat == fmt ? palette.accent : palette.elevatedBg)
                                        )
                                        .foregroundStyle(settings.outputFormat == fmt ? Color.white : palette.primaryText)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Divider().overlay(palette.border)

                        toggleRow(
                            title: "覆盖同名成片",
                            subtitle: settings.overwriteExisting
                                ? "已开启：同名文件将被直接替换"
                                : "默认关闭：同名文件自动加 -1、-2 后缀",
                            isOn: $settings.overwriteExisting
                        )
                    }
                }

                // 恢复默认按钮
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        settings.reset()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 11, weight: .medium))
                        Text("恢复推荐默认参数")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(palette.cardBg)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(palette.border, lineWidth: 1)
                            )
                    )
                    .foregroundStyle(palette.subtleText)
                }
                .buttonStyle(.plain)
            }
            .padding(16)
        }
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.65 : 1.0)
        .background(palette.sidebarBg)
    }

    private func inspectorCard<Content: View>(
        title: String,
        subtitle: String?,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(palette.subtleText)
                }
            }
            content()
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
    }

    private func sliderRow(
        title: String,
        valueText: String,
        hint: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                Text(valueText)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.accent)
            }
            Slider(value: value, in: range, step: step)
                .controlSize(.small)
                .tint(palette.accent)
            Text(hint)
                .font(.system(size: 10.5))
                .foregroundStyle(palette.subtleText)
        }
    }

    private func toggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.primaryText)
                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.subtleText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(palette.accent)
        }
    }
}
