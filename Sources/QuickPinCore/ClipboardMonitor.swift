import AppKit
import UniformTypeIdentifiers

public final class ClipboardMonitor {
    public private(set) var latestImage: NSImage?
    public private(set) var latestImageUpdatedAt: Date?

    private let pasteboard: NSPasteboard
    private let pollInterval: TimeInterval
    private var lastChangeCount: Int
    private var timer: Timer?

    public var onImageUpdated: ((NSImage) -> Void)?

    public init(pasteboard: NSPasteboard = .general, pollInterval: TimeInterval = 0.4) {
        self.pasteboard = pasteboard
        self.pollInterval = pollInterval
        self.lastChangeCount = pasteboard.changeCount - 1
    }

    deinit {
        stop()
    }

    public func start() {
        _ = checkPasteboard(force: true)
        stop()
        let timer = Timer(timeInterval: pollInterval, repeats: true) { [weak self] _ in
            _ = self?.checkPasteboard(force: false)
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// 立刻检查剪贴板（保证在轮询间隔内刚截完图也能零延迟读到），
    /// 若当前剪贴板不是图片，则返回缓存的最近一张图片。
    @discardableResult
    public func refreshAndGetLatestImage() -> NSImage? {
        _ = checkPasteboard(force: false)
        return latestImage
    }

    @discardableResult
    public func checkPasteboard(force: Bool = false) -> Bool {
        let currentCount = pasteboard.changeCount
        guard force || currentCount != lastChangeCount else {
            return false
        }
        lastChangeCount = currentCount

        if let image = Self.extractImage(from: pasteboard) {
            latestImage = image
            latestImageUpdatedAt = Date()
            onImageUpdated?(image)
            return true
        }
        return false
    }

    /// 从剪贴板提取真实图片：
    /// 1. 优先读取直接写入的图像二进制数据（PNG / TIFF / JPEG / HEIC / WebP 等，覆盖系统截图、微信截图、网页复制图片）
    /// 2. 兜底读取 Finder 复制的图片文件 URL（避免误把普通文件图标当图片）
    public static func extractImage(from pasteboard: NSPasteboard) -> NSImage? {
        guard let items = pasteboard.pasteboardItems, !items.isEmpty else {
            return nil
        }

        // 1. 优先直接读取剪贴板中的图像数据（按清晰度优先 PNG，再尝试其他图像 UTType）
        let preferredTypes: [NSPasteboard.PasteboardType] = [
            .png,
            .tiff,
            NSPasteboard.PasteboardType(UTType.jpeg.identifier),
            NSPasteboard.PasteboardType(UTType.heic.identifier),
            NSPasteboard.PasteboardType(UTType.webP.identifier),
            NSPasteboard.PasteboardType(UTType.gif.identifier),
            NSPasteboard.PasteboardType(UTType.bmp.identifier)
        ]

        for item in items {
            for type in preferredTypes {
                if let data = item.data(forType: type), let image = decodeImage(from: data) {
                    return image
                }
            }

            // 兼容其他符合 public.image 的自定义/系统 UTType
            for type in item.types {
                if let utType = UTType(type.rawValue),
                   utType.conforms(to: .image),
                   let data = item.data(forType: type),
                   let image = decodeImage(from: data) {
                    return image
                }
            }
        }

        // 2. 兜底：检查是否复制了本地图片文件（如 Finder 中 Cmd+C 复制的截图文件）
        let readOptions: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true
        ]
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: readOptions) as? [URL] {
            for url in urls {
                if isImageFileURL(url), let image = NSImage(contentsOf: url), isValidImage(image) {
                    return image
                }
            }
        }

        return nil
    }

    private static func decodeImage(from data: Data) -> NSImage? {
        guard !data.isEmpty, let image = NSImage(data: data), isValidImage(image) else {
            return nil
        }
        return image
    }

    private static func isValidImage(_ image: NSImage) -> Bool {
        image.size.width > 0 && image.size.height > 0
    }

    private static func isImageFileURL(_ url: URL) -> Bool {
        let ext = url.pathExtension
        guard !ext.isEmpty, let utType = UTType(filenameExtension: ext) else {
            return false
        }
        return utType.conforms(to: .image)
    }
}
