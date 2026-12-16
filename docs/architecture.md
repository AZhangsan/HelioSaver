# Architecture · 项目结构

[English guide](../README.md) · [中文指南](../README.zh-CN.md)

## Build and export · 构建与导出

```text
make dmg
  ├─ scripts/build_app.py       → build/HelioSaver.app
  │   ├─ SwiftUI + Swift        → window, command line and generator
  │   ├─ Objective-C            → 1 / 3 / 5 frame renderers and Core Location helper
  │   └─ Swift                  → solar engine and calendar tool
  └─ scripts/package_dmg.sh     → dist/HelioSaver-<version>-<arch>.dmg + .sha256

HelioSaver.app or HelioSaver.command <file> <name> [folder]
  └─ src/generator/Generator.swift
       ├─ ImageIO → check frames and create thumbnails
       ├─ assemble the selected renderer and embedded HEIC
       ├─ solar only → calendar, solar engine and location helper
       └─ sign → verify → publish <name>.saver
```

[Build scripts](../scripts/) compile the native components once per app build. The disk image contains the app and an Applications shortcut. The app includes only the three named original examples from [wallpapers](../wallpapers/). SwiftUI and the CLI both call [Generator.swift](../src/generator/Generator.swift). Export runs locally using the prebuilt components and macOS `codesign`. The generator stages the bundle in the destination folder, signs nested code first, verifies the bundle and renames it atomically without replacing existing files.

[构建脚本](../scripts/)在打包时编译原生组件。磁盘映像包含应用和「应用程序」快捷方式。应用按文件名只收录[三款原创示例](../wallpapers/)。SwiftUI 和命令行都调用 [Generator.swift](../src/generator/Generator.swift)。导出时直接使用预编译组件与 macOS 自带的 `codesign`。生成器在输出目录内临时组装屏保，从内到外签名，校验通过后原子重命名，保留已有同名文件。

### Loading several savers · 多款屏保共存

[Entry.m](../src/saver/Entry.m) registers a principal class using the hash of the name and the HEIC content. Savers share a renderer only when its source revision and frame count match. Each subclass returns its own bundle. The image cache, preferences, location schedules and settings notifications stay scoped to the selected wallpaper. The native [integration checks](../tests/Verify.m) load two five-frame savers in the same process.

[Entry.m](../src/saver/Entry.m) 根据屏保名称和 HEIC 内容的摘要注册独立入口类。源码版本和画面数量相同的屏保可以共用渲染组件。每个入口类都指向自己的安装包，分别读取壁纸、偏好设置和定位时间表。图片缓存按入口类区分，设置通知按屏保标识区分。[原生集成测试](../tests/Verify.m)会在同一进程中同时加载两款五幅日照屏保。

## Rendering · 画面适配

[HSImageView.m](../src/saver/HSImageView.m) decodes the current image once for multiple displays. Each view uses the larger of the horizontal and vertical scale factors. A 5504 × 3072 image uses roughly 5461 × 3072 source pixels on a 3840 × 2160 screen and 4730 × 3072 on a 3024 × 1964 screen. The second view trims more of the sides.

[HSImageView.m](../src/saver/HSImageView.m) 让多块屏幕共用当前画面，分别按宽高缩放比例中的较大值计算裁切区域。例如，5504 × 3072 的原图在 3840 × 2160 的屏幕上约取 5461 × 3072，在 3024 × 1964 的内置屏上约取 4730 × 3072。内置屏会裁掉更多左右边缘。

## Daylight · 日照切换

[Solar.swift](../src/solar/Solar.swift) reads `apple_desktop:solar` from the HEIC and groups the samples by morning and afternoon. The exporter and location helper use the same [USNO solar equations](https://aa.usno.navy.mil/faq/sun_approx) and altitude thresholds calibrated in Hangzhou. The engine checks the frame each minute and narrows each detected change to the second.

[Solar.swift](../src/solar/Solar.swift) 读取 HEIC 的 `apple_desktop:solar` 数据，按方位角将采样点分为上午和下午两组。导出程序和定位助手使用同一套 [USNO 太阳位置公式](https://aa.usno.navy.mil/faq/sun_approx)，根据在杭州校准的高度角阈值选图。引擎每分钟检查一次画面，检测到变化后用二分查找确定切换秒数。

| Mode · 模式 | How a scene is selected · 选图逻辑 |
| --- | --- |
| Local · 当前位置 | Use a valid schedule updated within 24 hours, then fall back to Hangzhou. 使用 24 小时内更新的有效定位时间表，缺失时采用杭州日照。 |
| Hangzhou · 杭州 | Calculate locally, then fall back to the six-year calendar and finally the manual schedule. 先在本机计算，再读取六年备用时间表，最后使用手动时间。 |
| Manual · 自定时间 | Compare local minutes with increasing start times. 按本地时钟和递增的起始时间切换。 |
| Fixed · 固定画面 | Render the chosen index. 直接显示选中的画面。 |

[LocationHelper.m](../src/location/LocationHelper.m) requests Core Location after the user opts in. It computes an 84-hour window around the current time, writes the schedule and exits. [HSNearby.m](../src/location/HSNearby.m) reads the schedule from user Application Support. Multiple displays share the same file. Automatic mode checks for refresh at startup and every 30 minutes while running.

用户授权后，[定位程序](../src/location/LocationHelper.m) 请求 Core Location，在本机计算覆盖此前 36 小时和之后 48 小时的日照时间表，写入后退出。[时间表读取器](../src/location/HSNearby.m) 读取用户资源库中的同一份文件，供多块屏幕共用。自动模式在启动时按需刷新，持续运行期间每 30 分钟检查一次。
