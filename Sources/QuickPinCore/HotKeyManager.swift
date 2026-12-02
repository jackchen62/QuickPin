import Carbon
import Foundation

public final class HotKeyManager {
    public enum RegistrationError: Error, LocalizedError {
        case eventHandlerInstallFailed(OSStatus)
        case hotKeyRegisterFailed(HotKeyShortcut, OSStatus)

        public var errorDescription: String? {
            switch self {
            case .eventHandlerInstallFailed(let status):
                return "注册系统热键处理器失败 (OSStatus: \(status))"
            case .hotKeyRegisterFailed(let shortcut, let status):
                return "注册全局快捷键 \(shortcut.displayString) 失败，可能被其他应用占用 (OSStatus: \(status))"
            }
        }
    }

    public private(set) var currentShortcut: HotKeyShortcut
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private let handler: () -> Void
    private let hotKeyID: EventHotKeyID

    public init(
        shortcut: HotKeyShortcut = .defaultShortcut,
        handler: @escaping () -> Void
    ) throws {
        self.currentShortcut = shortcut
        self.handler = handler
        self.hotKeyID = EventHotKeyID(signature: OSType(0x5150_494E), id: 1) // 'QPIN'
        try installEventHandler()
        try registerHotKey(shortcut)
    }

    deinit {
        unregister()
    }

    /// 暂停全局热键（例如正在录制新快捷键时，避免触发旧快捷键）
    public func suspend() {
        unregisterHotKeyOnly()
    }

    /// 恢复当前快捷键注册
    public func resume() throws {
        guard hotKeyRef == nil else { return }
        try registerHotKey(currentShortcut)
    }

    /// 切换为新的全局快捷键；如果新快捷键被占用，自动回滚恢复旧快捷键
    public func update(shortcut: HotKeyShortcut) throws {
        let previous = currentShortcut
        unregisterHotKeyOnly()
        do {
            try registerHotKey(shortcut)
            currentShortcut = shortcut
        } catch {
            _ = try? registerHotKey(previous)
            currentShortcut = previous
            throw error
        }
    }

    private func installEventHandler() throws {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let callback: EventHandlerUPP = { _, event, userData in
            guard let userData, let event else {
                return OSStatus(eventNotHandledErr)
            }

            var incomingID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &incomingID
            )
            guard status == noErr else {
                return status
            }

            let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            guard incomingID.signature == manager.hotKeyID.signature,
                  incomingID.id == manager.hotKeyID.id else {
                return OSStatus(eventNotHandledErr)
            }

            DispatchQueue.main.async {
                manager.handler()
            }
            return noErr
        }

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventSpec,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )
        guard installStatus == noErr else {
            throw RegistrationError.eventHandlerInstallFailed(installStatus)
        }
    }

    private func registerHotKey(_ shortcut: HotKeyShortcut) throws {
        let registerStatus = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        guard registerStatus == noErr else {
            hotKeyRef = nil
            throw RegistrationError.hotKeyRegisterFailed(shortcut, registerStatus)
        }
    }

    private func unregisterHotKeyOnly() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
    }

    public func unregister() {
        unregisterHotKeyOnly()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }
}
