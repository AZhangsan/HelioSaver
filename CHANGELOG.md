# Changelog · 版本记录

## [v0.1.2](https://github.com/AZhangsan/HelioSaver/releases/tag/v0.1.2) · 2026-12-17 · Build 4

**中文**

- 应用和新生成的屏保仅支持搭载 Apple 芯片的 Mac，最低系统版本从 macOS 13 提升到 macOS 15.0。
- 应用和命令行默认将屏保保存到 `~/Library/Application Support/HelioSaver/`，仍可指定其他输出目录。
- 「在访达里显示」常驻输出路径下方。生成前点击可打开输出目录，生成后点击可选中新生成的 `.saver`。文件移走后，按钮会重新打开输出目录。
- 项目已迁移到 Swift 6。用 Xcode 打开工程，选择 **HelioSaver DMG** 方案并按 **⌘B**，即可生成 DMG 和 SHA-256 校验文件。

**English**

- The app and newly exported screen savers require Apple silicon. The minimum macOS version has increased from 13 to 15.0.
- The app and CLI now save screen savers to `~/Library/Application Support/HelioSaver/` by default. You can still choose another folder.
- **Show in Finder** stays below the output path. It opens the folder before export and selects the new `.saver` afterward. If you move the file, the button opens the folder again.
- The project now uses Swift 6. In Xcode, select the **HelioSaver DMG** scheme and press **⌘B** to build the disk image and SHA-256 checksum file.

## [v0.1.1](https://github.com/AZhangsan/HelioSaver/releases/tag/v0.1.1) · 2026-12-16

- 修复 macOS 27.2.1 上的动态屏保生成失败。导出和定位切换改用本地 USNO 日照计算。
- Fix solar HEIC export on macOS 27.2.1. Export and location-based switching now use local USNO calculations.

## [v0.1.0](https://github.com/AZhangsan/HelioSaver/releases/tag/v0.1.0) · 2026-12-16

- Preview HEIC frames in the SwiftUI app and export without compiling on the user’s Mac. / 在 SwiftUI 应用中预览 HEIC 各幅画面，直接生成屏保。
- Package the app in a drag-and-drop DMG with an illustrated, bilingual setup window and a SHA-256 checksum. / 提供拖放安装的 DMG、中英文山景安装界面和 SHA-256 校验文件。
- Generate a locally signed macOS screen saver from a still or supported solar HEIC. / 将静态或受支持的日照 HEIC 生成为本机签名的 macOS 屏保。
- Crop independently per display and choose local daylight, Hangzhou, a custom schedule or a fixed scene. / 每块显示器独立裁切，支持当前位置日照、杭州日照、自定时间和固定画面。
- Keep location optional and store only the computed schedule and status. / 定位按需授权，仅保存计算后的时间表和状态。
- Try three original 4K wallpapers in English or Simplified Chinese. / 提供中英文界面，内置悉尼歌剧院、雷峰塔和卢浮宫玻璃金字塔三款原创 4K 壁纸。

Solar mode depends on the private macOS DynamicDesktop framework. / 日照模式依赖 macOS 非公开的 DynamicDesktop 框架。
