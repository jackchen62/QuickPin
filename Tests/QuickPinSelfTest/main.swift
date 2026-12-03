import AppKit
import Carbon
import Foundation
import QuickPinCore

private var failures: [String] = []

private func expect(_ condition: @autoclosure () -> Bool, _ message: String, line: Int = #line) {
    if !condition() {
        failures.append("Line \(line): \(message)")
    }
}

private func expectClose(_ a: CGFloat, _ b: CGFloat, accuracy: CGFloat = 1.0, _ message: String, line: Int = #line) {
    if abs(a - b) > accuracy {
        failures.append("Line \(line): \(message) (got \(a), expected \(b) ± \(accuracy))")
    }
}

private func makeSolidPNGData(width: Int, height: Int, color: NSColor = .systemBlue) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    color.setFill()
    NSRect(x: 0, y: 0, width: width, height: height).fill()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

private func run(_ name: String, _ block: () throws -> Void) {
    let before = failures.count
    do {
        try block()
    } catch {
        failures.append("\(name) threw error: \(error)")
    }
    if failures.count == before {
        print("PASS  \(name)")
    } else {
        print("FAIL  \(name)")
    }
}

_ = NSApplication.shared

run("剪贴板缓存最近一张图片，后续复制文本仍可贴出") {
    let pb = NSPasteboard.withUniqueName()
    defer { pb.releaseGlobally() }

    let monitor = ClipboardMonitor(pasteboard: pb, pollInterval: 60)
    expect(monitor.refreshAndGetLatestImage() == nil, "初始应无图片")

    pb.clearContents()
    expect(pb.setData(makeSolidPNGData(width: 200, height: 120), forType: .png), "写入 PNG 失败")

    let first = monitor.refreshAndGetLatestImage()
    expect(first?.size == NSSize(width: 200, height: 120), "应读取第一张图片 200x120")

    pb.clearContents()
    pb.setString("some copied text", forType: .string)
    let cached = monitor.refreshAndGetLatestImage()
    expect(cached?.size == NSSize(width: 200, height: 120), "复制文本后仍应返回最近一张图片")

    pb.clearContents()
    expect(pb.setData(makeSolidPNGData(width: 320, height: 180, color: .systemRed), forType: .png), "写入新 PNG 失败")
    let second = monitor.refreshAndGetLatestImage()
    expect(second?.size == NSSize(width: 320, height: 180), "应更新为最新图片 320x180")
}

