import AppKit

public final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let clipboardMonitor = ClipboardMonitor()
    private let pinManager = PinManager()
    private let toastHUD = ToastHUD()

    private var currentShortcut: HotKeyShortcut = HotKeyShortcut.load()
    private var hotKeyManager: HotKeyManager?
    private var hotKeyErrorMessage: String?
    private var shortcutRecorderController: ShortcutRecorderWindowController?

    private var statusItem: NSStatusItem?
    private let statusMenu = NSMenu()

    public func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        clipboardMonitor.start()
        registerInitialHotKey()
    }

    public func applicationWillTerminate(_ notification: Notification) {
        clipboardMonitor.stop()
        hotKeyManager?.unregister()
        pinManager.closeAll()
    }

    private func registerInitialHotKey() {
        do {
            hotKeyManager = try HotKeyManager(shortcut: currentShortcut) { [weak self] in
                self?.pinLatestImage()
            }
            hotKeyErrorMessage = nil
        } catch {
            hotKeyErrorMessage = error.localizedDescription
        }
        updateStatusButtonTooltip()
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            if let icon = NSImage(systemSymbolName: "pin.fill", accessibilityDescription: "QuickPin") {
                icon.isTemplate = true
                button.image = icon
            } else {
                button.title = "Pin"
            }
        }

        statusMenu.delegate = self
        item.menu = statusMenu
        statusItem = item
        updateStatusButtonTooltip()
    }

    private func updateStatusButtonTooltip() {
        statusItem?.button?.toolTip = "QuickPin — 按 \(currentShortcut.displayString) 贴出最近图片"
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let keyEq = currentShortcut.menuKeyEquivalent
        let pinTitle = keyEq.isEmpty
            ? "贴出最近图片（\(currentShortcut.displayString)）"
            : "贴出最近图片"
        let pinItem = NSMenuItem(
            title: pinTitle,
            action: #selector(handlePinLatestImage),
            keyEquivalent: keyEq
        )
        if !keyEq.isEmpty {
            pinItem.keyEquivalentModifierMask = currentShortcut.menuModifierMask
        }
        pinItem.target = self
        menu.addItem(pinItem)

        let infoTitle: String
        if let image = clipboardMonitor.latestImage {
            let w = Int(image.size.width.rounded())
            let h = Int(image.size.height.rounded())
            infoTitle = "已记住最近图片（\(w) × \(h)）"
        } else {
            infoTitle = "等待剪贴板图片…"
        }
        let infoItem = NSMenuItem(title: infoTitle, action: nil, keyEquivalent: "")
        infoItem.isEnabled = false
        menu.addItem(infoItem)

        if let hotKeyErrorMessage {
            let errorItem = NSMenuItem(title: "⚠ \(hotKeyErrorMessage)", action: nil, keyEquivalent: "")
            errorItem.isEnabled = false
            menu.addItem(errorItem)
        }

        menu.addItem(.separator())

        let count = pinManager.windows.count
        let closeAllItem = NSMenuItem(
            title: count > 0 ? "关闭全部贴图（\(count)）" : "当前无贴图",
            action: #selector(handleCloseAll),
            keyEquivalent: ""
        )
        closeAllItem.target = self
        closeAllItem.isEnabled = count > 0
        menu.addItem(closeAllItem)

        menu.addItem(.separator())

        let shortcutItem = NSMenuItem(
            title: "修改贴图快捷键…",
            action: #selector(handleEditShortcut),
            keyEquivalent: ""
        )
        shortcutItem.target = self
        menu.addItem(shortcutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "退出 QuickPin",
            action: #selector(handleQuit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    public func pinLatestImage() {
        guard let image = clipboardMonitor.refreshAndGetLatestImage() else {
            toastHUD.show(message: "剪贴板中暂无最近图片")
            return
        }
        pinManager.pin(image: image)
    }

    private func applyNewShortcut(_ shortcut: HotKeyShortcut) -> Result<Void, Error> {
        do {
            if let hotKeyManager {
                try hotKeyManager.update(shortcut: shortcut)
            } else {
                hotKeyManager = try HotKeyManager(shortcut: shortcut) { [weak self] in
                    self?.pinLatestImage()
                }
            }
            currentShortcut = shortcut
            shortcut.save()
            hotKeyErrorMessage = nil
            updateStatusButtonTooltip()
            // 录制弹窗仍打开时继续暂停全局触发，等弹窗关闭再正式激活
            if shortcutRecorderController?.window?.isVisible == true {
                hotKeyManager?.suspend()
            }
            return .success(())
        } catch {
            return .failure(error)
        }
    }

    @objc private func handlePinLatestImage() {
        pinLatestImage()
    }

    @objc private func handleCloseAll() {
        pinManager.closeAll()
    }

    @objc private func handleEditShortcut() {
        if shortcutRecorderController == nil {
            shortcutRecorderController = ShortcutRecorderWindowController(
                currentShortcutProvider: { [weak self] in
                    self?.currentShortcut ?? .defaultShortcut
                },
                onApplyShortcut: { [weak self] shortcut in
                    self?.applyNewShortcut(shortcut) ?? .success(())
                },
                onSuspendHotKey: { [weak self] in
                    self?.hotKeyManager?.suspend()
                },
                onResumeHotKey: { [weak self] in
                    guard let self else { return }
                    do {
                        try self.hotKeyManager?.resume()
                        self.hotKeyErrorMessage = nil
                    } catch {
                        self.hotKeyErrorMessage = error.localizedDescription
                    }
                }
            )
        }
        shortcutRecorderController?.present()
    }

    @objc private func handleQuit() {
        NSApp.terminate(nil)
    }
}
