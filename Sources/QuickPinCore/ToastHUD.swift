import AppKit

public final class ToastHUD {
    private var panel: NSPanel?
    private var hideWorkItem: DispatchWorkItem?

    public init() {}

    public func show(message: String, duration: TimeInterval = 1.4) {
        hideWorkItem?.cancel()
        panel?.close()

        let textField = NSTextField(labelWithString: message)
        textField.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        textField.textColor = .white
        textField.alignment = .center
        textField.sizeToFit()

        let horizontalPadding: CGFloat = 18
        let verticalPadding: CGFloat = 10
        let size = NSSize(
            width: ceil(textField.frame.width) + horizontalPadding * 2,
            height: ceil(textField.frame.height) + verticalPadding * 2
        )

        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }) ?? NSScreen.main
        let visibleFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)

        let origin = NSPoint(
            x: (visibleFrame.midX - size.width / 2).rounded(),
            y: (visibleFrame.minY + visibleFrame.height * 0.16).rounded()
        )

        let panel = NSPanel(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.alphaValue = 0

        let container = NSView(frame: NSRect(origin: .zero, size: size))
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.78).cgColor
        container.layer?.cornerRadius = size.height / 2

        textField.frame = NSRect(
            x: horizontalPadding,
            y: (size.height - textField.frame.height) / 2,
            width: textField.frame.width,
            height: textField.frame.height
        )
        container.addSubview(textField)
        panel.contentView = container
        panel.orderFrontRegardless()

        self.panel = panel

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            panel.animator().alphaValue = 1
        }

        let workItem = DispatchWorkItem { [weak self, weak panel] in
            guard let panel else { return }
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.2
                panel.animator().alphaValue = 0
            }, completionHandler: {
                panel.close()
                if self?.panel === panel {
                    self?.panel = nil
                }
            })
        }
        hideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: workItem)
    }
}
