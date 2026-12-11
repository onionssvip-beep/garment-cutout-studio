import SwiftUI

enum StudioTheme: String, CaseIterable, Identifiable {
    case system = "system"
    case light = "light"
    case neutralGray = "neutralGray"
    case dark = "dark"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "纯净浅灰"
        case .neutralGray: return "中性灰暗室"
        case .dark: return "深邃暗黑"
        }
    }

    var shortSubtitle: String {
        switch self {
        case .system: return "自动适配 macOS 外观"
        case .light: return "明亮简洁工作室"
        case .neutralGray: return "中性灰修图护眼"
        case .dark: return "高对比纯白边缘检视"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .neutralGray: return .dark
        case .dark: return .dark
        }
    }

    var swatchColor: Color {
        switch self {
        case .system: return Color(nsColor: .controlAccentColor)
        case .light: return Color(red: 0.94, green: 0.94, blue: 0.96)
        case .neutralGray: return Color(red: 0.24, green: 0.24, blue: 0.26)
        case .dark: return Color(red: 0.09, green: 0.09, blue: 0.11)
        }
    }

    func palette(for systemScheme: ColorScheme) -> ThemePalette {
        switch self {
        case .system:
            return systemScheme == .dark ? .dark : .light
        case .light:
            return .light
        case .neutralGray:
            return .neutralGray
        case .dark:
            return .dark
        }
    }
}

// MARK: - 设计令牌（依据《界面美化优化方案》V1.0 第六章）

/// 字号层级：普通正文不低于 12px，主要操作文字 13px。
enum TypeScale {
    static let hero: CGFloat = 20        // 空状态主标题
    static let panelTitle: CGFloat = 16  // 面板 / 页面标题
    static let cardTitle: CGFloat = 14   // 卡片标题
    static let body: CGFloat = 13        // 正文、按钮、参数名称
    static let caption: CGFloat = 12     // 辅助说明、路径、指标
    static let badge: CGFloat = 11       // 图片上的临时角标
}

/// 间距令牌：统一为 4/8/12/16/24/32，不再使用零散数值。
enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

/// 圆角令牌：控件 8 / 卡片 12 / 大浮层 16。
enum Radius {
    static let control: CGFloat = 8
    static let card: CGFloat = 12
    static let overlay: CGFloat = 16
}

/// 控件高度令牌。
enum ControlSize {
    static let primary: CGFloat = 36   // 主按钮
    static let secondary: CGFloat = 32 // 次按钮
    static let iconHit: CGFloat = 28   // 图标按钮点击区域
}

/// 动效时长统一 160–200ms。
enum Motion {
    static let fast: Double = 0.16
    static let normal: Double = 0.18
}

struct ThemePalette {
    let windowBg: Color
    let canvasBg: Color
    let sidebarBg: Color
    let cardBg: Color
    let elevatedBg: Color
    let border: Color
    let subtleText: Color
    let primaryText: Color
    let accent: Color
    let accentHover: Color
    let accentSoft: Color
    let success: Color
    let danger: Color
    let warning: Color
    let isDark: Bool

    static let light = ThemePalette(
        windowBg: Color(hex: 0xF5F6F8),
        canvasBg: Color(hex: 0xECEFF1),
        sidebarBg: Color(hex: 0xF5F6F8),
        cardBg: Color(hex: 0xFFFFFF),
        elevatedBg: Color(hex: 0xF0F2F5),
        border: Color(hex: 0xE2E5E9),
        subtleText: Color(hex: 0x5F6672),
        primaryText: Color(hex: 0x1D2129),
        accent: Color(hex: 0x217AF5),
        accentHover: Color(hex: 0x1A68D1),
        accentSoft: Color(hex: 0xEAF2FF),
        success: Color(hex: 0x16794A),
        danger: Color(hex: 0xB42318),
        warning: Color(hex: 0x92590A),
        isDark: false
    )

    static let neutralGray = ThemePalette(
        windowBg: Color(hex: 0x2A2B2F),
        canvasBg: Color(hex: 0x1E1F22),
        sidebarBg: Color(hex: 0x2A2B2F),
        cardBg: Color(hex: 0x34363B),
        elevatedBg: Color(hex: 0x3E4046),
        border: Color(hex: 0x44464D),
        subtleText: Color(hex: 0xB4B8C2),
        primaryText: Color(hex: 0xF2F3F5),
        accent: Color(hex: 0x4799FF),
        accentHover: Color(hex: 0x68AAFF),
        accentSoft: Color(hex: 0x17365E),
        success: Color(hex: 0x63C994),
        danger: Color(hex: 0xFF8A80),
        warning: Color(hex: 0xF2B84B),
        isDark: true
    )

