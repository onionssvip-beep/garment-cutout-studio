import AppKit
import Foundation
import UniformTypeIdentifiers

enum StudioFileHelper {
    static let validExts: Set<String> = ["jpg", "jpeg", "png", "webp", "tif", "tiff", "bmp"]

    static func readPixelDimensions(from url: URL) -> (width: Int, height: Int)? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int,
              let h = props[kCGImagePropertyPixelHeight] as? Int else {
            return nil
        }
        let orientation = props[kCGImagePropertyOrientation] as? Int ?? 1
        if [5, 6, 7, 8].contains(orientation) {
            return (h, w)
        }
        return (w, h)
    }

    static func loadDisplayImage(from url: URL, maxPixel: Int) -> NSImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return NSImage(contentsOf: url)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceShouldCacheImmediately: true
        ]
        if let cgImg = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) {
            return NSImage(cgImage: cgImg, size: NSSize(width: cgImg.width, height: cgImg.height))
        }
        return NSImage(contentsOf: url)
    }

    static func countImages(in dir: String) -> Int {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(atPath: dir) else {
            return 0
        }
        return items.filter { name in
            guard !name.hasPrefix(".") else { return false }
            let ext = (name as NSString).pathExtension.lowercased()
            return validExts.contains(ext)
        }.count
    }

    @MainActor
    static func pickSingleImage() -> URL? {
        let panel = NSOpenPanel()
        panel.title = "选择服装原图"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.jpeg, .png, .webP, .tiff, .bmp]
        return panel.runModal() == .OK ? panel.url : nil
    }

    @MainActor
    static func pickFolder(title: String, initialPath: String) -> String? {
        let panel = NSOpenPanel()
        panel.title = title
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true

        if !initialPath.isEmpty {
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: initialPath, isDirectory: &isDir), isDir.boolValue {
                panel.directoryURL = URL(fileURLWithPath: initialPath)
            } else {
                let parent = (initialPath as NSString).deletingLastPathComponent
                if FileManager.default.fileExists(atPath: parent) {
                    panel.directoryURL = URL(fileURLWithPath: parent)
                }
            }
        }
        return panel.runModal() == .OK ? panel.url?.path : nil
    }

    @MainActor
    static func saveResultFile(source: URL, suggestedName: String) throws -> String? {
        let panel = NSSavePanel()
        panel.title = "保存无损成片"
        panel.nameFieldStringValue = suggestedName.isEmpty ? source.lastPathComponent : suggestedName
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false

        guard panel.runModal() == .OK, let dest = panel.url else {
            return nil
        }
        let fm = FileManager.default
        if fm.fileExists(atPath: dest.path) {
            try fm.removeItem(at: dest)
        }
        try fm.copyItem(at: source, to: dest)
        return dest.lastPathComponent
    }
}
