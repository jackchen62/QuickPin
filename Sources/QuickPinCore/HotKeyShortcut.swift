import AppKit
import Carbon
import Foundation

public struct HotKeyShortcut: Codable, Equatable, Sendable {
    public let keyCode: UInt32
    public let carbonModifiers: UInt32

    public static let defaultShortcut = HotKeyShortcut(
        keyCode: UInt32(kVK_ANSI_T),
        carbonModifiers: UInt32(cmdKey | shiftKey)
    )

    private static let userDefaultsKey = "QuickPin.PinHotKeyShortcut.v1"

    public init(keyCode: UInt32, carbonModifiers: UInt32) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
    }

    public init?(event: NSEvent) {
        let keyCode = UInt32(event.keyCode)
        guard Self.keyDisplayName(for: keyCode) != nil else {
            return nil
        }
        let modifiers = Self.carbonModifiers(from: event.modifierFlags)
        // 必须包含 ⌘ / ⌥ / ⌃ 至少之一，避免纯字母或 Shift+字母影响日常打字
        let primaryMask = UInt32(cmdKey | optionKey | controlKey)
        guard (modifiers & primaryMask) != 0 else {
            return nil
        }
        self.keyCode = keyCode
        self.carbonModifiers = modifiers
    }

    public var displayString: String {
        var parts = ""
        if (carbonModifiers & UInt32(controlKey)) != 0 { parts += "⌃" }
        if (carbonModifiers & UInt32(optionKey)) != 0 { parts += "⌥" }
        if (carbonModifiers & UInt32(shiftKey)) != 0 { parts += "⇧" }
        if (carbonModifiers & UInt32(cmdKey)) != 0 { parts += "⌘" }
        parts += Self.keyDisplayName(for: keyCode) ?? "?"
        return parts
    }

    public var menuKeyEquivalent: String {
        Self.menuEquivalent(for: keyCode) ?? ""
    }

    public var menuModifierMask: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if (carbonModifiers & UInt32(cmdKey)) != 0 { flags.insert(.command) }
        if (carbonModifiers & UInt32(shiftKey)) != 0 { flags.insert(.shift) }
        if (carbonModifiers & UInt32(optionKey)) != 0 { flags.insert(.option) }
        if (carbonModifiers & UInt32(controlKey)) != 0 { flags.insert(.control) }
        return flags
    }

    public static func load(from defaults: UserDefaults = .standard) -> HotKeyShortcut {
        guard let data = defaults.data(forKey: userDefaultsKey),
              let decoded = try? JSONDecoder().decode(HotKeyShortcut.self, from: data),
              keyDisplayName(for: decoded.keyCode) != nil,
              (decoded.carbonModifiers & UInt32(cmdKey | optionKey | controlKey)) != 0 else {
            return .defaultShortcut
        }
        return decoded
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.userDefaultsKey)
        }
    }

    public static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var result: UInt32 = 0
        if flags.contains(.command) { result |= UInt32(cmdKey) }
        if flags.contains(.shift) { result |= UInt32(shiftKey) }
        if flags.contains(.option) { result |= UInt32(optionKey) }
        if flags.contains(.control) { result |= UInt32(controlKey) }
        return result
    }

    public static func keyDisplayName(for keyCode: UInt32) -> String? {
        keyTable[Int(keyCode)]?.display
    }

    private static func menuEquivalent(for keyCode: UInt32) -> String? {
        keyTable[Int(keyCode)]?.menuChar
    }

    private static let keyTable: [Int: (display: String, menuChar: String)] = [
        kVK_ANSI_A: ("A", "a"), kVK_ANSI_B: ("B", "b"), kVK_ANSI_C: ("C", "c"),
        kVK_ANSI_D: ("D", "d"), kVK_ANSI_E: ("E", "e"), kVK_ANSI_F: ("F", "f"),
        kVK_ANSI_G: ("G", "g"), kVK_ANSI_H: ("H", "h"), kVK_ANSI_I: ("I", "i"),
        kVK_ANSI_J: ("J", "j"), kVK_ANSI_K: ("K", "k"), kVK_ANSI_L: ("L", "l"),
        kVK_ANSI_M: ("M", "m"), kVK_ANSI_N: ("N", "n"), kVK_ANSI_O: ("O", "o"),
        kVK_ANSI_P: ("P", "p"), kVK_ANSI_Q: ("Q", "q"), kVK_ANSI_R: ("R", "r"),
        kVK_ANSI_S: ("S", "s"), kVK_ANSI_T: ("T", "t"), kVK_ANSI_U: ("U", "u"),
        kVK_ANSI_V: ("V", "v"), kVK_ANSI_W: ("W", "w"), kVK_ANSI_X: ("X", "x"),
        kVK_ANSI_Y: ("Y", "y"), kVK_ANSI_Z: ("Z", "z"),
        kVK_ANSI_0: ("0", "0"), kVK_ANSI_1: ("1", "1"), kVK_ANSI_2: ("2", "2"),
        kVK_ANSI_3: ("3", "3"), kVK_ANSI_4: ("4", "4"), kVK_ANSI_5: ("5", "5"),
        kVK_ANSI_6: ("6", "6"), kVK_ANSI_7: ("7", "7"), kVK_ANSI_8: ("8", "8"),
        kVK_ANSI_9: ("9", "9"),
        kVK_ANSI_Minus: ("-", "-"), kVK_ANSI_Equal: ("=", "="),
        kVK_ANSI_LeftBracket: ("[", "["), kVK_ANSI_RightBracket: ("]", "]"),
        kVK_ANSI_Semicolon: (";", ";"), kVK_ANSI_Quote: ("'", "'"),
        kVK_ANSI_Comma: (",", ","), kVK_ANSI_Period: (".", "."),
        kVK_ANSI_Slash: ("/", "/"), kVK_ANSI_Backslash: ("\\", "\\"),
        kVK_ANSI_Grave: ("`", "`"),
        kVK_Space: ("Space", " "),
        kVK_F1: ("F1", ""), kVK_F2: ("F2", ""), kVK_F3: ("F3", ""),
        kVK_F4: ("F4", ""), kVK_F5: ("F5", ""), kVK_F6: ("F6", ""),
        kVK_F7: ("F7", ""), kVK_F8: ("F8", ""), kVK_F9: ("F9", ""),
        kVK_F10: ("F10", ""), kVK_F11: ("F11", ""), kVK_F12: ("F12", "")
    ]
}
