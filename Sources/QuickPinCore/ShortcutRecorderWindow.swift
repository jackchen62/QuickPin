import AppKit
import Carbon

public final class ShortcutRecorderWindowController: NSWindowController, NSWindowDelegate {
    private let currentShortcutProvider: () -> HotKeyShortcut
    private let onApplyShortcut: (HotKeyShortcut) -> Result<Void, Error>
    private let onSuspendHotKey: () -> Void
    private let onResumeHotKey: () -> Void

    private let shortcutLabel = NSTextField(labelWithString: "")
    private let statusLabel = NSTextField(labelWithString: "")
    private let recorderBox = NSView()
    private var localKeyMonitor: Any?

    public init(
        currentShortcutProvider: @escaping () -> HotKeyShortcut,
        onApplyShortcut: @escaping (HotKeyShortcut) -> Result<Void, Error>,
        onSuspendHotKey: @escaping () -> Void,
        onResumeHotKey: @escaping () -> Void
    ) {
        self.currentShortcutProvider = currentShortcutProvider
        self.onApplyShortcut = onApplyShortcut
        self.onSuspendHotKey = onSuspendHotKey
        self.onResumeHotKey = onResumeHotKey

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 186),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "修改贴图快捷键"
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.center()

        super.init(window: window)
        window.delegate = self
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        stopMonitoring()
    }

    public func present() {
        guard let window else { return }
        refreshShortcutDisplay(status: "请直接按下新的快捷键组合（需含 ⌘ / ⌥ / ⌃）", isError: false)
        onSuspendHotKey()
        startMonitoring()

        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    public func windowWillClose(_ notification: Notification) {
        stopMonitoring()
        onResumeHotKey()
    }

    private func setupUI() {
        guard let contentView = window?.contentView else { return }

        let titleLabel = NSTextField(labelWithString: "贴出最近图片的全局快捷键")
        titleLabel.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        titleLabel.textColor = .secondaryLabelColor
        titleLabel.alignment = .center
        titleLabel.frame = NSRect(x: 20, y: 148, width: 300, height: 20)
        contentView.addSubview(titleLabel)

        recorderBox.frame = NSRect(x: 45, y: 88, width: 250, height: 48)
        recorderBox.wantsLayer = true
        recorderBox.layer?.cornerRadius = 10
        recorderBox.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.08).cgColor
        recorderBox.layer?.borderWidth = 1.5
        recorderBox.layer?.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.75).cgColor
        contentView.addSubview(recorderBox)

        shortcutLabel.font = NSFont.monospacedSystemFont(ofSize: 22, weight: .semibold)
        shortcutLabel.textColor = .labelColor
        shortcutLabel.alignment = .center
        shortcutLabel.frame = NSRect(x: 10, y: 10, width: 230, height: 28)
        recorderBox.addSubview(shortcutLabel)

        statusLabel.font = NSFont.systemFont(ofSize: 11.5)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.alignment = .center
        statusLabel.maximumNumberOfLines = 2
        statusLabel.lineBreakMode = .byWordWrapping
        statusLabel.frame = NSRect(x: 20, y: 50, width: 300, height: 32)
        contentView.addSubview(statusLabel)

        let resetButton = NSButton(title: "恢复默认 (⇧⌘T)", target: self, action: #selector(handleResetDefault))
        resetButton.bezelStyle = .rounded
        resetButton.frame = NSRect(x: 20, y: 14, width: 136, height: 28)
        contentView.addSubview(resetButton)

        let doneButton = NSButton(title: "完成", target: self, action: #selector(handleClose))
        doneButton.bezelStyle = .rounded
        doneButton.keyEquivalent = "\r"
        doneButton.frame = NSRect(x: 244, y: 14, width: 76, height: 28)
        contentView.addSubview(doneButton)
    }

    private func startMonitoring() {
        stopMonitoring()
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.window?.isKeyWindow == true else {
                return event
            }
            return self.handleKeyDown(event)
        }
    }

    private func stopMonitoring() {
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }

    private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        // Esc 直接关闭窗口，不修改快捷键
        if event.keyCode == UInt16(kVK_Escape) {
            window?.close()
            return nil
        }

        // 回车直接完成关闭
        if event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter) {
            window?.close()
            return nil
        }

        guard let newShortcut = HotKeyShortcut(event: event) else {
            refreshShortcutDisplay(
                status: "请搭配 ⌘ / ⌥ / ⌃ 与字母、数字或功能键组合",
                isError: true
            )
            return nil
        }

        apply(shortcut: newShortcut)
        return nil
    }

    private func apply(shortcut: HotKeyShortcut) {
        switch onApplyShortcut(shortcut) {
        case .success:
            refreshShortcutDisplay(status: "已更新为 \(shortcut.displayString)，立即生效", isError: false)
        case .failure(let error):
            refreshShortcutDisplay(status: error.localizedDescription, isError: true)
        }
    }

    private func refreshShortcutDisplay(status: String, isError: Bool) {
        shortcutLabel.stringValue = currentShortcutProvider().displayString
        statusLabel.stringValue = status
        statusLabel.textColor = isError ? .systemRed : .secondaryLabelColor
    }

    @objc private func handleResetDefault() {
        apply(shortcut: .defaultShortcut)
    }

    @objc private func handleClose() {
        window?.close()
    }
}
