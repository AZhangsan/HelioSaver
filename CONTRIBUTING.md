# Contributing · 参与开发

English · [中文说明](#参与开发)

Use the generated [Ridge samples](examples/MakeWallpaper.swift) when reporting a bug. Include your macOS version, chip, image count and reproduction steps. Please remove personal paths, coordinates and private photos.

1. Start from a clean checkout on a Mac with Xcode Command Line Tools.
2. Run `make test` for the Python tests and `make verify` for the native integration checks.
3. For display changes, inspect both samples in System Settings. For scheduling changes, test automatic and manual modes. Describe what you checked.
4. Keep both READMEs and matching English and Simplified Chinese strings in sync. Open a focused pull request.

The generator also compiles [tests/Verify.m](tests/Verify.m) on every build. Keep this file in source distributions.

## 参与开发

请优先使用 [Ridge 示例](examples/MakeWallpaper.swift) 复现问题。反馈时附上 macOS 版本、芯片、画面数量和复现步骤，隐去私人路径、经纬度及照片。

1. 在已安装 Xcode 命令行工具的 Mac 上，从一份干净的源码开始。
2. 用 `make test` 运行 Python 测试，用 `make verify` 验证原生构建。
3. 调整显示逻辑时，在系统设置中预览两份示例。调整切换逻辑时，分别检查自动和手动模式。在 PR 中说明验证结果。
4. 同步中英文 README 与界面文案，每次提交聚焦一项改动。

每次生成屏保都会编译 [tests/Verify.m](tests/Verify.m)。分发源码时请保留该文件。