run("支持 Finder 复制图片文件 URL，同时忽略非图片文件") {
    let pb = NSPasteboard.withUniqueName()
    defer { pb.releaseGlobally() }

    let tempDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("QuickPinSelfTest-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let imageURL = tempDir.appendingPathComponent("sample.png")
    try makeSolidPNGData(width: 150, height: 90).write(to: imageURL)

    let textURL = tempDir.appendingPathComponent("notes.txt")
    try Data("hello".utf8).write(to: textURL)

    pb.clearContents()
    pb.writeObjects([textURL as NSURL])
    expect(ClipboardMonitor.extractImage(from: pb) == nil, "文本文件不应被当作图片")

    pb.clearContents()
    pb.writeObjects([imageURL as NSURL])
    let extracted = ClipboardMonitor.extractImage(from: pb)
    expect(extracted?.size == NSSize(width: 150, height: 90), "应读取图片文件内容 150x90")
}

run("超大图片按屏幕 75% 等比缩放") {
    let screen = NSRect(x: 0, y: 0, width: 1600, height: 1000)
    let huge = NSImage(size: NSSize(width: 3200, height: 1600))
    let size = PinGeometry.preferredDisplaySize(for: huge, screenVisibleFrame: screen)

    expect(size.width <= 1200 && size.height <= 750, "不应超过屏幕 75%")
    expectClose(size.width / size.height, 2.0, accuracy: 0.02, "应保持 2:1 比例")
}

run("最小尺寸严格保持原图比例") {
    let aspect = NSSize(width: 400, height: 200)
    let minSize = PinGeometry.minimumSize(for: aspect)
    expectClose(minSize.height, 48, "短边应为 48pt")
    expectClose(minSize.width, 96, "长边应按 2:1 保持为 96pt")
}

run("重复贴图自动错开避免完全重合") {
    let visible = NSRect(x: 0, y: 0, width: 1440, height: 900)
    let size = NSSize(width: 300, height: 200)
    let anchor = NSPoint(x: 720, y: 450)

    let first = PinGeometry.initialFrame(size: size, around: anchor, in: visible, existingFrames: [])
    let second = PinGeometry.initialFrame(size: size, around: anchor, in: visible, existingFrames: [first])
    expect(second.origin.x == first.origin.x + PinGeometry.cascadeOffset, "X 应错开 24pt")
    expect(second.origin.y == first.origin.y - PinGeometry.cascadeOffset, "Y 应错开 24pt")
}

run("贴图窗口使用原生可缩放框架、尺寸精确、默认无蓝框且右键菜单不含保存") {
    let image = NSImage(size: NSSize(width: 240, height: 160))
    let window = PinWindow(image: image, frame: NSRect(x: 100, y: 100, width: 240, height: 160))

    expect(window.level == .floating, "应为置顶悬浮层级")
    expect(window.hidesOnDeactivate == false, "切后台不应隐藏")
    expect(window.styleMask.contains([.titled, .resizable, .fullSizeContentView, .nonactivatingPanel]), "应使用原生可缩放无标题栏框架")
    expect(window.titleVisibility == .hidden && window.titlebarAppearsTransparent, "标题栏应完全隐藏透明")
    expect(window.frame.size == NSSize(width: 240, height: 160), "窗口整体尺寸应精确匹配图片尺寸")
    expect(window.contentView?.bounds.size == NSSize(width: 240, height: 160), "内容视图应铺满全窗口")
    expect(window.contentAspectRatio == NSSize(width: 240, height: 160), "应锁定等比缩放")
    expect(window.pinContentView.isResizing == false, "非拖拽状态不应显示蓝色边框")
    expect(window.collectionBehavior.contains(.canJoinAllSpaces), "应跨所有桌面空间")
    expect(window.collectionBehavior.contains(.fullScreenAuxiliary), "应支持全屏窗口叠加")

    let event = NSEvent.mouseEvent(
        with: .rightMouseDown,
        location: NSPoint(x: 50, y: 50),
        modifierFlags: [],
        timestamp: 0,
        windowNumber: 0,
        context: nil,
        eventNumber: 0,
        clickCount: 1,
        pressure: 1
    )!
    let titles = window.pinContentView.menu(for: event)?.items.map(\.title) ?? []
    expect(titles == ["还原原始大小", "关闭贴图"], "右键菜单应仅包含还原原始大小和关闭贴图")
    expect(!titles.contains(where: { $0.contains("保存") }), "右键菜单不应包含保存")
}

run("快捷键格式化与 UserDefaults 持久化") {
    let suiteName = "QuickPinSelfTest.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    expect(HotKeyShortcut.load(from: defaults) == .defaultShortcut, "首次读取应为默认 ⇧⌘T")
    expect(HotKeyShortcut.defaultShortcut.displayString == "⇧⌘T", "默认展示应为 ⇧⌘T")

    let custom = HotKeyShortcut(keyCode: UInt32(kVK_ANSI_P), carbonModifiers: UInt32(optionKey))
    expect(custom.displayString == "⌥P", "自定义展示应为 ⌥P")
    expect(custom.menuKeyEquivalent == "p", "菜单键位应为 p")
    expect(custom.menuModifierMask == [.option], "菜单修饰键应为 Option")

    custom.save(to: defaults)
    expect(HotKeyShortcut.load(from: defaults) == custom, "保存后应能正确读取自定义快捷键")
}

run("菜单栏矢量贴图图标正常生成且为模板图") {
    let icon = MenuBarIcon.makeImage()
    expect(icon.isTemplate, "菜单栏图标应为 template 以自动适配深浅色模式")
    expect(icon.size == MenuBarIcon.defaultSize, "默认尺寸应为 18x18pt")
    expect(icon.accessibilityDescription == "QuickPin", "无障碍描述应为 QuickPin")

    // 验证实际光栅化后包含有效不透明像素（防止路径坐标或绘制异常导致空白）
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: 36,
        pixelsHigh: 36,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    icon.draw(in: NSRect(x: 0, y: 0, width: 36, height: 36))
    NSGraphicsContext.restoreGraphicsState()

    var nonEmptyPixels = 0
    for y in 0..<36 {
        for x in 0..<36 {
            if let color = rep.colorAt(x: x, y: y), color.alphaComponent > 0.1 {
                nonEmptyPixels += 1
            }
        }
    }
    expect(nonEmptyPixels > 120 && nonEmptyPixels < 1100, "渲染像素覆盖面积应合理（当前 \(nonEmptyPixels)）")
}

if failures.isEmpty {
    print("\nAll 8 self-tests passed.")
    exit(0)
} else {
    print("\nFailures:")
    for failure in failures {
        print(" - \(failure)")
    }
    exit(1)
}