    static let dark = ThemePalette(
        windowBg: Color(hex: 0x16171B),
        canvasBg: Color(hex: 0x0E0F11),
        sidebarBg: Color(hex: 0x16171B),
        cardBg: Color(hex: 0x222328),
        elevatedBg: Color(hex: 0x2C2E33),
        border: Color(hex: 0x383A40),
        subtleText: Color(hex: 0xB4B8C2),
        primaryText: Color(hex: 0xF2F3F5),
        accent: Color(hex: 0x4799FF),
        accentHover: Color(hex: 0x68AAFF),
        accentSoft: Color(hex: 0x17365E),
        success: Color(hex: 0x63C994),
        danger: Color(hex: 0xFF8A80),
        warning: Color(hex: 0xF2B84B),
        isDark: true
    )
}

extension Color {
    /// 以 0xRRGGBB 形式构造颜色，避免到处写 rgb 小数。
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

enum WorkspaceMode: String, CaseIterable, Identifiable {
    case single = "单张精修"
    case batch = "批量队列"
    var id: String { rawValue }
}

enum CanvasViewMode: String, CaseIterable, Identifiable {
    case split = "前后对比"
    case result = "成片"
    case original = "原图"
    var id: String { rawValue }
}

enum OutputFormat: String, CaseIterable, Identifiable {
    case jpg = "jpg"
    case png = "png"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .jpg: return "JPG 纯白底"
        case .png: return "PNG 透明底"
        }
    }

    var detailLabel: String {
        switch self {
        case .jpg: return "纯白底 RGB(255,255,255)"
        case .png: return "RGBA 透明通道 · 原始分辨率"
        }
    }
}

struct MattingSettings: Equatable {
    var maxSide: Int = 2048
    var edgeShrink: Double = 0.0
    var contrastBoost: Double = 0.0
    var furBoost: Double = 1.0
    var decontaminate: Bool = true
    var edgeSharpen: Bool = false
    var keepSkuNote: Bool = false
    var overwriteExisting: Bool = false
    var outputFormat: OutputFormat = .jpg

    mutating func reset() {
        maxSide = 2048
        edgeShrink = 0.0
        contrastBoost = 0.0
        furBoost = 1.0
        decontaminate = true
        edgeSharpen = false
        keepSkuNote = false
        overwriteExisting = false
        outputFormat = .jpg
    }

    var resolutionHint: String {
        switch maxSide {
        case 1536: return "标准高清 · 速度最快"
        case 2048: return "超高精度 · 推荐均衡"
        case 2304: return "极限精度 · 精细毛绒"
        case 2560: return "超极限 · 最高边缘细节"
        default: return ""
        }
    }
}

struct EngineHealth: Codable {
    let status: String
    let device: String
    let model: String
    let load_time: Double
    let error: String
}

struct SingleProcessResponse: Codable {
    let ok: Bool
    let output_path: String?
    let preview_path: String?
    let suggested_name: String?
    let width: Int?
    let height: Int?
    let elapsed: Double?
    let file_size_bytes: Int?
    let corner_rgb: [Int]?
    let is_png: Bool?
    let error: String?
}

struct BatchStartResponse: Codable {
    let ok: Bool
    let total: Int?
    let conflicts: Int?
    let overwrite: Bool?
    let error: String?
}

struct BatchRetryResponse: Codable {
    let ok: Bool
    let total: Int?
    let error: String?
}

struct BatchItem: Codable, Identifiable {
    let name: String
    let status: String
    let elapsed: Double
    let error: String
    let saved_name: String?
    let renamed: Bool?
    var id: String { "\(name)-\(elapsed)-\(status)" }
}

struct BatchStatus: Codable {
    let running: Bool
    let stopped: Bool
    let done: Int
    let total: Int
    let success: Int
    let failed: Int
    let renamed: Int?
    let current_file: String
    let elapsed: Double
    let avg_sec: Double
    let eta_sec: Double
    let output_dir: String
    let summary: String
    let items: [BatchItem]
    let failed_files: [String]?

    static let idle = BatchStatus(
        running: false, stopped: false, done: 0, total: 0,
        success: 0, failed: 0, renamed: 0, current_file: "", elapsed: 0,
        avg_sec: 0, eta_sec: 0, output_dir: "", summary: "", items: [],
        failed_files: []
    )
}
