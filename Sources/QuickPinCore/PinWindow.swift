import AppKit

public final class PinContentView: NSView {
    public let image: NSImage
    public var onRequestClose: (() -> Void)?
    public var onRequestResetSize: (() -> Void)?

    /// 仅在系统原生拖拽调整大小过程中为 true，用于控制蓝色边框显示
    public var isResizing: Bool = false {
        didSet {
            if oldValue != isResizing {
                needsDisplay = true
            }
        }
    }

    public init(image: NSImage, frame: NSRect) {
        self.image = image
        super.init(frame: frame)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override var isOpaque: Bool {
        false
    }

    public override var mouseDownCanMoveWindow: Bool {
        true
    }

    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    /// 显式禁用滚轮缩放：仅允许通过拖动窗口边框进行等比缩放
    public override func scrollWheel(with event: NSEvent) {
        // Intentionally no-op: wheel zooming is disabled by design.
    }

    /// 极简右键菜单：仅提供还原大小与关闭，不包含保存功能
    public override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu(title: "PinMenu")

        let resetItem = NSMenuItem(
            title: "还原原始大小",
            action: #selector(handleResetSize),
            keyEquivalent: ""
        )
        resetItem.target = self
        menu.addItem(resetItem)

        let closeItem = NSMenuItem(
            title: "关闭贴图",
            action: #selector(handleClose),
            keyEquivalent: ""
        )
        closeItem.target = self
        menu.addItem(closeItem)

        return menu
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.imageInterpolation = .high
        image.draw(
            in: bounds,
            from: .zero,
            operation: .sourceOver,
            fraction: 1.0,
            respectFlipped: true,
            hints: [.interpolation: NSImageInterpolation.high.rawValue]
        )
        NSGraphicsContext.restoreGraphicsState()

        // 仅在正在拖拽调整大小时显示蓝色边框；平时不做悬停变色，保持干净贴图观感
        if isResizing {
            let borderWidth: CGFloat = 2.5
            let cornerRadius = detectedCornerRadius()
            let insetRect = bounds.insetBy(dx: borderWidth / 2, dy: borderWidth / 2)
            let path: NSBezierPath
            if cornerRadius > 0 {
                let effectiveRadius = max(0, cornerRadius - borderWidth / 2)
                path = NSBezierPath(roundedRect: insetRect, xRadius: effectiveRadius, yRadius: effectiveRadius)
            } else {
                path = NSBezierPath(rect: insetRect)
            }
            NSColor.controlAccentColor.withAlphaComponent(0.92).setStroke()
            path.lineWidth = borderWidth
            path.stroke()
        }
    }

    private func detectedCornerRadius() -> CGFloat {
        if let radius = superview?.layer?.cornerRadius, radius > 0 {
            return radius
        }
        if let radius = layer?.cornerRadius, radius > 0 {
            return radius
        }
        return 10
    }

    @objc private func handleResetSize() {
        onRequestResetSize?()
    }

    @objc private func handleClose() {
        onRequestClose?()
    }
}

public final class PinWindow: NSPanel, NSWindowDelegate {
    public let originalDisplaySize: NSSize
    public let pinContentView: PinContentView
    public var onWindowClosed: ((PinWindow) -> Void)?

    public init(image: NSImage, frame: NSRect) {
        self.originalDisplaySize = frame.size
        let minAllowedSize = PinGeometry.minimumSize(for: frame.size)
        self.pinContentView = PinContentView(
            image: image,
            frame: NSRect(origin: .zero, size: frame.size)
        )

        // 使用系统原生可缩放窗口框架（.titled + .resizable + .fullSizeContentView）并隐藏标题栏与按钮：
        // WindowServer 会在非激活状态下原生支持贴图外侧几像素自动切换拉伸光标，且触控板一按即拉
        super.init(
            contentRect: frame,
            styleMask: [.titled, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        delegate = self
        title = ""
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true

        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false

        contentAspectRatio = frame.size
        contentMinSize = minAllowedSize
        minSize = minAllowedSize
        maxSize = NSSize(width: PinGeometry.maxLongSide, height: PinGeometry.maxLongSide)

        contentView = pinContentView
        // 确保窗口整体 frame 精确匹配期望贴图尺寸（不额外叠加标题栏高度）
        setFrame(frame, display: false)

        pinContentView.onRequestClose = { [weak self] in
            self?.close()
        }
        pinContentView.onRequestResetSize = { [weak self] in
            self?.resetToOriginalSize()
        }
    }

    public override var canBecomeKey: Bool {
        true
    }

    public override var canBecomeMain: Bool {
        false
    }

    /// 阻止双击顶部透明标题栏触发系统默认的缩放或最小化行为
    public override func performZoom(_ sender: Any?) {}
    public override func performMiniaturize(_ sender: Any?) {}

    /// 统一拦截贴图任意区域（含顶部透明标题栏区）的左键双击以关闭贴图
    public override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown,
           event.clickCount == 2,
           !inLiveResize,
           NSPointInRect(event.locationInWindow, NSRect(origin: .zero, size: frame.size)) {
            close()
            return
        }
        super.sendEvent(event)
    }

    public func windowWillStartLiveResize(_ notification: Notification) {
        pinContentView.isResizing = true
    }

    public func windowDidEndLiveResize(_ notification: Notification) {
        pinContentView.isResizing = false
    }

    public override func keyDown(with event: NSEvent) {
        // Esc (53) 或 Cmd+W 关闭当前贴图
        if event.keyCode == 53 {
            close()
            return
        }
        if event.modifierFlags.contains(.command),
           event.charactersIgnoringModifiers?.lowercased() == "w" {
            close()
            return
        }
        super.keyDown(with: event)
    }

    public override func cancelOperation(_ sender: Any?) {
        close()
    }

    public override func close() {
        super.close()
        onWindowClosed?(self)
    }

    public func resetToOriginalSize() {
        let currentCenter = NSPoint(x: frame.midX, y: frame.midY)
        let newOrigin = NSPoint(
            x: (currentCenter.x - originalDisplaySize.width / 2).rounded(),
            y: (currentCenter.y - originalDisplaySize.height / 2).rounded()
        )
        let targetFrame = NSRect(origin: newOrigin, size: originalDisplaySize)
        setFrame(targetFrame, display: true, animate: true)
    }
}
