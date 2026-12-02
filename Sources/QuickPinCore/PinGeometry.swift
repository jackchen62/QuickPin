import AppKit

public enum PinGeometry {
    public static let maxScreenCoverageRatio: CGFloat = 0.75
    public static let minShortSide: CGFloat = 48
    public static let maxLongSide: CGFloat = 6000
    public static let cascadeOffset: CGFloat = 24
    public static let overlapTolerance: CGFloat = 6

    /// 计算贴图初始显示尺寸（pt）：
    /// - 保留原图 1:1 点尺寸（macOS 截图自带 DPI，NSImage.size 已是逻辑点尺寸）
    /// - 超出当前屏幕可见区域 75% 时等比缩小，避免撑爆屏幕
    public static func preferredDisplaySize(for image: NSImage, screenVisibleFrame: NSRect) -> NSSize {
        let rawSize = normalizedPointSize(for: image)
        guard rawSize.width > 0, rawSize.height > 0 else {
            return NSSize(width: 240, height: 180)
        }

        let maxWidth = max(120, screenVisibleFrame.width * maxScreenCoverageRatio)
        let maxHeight = max(120, screenVisibleFrame.height * maxScreenCoverageRatio)

        let widthScale = maxWidth / rawSize.width
        let heightScale = maxHeight / rawSize.height
        let scale = min(1.0, min(widthScale, heightScale))

        return NSSize(
            width: max(24, (rawSize.width * scale).rounded()),
            height: max(24, (rawSize.height * scale).rounded())
        )
    }

    /// 按图片原始宽高比计算最小允许尺寸，保证边框缩小不会变形或缩成一条线
    public static func minimumSize(for aspectSize: NSSize) -> NSSize {
        guard aspectSize.width > 0, aspectSize.height > 0 else {
            return NSSize(width: minShortSide, height: minShortSide)
        }

        let targetShort = min(minShortSide, min(aspectSize.width, aspectSize.height))
        if aspectSize.width <= aspectSize.height {
            let ratio = aspectSize.height / aspectSize.width
            return NSSize(width: targetShort, height: (targetShort * ratio).rounded())
        } else {
            let ratio = aspectSize.width / aspectSize.height
            return NSSize(width: (targetShort * ratio).rounded(), height: targetShort)
        }
    }

    /// 以锚点（通常是当前鼠标位置）为中心定位贴图，夹紧在屏幕可见区域内；
    /// 若与现有贴图完全重叠，自动向右下角错开。
    public static func initialFrame(
        size: NSSize,
        around anchorPoint: NSPoint,
        in visibleFrame: NSRect,
        existingFrames: [NSRect]
    ) -> NSRect {
        var origin = NSPoint(
            x: (anchorPoint.x - size.width / 2).rounded(),
            y: (anchorPoint.y - size.height / 2).rounded()
        )
        origin = clamp(origin: origin, size: size, to: visibleFrame)

        var candidate = NSRect(origin: origin, size: size)
        var attempts = 0
        while attempts < 12,
              existingFrames.contains(where: { isNearlyOverlapping($0.origin, candidate.origin) }) {
            let shifted = NSPoint(
                x: candidate.origin.x + cascadeOffset,
                y: candidate.origin.y - cascadeOffset
            )
            candidate.origin = clamp(origin: shifted, size: size, to: visibleFrame)
            attempts += 1
        }

        return candidate
    }

    private static func normalizedPointSize(for image: NSImage) -> NSSize {
        if image.size.width > 0, image.size.height > 0 {
            return image.size
        }
        if let rep = image.representations.first, rep.pixelsWide > 0, rep.pixelsHigh > 0 {
            return NSSize(width: rep.pixelsWide, height: rep.pixelsHigh)
        }
        return .zero
    }

    private static func clamp(origin: NSPoint, size: NSSize, to bounds: NSRect) -> NSPoint {
        let minX = bounds.minX
        let maxX = max(bounds.minX, bounds.maxX - size.width)
        let minY = bounds.minY
        let maxY = max(bounds.minY, bounds.maxY - size.height)

        return NSPoint(
            x: min(max(origin.x, minX), maxX),
            y: min(max(origin.y, minY), maxY)
        )
    }

    private static func isNearlyOverlapping(_ a: NSPoint, _ b: NSPoint) -> Bool {
        abs(a.x - b.x) <= overlapTolerance && abs(a.y - b.y) <= overlapTolerance
    }
}
