import AppKit

/// QuickPin 菜单栏专属矢量图标（与 `assets/menubar-icon.svg` 1:1 对应）
/// 设计语义：一枚 45° 斜插的图钉钉住一张横向圆角风景贴图，在 18×18pt 下清晰辨识“贴图”功能。
public enum MenuBarIcon {
    /// macOS 菜单栏标准逻辑尺寸（18×18pt）
    public static let defaultSize = NSSize(width: 18, height: 18)

    /// 生成支持深浅色自动反色（`isTemplate = true`）与任意 Retina 倍屏无损缩放的菜单栏图标
    public static func makeImage(size: NSSize = defaultSize) -> NSImage {
        let image = NSImage(size: size, flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else {
                return false
            }

            ctx.saveGState()
            defer { ctx.restoreGState() }

            // 将 20×20 SVG 逻辑网格等比映射到目标矩形
            let scaleX = rect.width / 20.0
            let scaleY = rect.height / 20.0
            ctx.translateBy(x: rect.minX, y: rect.minY)
            ctx.scaleBy(x: scaleX, y: scaleY)

            let color = NSColor.black.cgColor
            ctx.setStrokeColor(color)
            ctx.setFillColor(color)
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)

            drawPhotoFrame(in: ctx)
            drawSun(in: ctx)
            drawMountains(in: ctx)
            drawPushpin(in: ctx)

            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "QuickPin"
        return image
    }

    // MARK: - Vector Layers (20×20 SVG Coordinate Space, Top-Left Origin)

    private static func drawPhotoFrame(in ctx: CGContext) {
        let path = CGMutablePath()
        // M9.6 5.0 H3.7 A2.2 2.2 0 0 0 1.5 7.2 V15.3 A2.2 2.2 0 0 0 3.7 17.5 H14.3 A2.2 2.2 0 0 0 16.5 15.3 V11.2
        path.move(to: CGPoint(x: 9.6, y: 5.0))
        path.addLine(to: CGPoint(x: 3.7, y: 5.0))
        path.addArc(
            center: CGPoint(x: 3.7, y: 7.2),
            radius: 2.2,
            startAngle: -.pi / 2,
            endAngle: .pi,
            clockwise: true
        )
        path.addLine(to: CGPoint(x: 1.5, y: 15.3))
        path.addArc(
            center: CGPoint(x: 3.7, y: 15.3),
            radius: 2.2,
            startAngle: .pi,
            endAngle: .pi / 2,
            clockwise: true
        )
        path.addLine(to: CGPoint(x: 14.3, y: 17.5))
        path.addArc(
            center: CGPoint(x: 14.3, y: 15.3),
            radius: 2.2,
            startAngle: .pi / 2,
            endAngle: 0,
            clockwise: true
        )
        path.addLine(to: CGPoint(x: 16.5, y: 11.2))

        ctx.addPath(path)
        ctx.setLineWidth(1.6)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
    }

    private static func drawSun(in ctx: CGContext) {
        let r: CGFloat = 1.25
        let rect = CGRect(x: 5.6 - r, y: 8.7 - r, width: r * 2, height: r * 2)
        ctx.fillEllipse(in: rect)
    }

    private static func drawMountains(in ctx: CGContext) {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 2.2, y: 15.6))
        // 左主峰（顶部圆角）
        path.addLine(to: CGPoint(x: 6.3, y: 11.4))
        path.addQuadCurve(to: CGPoint(x: 7.4, y: 11.42), control: CGPoint(x: 6.85, y: 10.85))
        // 山谷
        path.addLine(to: CGPoint(x: 9.7, y: 13.75))
        // 右次峰（顶部圆角）
        path.addLine(to: CGPoint(x: 11.2, y: 12.25))
        path.addQuadCurve(to: CGPoint(x: 12.22, y: 12.28), control: CGPoint(x: 11.71, y: 11.75))
        // 右侧与底边贴合相框内圆角
        path.addLine(to: CGPoint(x: 15.8, y: 15.8))
        path.addLine(to: CGPoint(x: 15.8, y: 15.9))
        path.addQuadCurve(to: CGPoint(x: 14.5, y: 17.0), control: CGPoint(x: 15.8, y: 17.0))
        path.addLine(to: CGPoint(x: 3.5, y: 17.0))
        path.addQuadCurve(to: CGPoint(x: 2.2, y: 15.8), control: CGPoint(x: 2.2, y: 17.0))
        path.closeSubpath()

        ctx.addPath(path)
        ctx.fillPath()
    }

    private static func drawPushpin(in ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        // 与 SVG transform="translate(14.7, 5.3) rotate(45)" 对应
        ctx.translateBy(x: 14.7, y: 5.3)
        ctx.rotate(by: .pi / 4)

        let body = CGMutablePath()
        // 钉帽顶部
        body.move(to: CGPoint(x: -2.3, y: -4.6))
        body.addLine(to: CGPoint(x: 2.3, y: -4.6))
        // 钉帽右圆角
        body.addArc(
            center: CGPoint(x: 2.3, y: -3.875),
            radius: 0.725,
            startAngle: -.pi / 2,
            endAngle: .pi / 2,
            clockwise: false
        )
        // 右侧收腰钉颈 → 钉托肩部
        body.addLine(to: CGPoint(x: 1.3, y: -3.15))
        body.addLine(to: CGPoint(x: 1.55, y: -0.85))
        body.addLine(to: CGPoint(x: 2.75, y: 0.15))
        // 钉托右圆角
        body.addQuadCurve(to: CGPoint(x: 2.32, y: 1.3), control: CGPoint(x: 3.25, y: 0.72))
        // 钉托底边
        body.addLine(to: CGPoint(x: -2.32, y: 1.3))
        // 钉托左圆角
        body.addQuadCurve(to: CGPoint(x: -2.75, y: 0.15), control: CGPoint(x: -3.25, y: 0.72))
        // 左侧收腰钉颈 → 钉帽左圆角
        body.addLine(to: CGPoint(x: -1.55, y: -0.85))
        body.addLine(to: CGPoint(x: -1.3, y: -3.15))
        body.addLine(to: CGPoint(x: -2.3, y: -3.15))
        body.addArc(
            center: CGPoint(x: -2.3, y: -3.875),
            radius: 0.725,
            startAngle: .pi / 2,
            endAngle: -.pi / 2,
            clockwise: false
        )
        body.closeSubpath()

        ctx.addPath(body)
        ctx.fillPath()

        // 钉针
        let needle = CGMutablePath()
        needle.move(to: CGPoint(x: 0, y: 1.2))
        needle.addLine(to: CGPoint(x: 0, y: 3.95))
        ctx.addPath(needle)
        ctx.setLineWidth(1.5)
        ctx.setLineCap(.round)
        ctx.strokePath()
    }
}
