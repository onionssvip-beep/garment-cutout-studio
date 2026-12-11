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

/// 配色体系：靠明度差建立纵深，而非靠描边。
/// 层级（由深到浅）：canvas 画布 < window 窗口 < sidebar 面板 < control 控件
/// 蓝色是稀缺强调色，只用于主操作与当前选中项。
struct ThemePalette {
    let windowBg: Color
    let canvasBg: Color
    let sidebarBg: Color
    let cardBg: Color
    let elevatedBg: Color
    let border: Color
    let hairline: Color
    let subtleText: Color
    let primaryText: Color
    let accent: Color
    let accentHover: Color
    let accentSoft: Color
    let success: Color
    let danger: Color
    let warning: Color
    let trackBg: Color
    let isDark: Bool

    // 浅色：画布最暗（图片区退后），控件最亮
    static let light = ThemePalette(
        windowBg: Color(hex: 0xFAFAFB),
        canvasBg: Color(hex: 0xE3E6EA),
        sidebarBg: Color(hex: 0xF4F5F7),
        cardBg: Color(hex: 0xFFFFFF),
        elevatedBg: Color(hex: 0xFFFFFF),
        border: Color(hex: 0xDDE1E6),
        hairline: Color(hex: 0x000000, opacity: 0.06),
        subtleText: Color(hex: 0x6B7280),
        primaryText: Color(hex: 0x111827),
        accent: Color(hex: 0x2563EB),
        accentHover: Color(hex: 0x1D4ED8),
        accentSoft: Color(hex: 0xEFF6FF),
        success: Color(hex: 0x15803D),
        danger: Color(hex: 0xB91C1C),
        warning: Color(hex: 0xB45309),
        trackBg: Color(hex: 0xD5D9DF),
        isDark: false
    )

    // 中性灰：专业修图环境，图片四周压暗
    static let neutralGray = ThemePalette(
        windowBg: Color(hex: 0x26272B),
        canvasBg: Color(hex: 0x151618),
        sidebarBg: Color(hex: 0x2B2C31),
        cardBg: Color(hex: 0x33353A),
        elevatedBg: Color(hex: 0x3B3D43),
        border: Color(hex: 0x43454C),
        hairline: Color(hex: 0xFFFFFF, opacity: 0.07),
        subtleText: Color(hex: 0x9CA3AF),
        primaryText: Color(hex: 0xF3F4F6),
        accent: Color(hex: 0x3B82F6),
        accentHover: Color(hex: 0x60A5FA),
        accentSoft: Color(hex: 0x1E3A5F),
        success: Color(hex: 0x4ADE80),
        danger: Color(hex: 0xF87171),
        warning: Color(hex: 0xFBBF24),
        trackBg: Color(hex: 0x1C1D20),
        isDark: true
    )

    // 深色：最高对比，纯白边缘检视
    static let dark = ThemePalette(
        windowBg: Color(hex: 0x121316),
        canvasBg: Color(hex: 0x08090A),
        sidebarBg: Color(hex: 0x18191D),
        cardBg: Color(hex: 0x202126),
        elevatedBg: Color(hex: 0x2A2C32),
        border: Color(hex: 0x2E3036),
        hairline: Color(hex: 0xFFFFFF, opacity: 0.06),
        subtleText: Color(hex: 0x9CA3AF),
        primaryText: Color(hex: 0xF9FAFB),
        accent: Color(hex: 0x3B82F6),
        accentHover: Color(hex: 0x60A5FA),
        accentSoft: Color(hex: 0x172554),
        success: Color(hex: 0x4ADE80),
        danger: Color(hex: 0xF87171),
        warning: Color(hex: 0xFBBF24),
        trackBg: Color(hex: 0x0D0E10),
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
