# QuickPin

一个极简、轻量的 macOS 原生菜单栏贴图工具（类似 PixPin / Snipaste 的贴图体验）。

无需开启系统“辅助功能”权限，无第三方依赖，原生 Swift / AppKit 构建，编译后的 `.app` 仅约 **250 KB**。

---

## 界面预览

![贴图悬浮与边缘缩放效果](./docs/preview-pin.png)

![菜单栏控制与快捷键设置](./docs/preview-menu-shortcut.png)

---

## 核心特性

- **纯剪贴板贴图**：完美配合系统自带截图（`⌘⇧⌃4`）、微信截图、浏览器复制图片或 Finder 复制图片文件使用。
- **自动记住最近一张图片**：后台轻量监听剪贴板；即使截完图后又复制了纯文本，按快捷键依然能贴出最近那张图片。
- **置顶悬浮 & 跨桌面**：贴图始终悬浮在普通窗口之上，支持跨桌面空间（Spaces）和全屏应用上方显示，可同时贴多张并自动错开防重叠。
- **原生外边缘拉伸缩放**：
  - 使用 macOS 原生可缩放无标题栏框架，**即使焦点在别的应用里，鼠标靠近贴图外侧边缘也会直接变成拉伸箭头**，触控板一按即拉。
  - 严格锁定原图宽高比等比缩放，**仅在拖拽调整大小期间显示蓝色边框**，平时悬停无视觉干扰。
  - 显式禁用滚轮缩放，防止误触。
- **可自定义全局快捷键**：默认 `⇧⌘T`，可在菜单栏「修改贴图快捷键…」随时更改并持久化保存。

---

## 操作方式

| 操作 | 效果 |
| --- | --- |
| `⇧⌘T`（默认，可自定义） | 在当前鼠标位置贴出最近一张图片 |
| 拖动贴图内部 | 移动贴图位置 |
| 拖动四边 / 四角边缘 | 等比例缩放贴图（拖动时显示蓝色边框） |
| 双击贴图 / `Esc` / `⌘W` | 关闭当前贴图 |
| 右键贴图 | 「还原原始大小」或「关闭贴图」 |
| 菜单栏图钉图标 | 手动贴图、查看已缓存图片尺寸、修改快捷键、一键关闭全部贴图、退出 |

---

## 环境要求

- macOS 13.0 及以上（在 Apple Silicon / macOS 上原生运行）
- 从源码构建仅需安装 Xcode Command Line Tools（`xcode-select --install`），无需安装完整 Xcode

---

## 从源码构建与安装

```bash
# 1. 运行自测
swift run QuickPinSelfTest

# 2. 编译 Release 并打包为 dist/QuickPin.app
./scripts/build_app.sh

# 3. 安装到「应用程序」并启动
cp -R dist/QuickPin.app /Applications/
open /Applications/QuickPin.app
```

> **开机自启动**：可在「系统设置 → 通用 → 登录项与扩展 → 登录时打开」中添加 `/Applications/QuickPin.app`。

> **关于未公证应用提示**：本项目使用本地 ad-hoc 签名发布（无付费 Apple Developer ID 证书）。如果你是从 Releases 下载预编译包且系统提示“无法验证开发者”，可执行一次以下命令移除隔离属性后重新打开：
> ```bash
> xattr -cr /Applications/QuickPin.app
> ```

---

## 目录结构

```text
Sources/
  QuickPin/
    main.swift                    # 应用入口（accessory 模式菜单栏应用）
  QuickPinCore/
    AppDelegate.swift             # 菜单栏与全局状态协调
    ClipboardMonitor.swift        # 剪贴板图片提取与最近图片缓存
    HotKeyManager.swift           # Carbon 全局热键注册与热更新
    HotKeyShortcut.swift          # 快捷键模型、显示格式化与持久化
    MenuBarIcon.swift             # 菜单栏矢量贴图图标绘制（与 SVG 源文件对应）
    PinGeometry.swift             # 初始尺寸、屏幕夹紧与级联错开计算
    PinManager.swift              # 多贴图窗口生命周期管理
    PinWindow.swift               # 原生无标题栏可缩放悬浮贴图窗口
    ShortcutRecorderWindow.swift  # 快捷键录制弹窗
    ToastHUD.swift                # 无图片时的轻提示胶囊
assets/
  menubar-icon.svg                # 菜单栏贴图图标 SVG 源文件
Tests/
  QuickPinSelfTest/
    main.swift                    # 无 Xcode 依赖的核心逻辑自测套件
scripts/
  build_app.sh                    # Release 编译、打包 .app 与本地签名脚本
```

---

## License

[MIT](./LICENSE)
