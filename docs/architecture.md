# Architecture · 项目结构

[English guide](../README.md) · [中文指南](../README.zh-CN.md)

## Build · 构建

```text
HelioSaver.command
  └─ src/generator/cli.py         Finder / CLI
       └─ builder.py              inspect → compile → verify → sign
            ├─ src/saver/         HSImageView + optional dynamic controls
            ├─ src/solar/         DynamicDesktop bridge + calendar
            ├─ src/location/      Core Location helper + schedule reader
            └─ tests/Verify.m     offscreen tests + Finder thumbnails
```

[Inspect.m](../src/generator/Inspect.m) checks the file with ImageIO. The generator copies the HEIC into a temporary bundle and derives a unique namespace from its contents and display name. Distinct Objective-C classes and Swift modules let the same host load several savers. The generator signs nested components first, verifies the result and moves the finished bundle into the output folder.

[Inspect.m](../src/generator/Inspect.m) 通过 ImageIO 检查文件。生成器把原图复制进临时安装包，根据文件内容和屏保名称生成独立标识。不同屏保使用独立的 Objective-C 类名和 Swift 模块名，避免在同一宿主中加载时冲突。生成器先签名内部组件，完成校验后才把成品移入输出目录。

## Rendering · 画面适配

[HSImageView.m](../src/saver/HSImageView.m) decodes the current image once for multiple displays. Each view uses the larger of the horizontal and vertical scale factors. A 5504 × 3072 image uses roughly 5461 × 3072 source pixels on a 3840 × 2160 screen and 4730 × 3072 on a 3024 × 1964 screen. The second view trims more of the sides.

[HSImageView.m](../src/saver/HSImageView.m) 让多块屏幕共用当前画面，分别按宽高缩放比例中的较大值计算裁切区域。例如，5504 × 3072 的原图在 3840 × 2160 的屏幕上约取 5461 × 3072，在 3024 × 1964 的内置屏上约取 4730 × 3072。内置屏会裁掉更多左右边缘。

## Daylight · 日照切换

[DynamicDesktop.swift](../src/solar/DynamicDesktop.swift) contains declarations used to produce a temporary link description. [Solar.swift](../src/solar/Solar.swift) calls the private macOS framework at runtime. The system framework itself is not distributed. If the interface changes, regenerate and verify the demo on that macOS release before using solar mode.

[DynamicDesktop.swift](../src/solar/DynamicDesktop.swift) 提供生成临时链接描述所需的声明。[Solar.swift](../src/solar/Solar.swift) 在运行时调用本机的非公开系统框架。仓库不分发系统框架。系统升级后如遇接口变更，请先在新系统上重新生成并验证动态示例。

| Mode · 模式 | How a scene is selected · 选图逻辑 |
| --- | --- |
| Local · 当前位置 | Use a valid schedule updated within 24 hours, then fall back to Hangzhou. 使用 24 小时内更新的有效定位时间表，缺失时采用杭州日照。 |
| Hangzhou · 杭州 | Query the system, then use the six-year calendar, then the manual schedule. 先查系统，再读取六年备用时间表，最后使用手动时间。 |
| Manual · 自定时间 | Compare local minutes with increasing start times. 按本地时钟和递增的起始时间切换。 |
| Fixed · 固定画面 | Render the chosen index. 直接显示选中的画面。 |

[LocationHelper.m](../src/location/LocationHelper.m) requests Core Location after the user opts in. It computes an 84-hour window around the current time, writes the schedule and exits. [HSNearby.m](../src/location/HSNearby.m) reads the schedule from user Application Support. Multiple displays share the same file. Automatic mode checks for refresh at startup and every 30 minutes while running.

用户授权后，[定位程序](../src/location/LocationHelper.m) 请求 Core Location，在本机计算覆盖此前 36 小时和之后 48 小时的日照时间表，写入后退出。[时间表读取器](../src/location/HSNearby.m) 读取用户资源库中的同一份文件，供多块屏幕共用。自动模式在启动时按需刷新，持续运行期间每 30 分钟检查一次。
