import AppKit

public final class PinManager {
    public private(set) var windows: [PinWindow] = []
    public var onWindowCountChanged: ((Int) -> Void)?

    public init() {}

    @discardableResult
    public func pin(image: NSImage, around anchorPoint: NSPoint? = nil) -> PinWindow {
        let anchor = anchorPoint ?? NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(anchor, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let visibleFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)

        let displaySize = PinGeometry.preferredDisplaySize(
            for: image,
            screenVisibleFrame: visibleFrame
        )
        let frame = PinGeometry.initialFrame(
            size: displaySize,
            around: anchor,
            in: visibleFrame,
            existingFrames: windows.map(\.frame)
        )

        let window = PinWindow(image: image, frame: frame)
        window.onWindowClosed = { [weak self] closedWindow in
            self?.remove(window: closedWindow)
        }

        windows.append(window)
        window.orderFrontRegardless()
        onWindowCountChanged?(windows.count)
        return window
    }

    public func closeAll() {
        let current = windows
        windows.removeAll()
        for window in current {
            window.onWindowClosed = nil
            window.close()
        }
        onWindowCountChanged?(0)
    }

    private func remove(window: PinWindow) {
        let previousCount = windows.count
        windows.removeAll(where: { $0 === window })
        if windows.count != previousCount {
            onWindowCountChanged?(windows.count)
        }
    }
}
