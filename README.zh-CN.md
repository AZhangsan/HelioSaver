# HelioSaver

[English](README.md) · **简体中文** · [运行示例](#运行示例) · [MIT 许可证](LICENSE)

将 HEIC 壁纸制作成 macOS 原生屏保，随当地日照切换画面，在每台显示器上等比例铺满。

**[下载 v0.1.2 · Apple 芯片版 DMG](https://github.com/AZhangsan/HelioSaver/releases/download/v0.1.2/HelioSaver-0.1.2-build4-arm64.dmg)** · [SHA-256 校验文件](https://github.com/AZhangsan/HelioSaver/releases/download/v0.1.2/HelioSaver-0.1.2-build4-arm64.dmg.sha256) · [发布说明](https://github.com/AZhangsan/HelioSaver/releases/tag/v0.1.2)

适用于搭载 Apple 芯片且运行 macOS 15.0 或更高版本的 Mac。

![悉尼歌剧院的清晨、傍晚和夜晚](docs/assets/sydney-daylight.png)

**在杭州看悉尼港的日落。** 当夕阳落向西湖，屏幕上悉尼歌剧院的帆形屋顶也染上了金色。允许定位后，带着 Mac 去伦敦，同一张壁纸就会跟随伦敦的日照切换。MacBook 内置屏和外接宽屏显示同一时刻的海港，宽屏能多看到两侧的景色。

[下载悉尼歌剧院 · 4K HEIC](https://raw.githubusercontent.com/AZhangsan/HelioSaver/main/wallpapers/Sydney-Opera-House.heic) · [浏览全部三款壁纸](wallpapers/README.md)

每个 `.saver` 都内置一份壁纸。你可以同时安装多款屏保，在系统设置中切换。移动源文件或更换桌面壁纸后，已安装的屏保仍可独立使用。

## 快速开始

1. 打开 [Apple 芯片版 DMG](https://github.com/AZhangsan/HelioSaver/releases/download/v0.1.2/HelioSaver-0.1.2-build4-arm64.dmg)，把 **HelioSaver.app** 拖入「应用程序」并打开。只有源码时，可按下面的[打包步骤](#从源码打包)生成应用。
2. 点「选择 HEIC」或把文件拖入窗口。也可以从「示例壁纸」选择悉尼歌剧院、雷峰塔或卢浮宫。点击缩略图只会改变预览，导出时保留整份 HEIC。
3. 输入屏保名称，确认输出位置，点「生成屏保」。默认保存到 `~/Library/Application Support/HelioSaver/`，可点「更改…」选择其他目录。动态壁纸会在本机计算日照时间表。
4. 完成后点「打开安装程序」，或在访达中双击生成的 `.saver`。安装后到**系统设置 → 屏幕保护程序**选择并预览。多屏同显时可打开「在所有空间中显示」。[Apple 设置说明](https://support.apple.com/zh-cn/guide/mac-help/mchlp1227/15.0/mac/15.0)

点输出路径下方的「在访达里显示」，生成前会打开输出目录，生成后会选中新生成的 `.saver` 文件。

<img src="docs/assets/app-zh.png" width="800" alt="HelioSaver 中文界面，左边预览悉尼歌剧院五个时段，右边设置屏保名称与输出位置">

## 从源码打包

项目使用 Xcode 26.3、Swift 6.2.4 编译器和 Swift 6 语言模式。应用和导出的屏保均以 macOS 15.0 为最低系统版本，仅支持 ARM64。

1. 在 Xcode 中打开 [HelioSaver.xcodeproj](HelioSaver.xcodeproj/)。
2. 点击顶部工具栏中的方案名，选择 **HelioSaver DMG**，运行目标选 **My Mac**。也可以从 **Product → Scheme** 菜单切换方案。
3. 选择 **Product → Build**（**⌘B**）。该方案会构建 Release 版应用，制作并校验磁盘映像。
4. 看到 **Build Succeeded** 后，在访达中打开项目根目录下的 `dist/`。本版生成 `HelioSaver-0.1.2-build4-arm64.dmg` 和同名的 `.dmg.sha256` 校验文件。

双击 [Build-DMG.command](Build-DMG.command) 或运行 `make dmg` 会调用同一套 Xcode 打包流程。发布新版本时，在 [Build.xcconfig](scripts/Build.xcconfig) 中设置版本号 `MARKETING_VERSION` 并递增构建号 `CURRENT_PROJECT_VERSION`。使用相同版本号和构建号重新打包会替换同名文件。

- 调试或测试时，切换到 **HelioSaver** 方案，按 **⌘R** 运行应用，按 **⌘U** 运行单元测试。
- 单独构建应用可运行 `make app`，输出为 `build/HelioSaver.app`。双击 [HelioSaver.command](HelioSaver.command) 可构建并打开应用。
- 安装应用后，导出屏保无需项目源码、Python 或 Xcode。默认构建使用本地临时签名，未做 Developer ID 签名或 Apple 公证。其他 Mac 打开下载的应用时可能出现安全提示。

## 运行示例

命令行和图形界面使用相同的生成器。在项目根目录执行以下命令，生成悉尼歌剧院屏保并打开安装界面。

```sh
./HelioSaver.command "wallpapers/Sydney-Opera-House.heic" "Sydney Harbour" ./build/savers
open "build/savers/Sydney Harbour.saver"
```

安装后，在「屏幕保护程序」中选择 **Sydney Harbour → 选项 → 随日照切换 · 当前位置**，点「允许定位」。如果希望桌面和屏保显示相同的景色，在系统设置的「墙纸」中选择同一份 HEIC，并启用动态模式。

要换成自己的壁纸，依次传入文件路径、屏保名称和可选的输出目录。

```sh
./HelioSaver.command "$HOME/Pictures/西湖.heic" "西湖晚霞" ./build/savers
```

生成结果为 `build/savers/西湖晚霞.saver`。如果输出目录或已安装的屏保中存在同名项目，请换一个名称，或先移走旧版本。

## 支持哪些 HEIC 文件

| 输入文件 | 生成效果 |
| --- | --- |
| 单张静态 HEIC | 等比例铺满屏幕，安装包不含定位程序 |
| 含 3 幅或 5 幅画面及有效日照数据的 HEIC | 可选当前位置日照、杭州日照、自定时间或固定画面 |
| 仅含浅色和深色两幅图、仅按时钟切换或画面数量不符 | 暂不支持，工具会停止生成 |

日照模式根据 HEIC 中记录的太阳位置选择画面。以 2026 年 12 月 15 日的杭州为例，悉尼港在 17:09 进入暮色，17:47 切换为夜景。日期和地点变化时，面板中的切换时间也会随之调整。

<img src="docs/assets/sydney-options-zh.png" width="604" alt="悉尼港屏保设置，列出从清晨到夜晚的五幅画面及其在杭州的切换时间">

- **随日照切换 · 当前位置**　打开「选项」，点「允许定位」。没有可用的本地时间表时，默认采用杭州日照。使用同一份 HEIC 时，屏保和桌面的切换时刻仍可能有差异，高纬度地区也可能显示不同画面。
- **随日照切换 · 杭州**　固定按杭州的太阳位置切换，无需请求 Mac 定位。
- **自定切换时间**　按本地时间为每幅画面设置一个递增的开始时刻。例如三幅图设为 `06:00`、`08:00`、`18:00`，夜景将持续到次日 06:00。
- **固定显示**　所有显示器全天使用选中的一幅画面。

## 多显示器、隐私与卸载

**多显示器。** 16:9 外接屏与比例较窄的 MacBook 内置屏会显示同一场景，左右取景范围略有差异。屏保根据当前视图尺寸重新裁切，拔掉外接屏后内置屏仍能单独铺满，系统分辨率保持不变。默认居中裁切，动态屏保可以关闭居中以保留更多左侧画面。原图自带的黑边仍属于图片内容。

**隐私。** 获得授权后，定位程序通过 Core Location 获取位置，在本机计算切换时间并退出。`~/Library/Application Support/local.heliosaver.<id>/Sunlight.plist` 保存切换时刻、画面编号和更新状态，不写入经纬度。安装包中包含完整 HEIC 原图及其元数据。分享项目时可直接使用自带示例，避免公开私人照片。

**日照与升级。** 从 v0.1.1 起，HelioSaver 在本机计算太阳位置。每份动态屏保都内置六个自然年的杭州备用时间表。原有屏保要使用新算法，请用新版重新生成并安装。[查看架构与回退规则](docs/architecture.md)

**卸载。** 先切换到其他屏保，退出系统设置，再删除 `~/Library/Screen Savers/` 下对应的 `.saver`。如需清理时间表，可一并删除对应的数据目录。删除输出目录里的安装包不会影响已安装的屏保。

## 开发与测试

<details>
<summary>用 Swift 生成 Ridge 山景示例</summary>

![Ridge Solar 示例中的清晨、白天和夜晚](docs/assets/ridge.png)

```sh
make demo
open "build/savers/Ridge Solar.saver"
```

[示例脚本](examples/MakeWallpaper.swift) 绘制山景，在 `build/examples/` 中生成两份 HEIC。工具随后生成静态屏保 **Ridge.saver** 和日照屏保 **Ridge Solar.saver**。这款日照屏保的暖色天空在清晨和傍晚各出现一次，因此「画面一」下方有两个切换时刻。

<img src="docs/assets/options-zh.png" width="604" alt="Ridge Solar 屏保选项，画面一有两个切换时刻">

</details>

```sh
make test      # 验证导出、输入校验和双语资源
make verify    # 额外验证 1、3、5 幅 HEIC、双屏和多款屏保共存
```

测试覆盖单屏和双屏渲染、选图、预览、签名及固定测试地点的日照计算。测试不会安装屏保，也不会请求 Mac 的实际位置。

| 目录 | 职责 |
| --- | --- |
| [MacApp](MacApp/) | SwiftUI 主窗口、状态管理、HEIC 预览、命令行入口和屏保导出 |
| [Core](Core/) | 日照计算、杭州备用日历和定位时间表格式 |
| [ScreenSaver](ScreenSaver/) | 屏保入口、画面渲染、SwiftUI 设置面板和时间表读取 |
| [LocationHelper](LocationHelper/) | Core Location 授权、定位与时间表写入 |
| [scripts](scripts/) | Xcode 构建配置、组件嵌入、图标与 DMG 制作 |
| [wallpapers](wallpapers/) | 三份原创 4K 日照动态 HEIC 壁纸 |
| [examples](examples/) · [tests](tests/) | 原创示例生成器和测试 |

[参与开发](CONTRIBUTING.md) · [版本记录](CHANGELOG.md) · [MIT 许可证](LICENSE)

许可证适用于项目源码和原创示例。自行导入的壁纸按其原有授权使用。
