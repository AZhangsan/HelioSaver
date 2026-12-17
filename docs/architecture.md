# Architecture · 项目结构

[English guide](../README.md) · [中文指南](../README.zh-CN.md)

## Build and export · 构建与导出

```text
HelioSaver DMG
  ├─ HelioSaver.app
  │   ├─ MacApp             SwiftUI window, command line and export
  │   ├─ SaverEntry         Objective-C plug-in registration
  │   ├─ HelioRenderer      ScreenSaverView, SwiftUI options and daylight adapter
  │   ├─ HelioSolar         Swift solar library
  │   ├─ HelioCalendar      Six-year calendar builder
  │   ├─ HelioLocation      Core Location helper
  │   └─ DrawIcon           Build-time icon generator
  └─ DMGLayout              Finder layout and background
```

The [Xcode project](../HelioSaver.xcodeproj/) builds the app and its components in Swift 6 and Objective-C. [embed_kit.sh](../scripts/embed_kit.sh) copies the components, localized resources and three named wallpapers into the app before signing. The **HelioSaver DMG** scheme also runs [package_dmg.sh](../scripts/package_dmg.sh) to create and verify the disk image. Change `CURRENT_PROJECT_VERSION` in [Build.xcconfig](../scripts/Build.xcconfig) for each new runtime build so installed versions use distinct class names.

[Xcode 工程](../HelioSaver.xcodeproj/) 编译 Swift 6 和 Objective-C 组件。[嵌入脚本](../scripts/embed_kit.sh) 在应用签名前复制各组件、双语资源和三张指定的原创壁纸。**HelioSaver DMG** 方案还会运行[打包脚本](../scripts/package_dmg.sh)，生成并校验磁盘映像。发布新版屏保组件时递增 [Build.xcconfig](../scripts/Build.xcconfig) 中的 `CURRENT_PROJECT_VERSION`，让不同构建的类名相互独立。

SwiftUI and the CLI call [Generator.swift](../MacApp/Services/Generator.swift). It inspects the HEIC, embeds a copy in a temporary bundle, adds the calendar and location helper for dynamic wallpapers, signs and verifies the result, then renames it atomically in the destination folder. Existing outputs are preserved.

SwiftUI 和命令行共用[生成器](../MacApp/Services/Generator.swift)。它校验 HEIC、将原图嵌入临时屏保包，为动态壁纸添加日历和定位助手，再完成签名和校验。最后在输出目录内原子重命名，保护已有同名文件。

### Loading several savers · 多款屏保共存

[Entry.m](../ScreenSaver/Entry.m) registers a principal class using the hash of the name and the HEIC content. One Swift renderer supports 1, 3 and 5 frames. Each wallpaper instance resolves its bundle through an Objective-C selector. The image cache, preferences, location schedules and settings notifications stay scoped to the selected wallpaper. The native [integration checks](../tests/Verify.m) load three- and five-frame savers in the same process.

[Entry.m](../ScreenSaver/Entry.m) 根据屏保名称和 HEIC 内容的摘要注册独立入口类。同一构建的屏保共用一个 Swift 渲染组件。每个实例通过 Objective-C 方法取得自己的安装包，分别读取壁纸、偏好设置和定位时间表。图片缓存按屏保路径和画面序号区分，设置通知按屏保标识区分。[原生集成测试](../tests/Verify.m)会在同一进程中同时加载三幅和五幅日照屏保。

## Rendering · 画面适配

[SaverView.swift](../ScreenSaver/SaverView.swift) decodes the current image once for multiple displays. Each view uses the larger of the horizontal and vertical scale factors. A 5504 × 3072 image uses roughly 5461 × 3072 source pixels on a 3840 × 2160 screen and 4730 × 3072 on a 3024 × 1964 screen. The second view trims more of the sides.

[SaverView.swift](../ScreenSaver/SaverView.swift) 让多块屏幕共用当前画面，分别按宽高缩放比例中的较大值计算裁切区域。例如，5504 × 3072 的原图在 3840 × 2160 的屏幕上约取 5461 × 3072，在 3024 × 1964 的内置屏上约取 4730 × 3072。内置屏会裁掉更多左右边缘。

## Daylight · 日照切换

[Solar.swift](../Core/Solar.swift) reads `apple_desktop:solar` from the HEIC and groups the samples by morning and afternoon. The exporter and location helper use the same [USNO solar equations](https://aa.usno.navy.mil/faq/sun_approx) and altitude thresholds calibrated in Hangzhou. The engine checks the frame each minute and narrows each detected change to the second.

[Solar.swift](../Core/Solar.swift) 读取 HEIC 的 `apple_desktop:solar` 数据，按方位角将采样点分为上午和下午两组。导出程序和定位助手使用同一套 [USNO 太阳位置公式](https://aa.usno.navy.mil/faq/sun_approx)，根据在杭州校准的高度角阈值选图。引擎每分钟检查一次画面，检测到变化后用二分查找确定切换秒数。

| Mode · 模式 | How a scene is selected · 选图逻辑 |
| --- | --- |
| Local · 当前位置 | Use a valid schedule updated within 24 hours, then fall back to Hangzhou. 使用 24 小时内更新的有效定位时间表，缺失时采用杭州日照。 |
| Hangzhou · 杭州 | Calculate locally, then fall back to the six-year calendar and finally the manual schedule. 先在本机计算，再读取六年备用时间表，最后使用手动时间。 |
| Manual · 自定时间 | Compare local minutes with increasing start times. 按本地时钟和递增的起始时间切换。 |
| Fixed · 固定画面 | Render the chosen index. 直接显示选中的画面。 |

[LocationHelper.swift](../LocationHelper/LocationHelper.swift) requests Core Location after the user opts in. It computes an 84-hour window around the current time, writes the schedule and exits. [LocalDaylight.swift](../ScreenSaver/LocalDaylight.swift) reads the schedule from user Application Support. Multiple displays share the same file. Automatic mode checks for refresh at startup and every 30 minutes while running.

用户授权后，[定位程序](../LocationHelper/LocationHelper.swift) 请求 Core Location，在本机计算覆盖此前 36 小时和之后 48 小时的日照时间表，写入后退出。[时间表读取器](../ScreenSaver/LocalDaylight.swift) 读取用户资源库中的同一份文件，供多块屏幕共用。自动模式在启动时按需刷新，持续运行期间每 30 分钟检查一次。
