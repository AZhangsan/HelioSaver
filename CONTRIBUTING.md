# Contributing · 参与开发

English · [中文说明](#参与开发)

Use the generated [Ridge samples](examples/MakeWallpaper.swift) when reporting a bug. Include your macOS version, chip, image count and reproduction steps. Please remove personal paths, coordinates and private photos.

1. Start from a clean checkout on an Apple silicon Mac (ARM64) with Xcode 26.3 and Swift 6.2.4. Open `HelioSaver.xcodeproj` and select the `HelioSaver` scheme.
2. Run `make test` for the exporter tests and `make verify` for the native integration checks. Use **HelioSaver DMG → Product → Build** or `make dmg` to verify packaging.
3. For display changes, inspect both samples in System Settings. For scheduling changes, test automatic and manual modes. Describe what you checked.
4. Keep both READMEs and matching English and Simplified Chinese strings in sync. Open a focused pull request.

The [native checks](tests/Verify.m) run during `make verify`. Screen saver exports use the components compiled by `make app`.

## 参与开发

请优先使用 [Ridge 示例](examples/MakeWallpaper.swift) 复现问题。反馈时附上 macOS 版本、芯片、画面数量和复现步骤，隐去私人路径、经纬度及照片。

1. 在搭载 Apple 芯片（ARM64）的 Mac 上使用 Xcode 26.3 和 Swift 6.2.4，打开 `HelioSaver.xcodeproj`，选择 `HelioSaver` 方案。
2. 用 `make test` 验证导出，用 `make verify` 运行原生集成测试，再选择 **HelioSaver DMG** 按 **⌘B** 或用 `make dmg` 验证打包。
3. 调整显示逻辑时，在系统设置中预览两份示例。调整切换逻辑时，分别检查自动和手动模式。在 PR 中说明验证结果。
4. 同步中英文 README 与界面文案，每次提交聚焦一项改动。

`make verify` 会编译并执行[原生检查](tests/Verify.m)。导出屏保时直接使用 `make app` 预先编译的组件。
