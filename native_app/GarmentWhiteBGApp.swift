import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    var onTerminate: (() -> Void)?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        onTerminate?()
    }
}

@main
struct GarmentWhiteBGApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var engine = StudioEngine()
    @AppStorage("studioTheme") private var themeRaw: String = StudioTheme.system.rawValue

    private var selectedTheme: StudioTheme {
        StudioTheme(rawValue: themeRaw) ?? .system
    }

    var body: some Scene {
        WindowGroup {
            MainStudioView(engine: engine, themeRaw: $themeRaw)
                .preferredColorScheme(selectedTheme.preferredColorScheme)
                .frame(minWidth: 1020, minHeight: 680)
                .onAppear {
                    appDelegate.onTerminate = { [weak engine] in
                        Task { @MainActor in
                            engine?.shutdownEngine()
                        }
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1220, height: 780)
    }
}

struct MainStudioView: View {
    @ObservedObject var engine: StudioEngine
    @Binding var themeRaw: String
    @Environment(\.colorScheme) private var systemColorScheme

    @State private var mode: WorkspaceMode = .single
    @State private var settings = MattingSettings()

    private var theme: StudioTheme {
        StudioTheme(rawValue: themeRaw) ?? .system
    }

    private var palette: ThemePalette {
        theme.palette(for: systemColorScheme)
    }

    var body: some View {
        VStack(spacing: 0) {
            topHeaderBar
            Divider().overlay(palette.border)

            HStack(spacing: 0) {
                Group {
                    switch mode {
                    case .single:
                        SingleWorkspaceView(engine: engine, settings: settings, palette: palette)
                    case .batch:
                        BatchWorkspaceView(engine: engine, settings: settings, palette: palette)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider().overlay(palette.border)

                InspectorView(
                    settings: $settings,
                    palette: palette,
                    isDisabled: engine.isProcessingSingle || engine.batchStatus.running
                )
                .frame(width: 296)
            }
        }
        .background(palette.windowBg)
        .overlay(alignment: .top) {
            if !engine.toastMessage.isEmpty {
                HStack(spacing: Space.s) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: TypeScale.body))
                        .foregroundStyle(palette.accent)
                    Text(engine.toastMessage)
                        .font(.system(size: TypeScale.body, weight: .medium))
                        .foregroundStyle(palette.primaryText)
                }
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.m)
                .background(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .fill(palette.cardBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                                .stroke(palette.border, lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
                )
                .padding(.top, 58)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: Motion.normal), value: engine.toastMessage)
    }

    private var topHeaderBar: some View {
        HStack(spacing: Space.l) {
            // 为 macOS 交通灯按钮留出优雅空间
            Spacer().frame(width: 68)

            HStack(spacing: Space.s) {
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .fill(palette.accent)
                    .frame(width: 22, height: 22)
                    .overlay(
                        Image(systemName: "sparkles")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
                    )
                Text("白底精修台")
                    .font(.system(size: TypeScale.cardTitle, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
            }

            Spacer()

            // 中央模式切换胶囊
            HStack(spacing: 2) {
                ForEach(WorkspaceMode.allCases) { m in
                    Button {
                        withAnimation(.easeInOut(duration: Motion.fast)) {
                            mode = m
                        }
                    } label: {
                        HStack(spacing: Space.xs) {
                            Image(systemName: m == .single ? "photo.on.rectangle" : "square.stack.3d.up")
                                .font(.system(size: TypeScale.caption, weight: .medium))
                            Text(m.rawValue)
                                .font(.system(size: TypeScale.caption, weight: mode == m ? .semibold : .regular))
                        }
                        .padding(.horizontal, Space.l)
                        .frame(height: ControlSize.secondary)
                        .background(
                            RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                                .fill(mode == m ? palette.cardBg : Color.clear)
                        )
                        .foregroundStyle(mode == m ? palette.primaryText : palette.subtleText)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(
                RoundedRectangle(cornerRadius: Radius.control + 2, style: .continuous)
                    .fill(palette.elevatedBg)
            )

            Spacer()

            // 引擎状态胶囊
            engineStatusPill

            // 外观配色菜单：降低视觉权重
            Menu {
                ForEach(StudioTheme.allCases) { option in
                    Button {
                        themeRaw = option.rawValue
                    } label: {
                        HStack {
                            Text(option.displayName)
                            if theme == option {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: Space.xs) {
                    Circle()
                        .fill(theme.swatchColor)
                        .frame(width: 9, height: 9)
                        .overlay(Circle().stroke(palette.border, lineWidth: 1))
                    Image(systemName: "paintpalette")
                        .font(.system(size: TypeScale.caption, weight: .regular))
                        .foregroundStyle(palette.subtleText)
                }
                .frame(width: ControlSize.iconHit, height: ControlSize.iconHit)
                .background(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .fill(palette.elevatedBg.opacity(0.85))
                )
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("外观配色：\(theme.displayName)")
        }
        .padding(.horizontal, Space.l)
        .frame(height: 50)
        .background(palette.windowBg)
    }

    private var engineStatusPill: some View {
        HStack(spacing: Space.s) {
            if engine.engineStatus == "ready" {
                Circle()
                    .fill(palette.success)
                    .frame(width: 7, height: 7)
                // 先表达状态，再表达技术信息；技术细节放悬停说明
                Text("已就绪 · \(engine.deviceName) 加速")
                    .font(.system(size: TypeScale.caption, weight: .medium))
                    .foregroundStyle(palette.subtleText)
                    .help("本地推理引擎已就绪，设备：\(engine.deviceName)，模型加载耗时 \(String(format: "%.1f", engine.loadTime))s")
            } else if engine.engineStatus == "error" {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: TypeScale.caption))
                    .foregroundStyle(palette.danger)
                Text("引擎异常")
                    .font(.system(size: TypeScale.caption, weight: .medium))
                    .foregroundStyle(palette.danger)
                    .help(engine.engineError)
            } else {
                ProgressView()
                    .controlSize(.mini)
                Text("加载模型中…")
                    .font(.system(size: TypeScale.caption, weight: .medium))
                    .foregroundStyle(palette.subtleText)
            }
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .background(
            Capsule()
                .fill(palette.elevatedBg.opacity(0.85))
        )
    }
}
