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
    let isDark: Bool

    static let light = ThemePalette(
        windowBg: Color(red: 0.965, green: 0.967, blue: 0.975),
        canvasBg: Color(red: 0.935, green: 0.938, blue: 0.948),
        sidebarBg: Color(red: 0.985, green: 0.986, blue: 0.992),
        cardBg: Color.white,
        elevatedBg: Color(red: 0.945, green: 0.948, blue: 0.958),
        border: Color.black.opacity(0.08),
        subtleText: Color.black.opacity(0.52),
        primaryText: Color.black.opacity(0.88),
        accent: Color(red: 0.13, green: 0.48, blue: 0.96),
        isDark: false
    )

    static let neutralGray = ThemePalette(
        windowBg: Color(red: 0.20, green: 0.205, blue: 0.215),
        canvasBg: Color(red: 0.165, green: 0.17, blue: 0.18),
        sidebarBg: Color(red: 0.225, green: 0.23, blue: 0.242),
        cardBg: Color(red: 0.265, green: 0.27, blue: 0.285),
        elevatedBg: Color(red: 0.30, green: 0.306, blue: 0.322),
        border: Color.white.opacity(0.09),
        subtleText: Color.white.opacity(0.58),
        primaryText: Color.white.opacity(0.92),
        accent: Color(red: 0.28, green: 0.62, blue: 1.0),
        isDark: true
    )

    static let dark = ThemePalette(
        windowBg: Color(red: 0.085, green: 0.088, blue: 0.098),
        canvasBg: Color(red: 0.055, green: 0.058, blue: 0.068),
        sidebarBg: Color(red: 0.105, green: 0.108, blue: 0.12),
        cardBg: Color(red: 0.14, green: 0.144, blue: 0.16),
        elevatedBg: Color(red: 0.18, green: 0.185, blue: 0.205),
        border: Color.white.opacity(0.09),
        subtleText: Color.white.opacity(0.55),
        primaryText: Color.white.opacity(0.93),
        accent: Color(red: 0.26, green: 0.60, blue: 1.0),
        isDark: true
    )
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
        case .jpg: return "严格 RGB(255,255,255) · 最高画质无抽样"
        case .png: return "完整 RGBA 透明通道 · 原始分辨率无损"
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
