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
                Text(engine.toastMessage)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.primaryText)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(palette.cardBg)
                            .overlay(Capsule().stroke(palette.border, lineWidth: 1))
                            .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
                    )
                    .padding(.top, 58)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: engine.toastMessage)
    }

    private var topHeaderBar: some View {
        HStack(spacing: 14) {
            // 为 macOS 交通灯按钮留出优雅空间
            Spacer().frame(width: 68)

            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [palette.accent, palette.accent.opacity(0.72)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 22, height: 22)
                    .overlay(
                        Image(systemName: "sparkles")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                    )
                Text("白底精修台")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
            }

            Spacer()

            // 中央模式切换胶囊
            HStack(spacing: 3) {
                ForEach(WorkspaceMode.allCases) { m in
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            mode = m
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: m == .single ? "photo.on.rectangle" : "square.stack.3d.up")
                                .font(.system(size: 11, weight: .medium))
                            Text(m.rawValue)
                                .font(.system(size: 12.5, weight: mode == m ? .semibold : .medium))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(mode == m ? palette.cardBg : Color.clear)
                                .shadow(color: mode == m ? .black.opacity(palette.isDark ? 0.25 : 0.06) : .clear, radius: 2, y: 1)
                        )
                        .foregroundStyle(mode == m ? palette.primaryText : palette.subtleText)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(palette.elevatedBg)
            )

            Spacer()

            // 引擎状态胶囊
            engineStatusPill

            // 外观配色菜单（用户要求的界面颜色可选设置）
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
                HStack(spacing: 6) {
                    Circle()
                        .fill(theme.swatchColor)
                        .frame(width: 10, height: 10)
                        .overlay(Circle().stroke(palette.border, lineWidth: 1))
                    Text(theme.displayName)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(palette.primaryText)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(palette.subtleText)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5.5)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.cardBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(palette.border, lineWidth: 1)
                        )
                )
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
        .background(palette.windowBg)
    }

    private var engineStatusPill: some View {
        HStack(spacing: 6) {
            if engine.engineStatus == "ready" {
                Circle()
                    .fill(Color.green)
                    .frame(width: 7, height: 7)
                Text("\(engine.deviceName) 就绪")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.subtleText)
            } else if engine.engineStatus == "error" {
                Circle()
                    .fill(Color.red)
                    .frame(width: 7, height: 7)
                Text("引擎异常")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Color.red)
                    .help(engine.engineError)
            } else {
                ProgressView()
                    .controlSize(.mini)
                Text("加载模型中...")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.subtleText)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5.5)
        .background(
            Capsule()
                .fill(palette.elevatedBg.opacity(0.85))
        )
    }
}
