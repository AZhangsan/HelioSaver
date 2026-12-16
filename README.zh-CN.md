# HelioSaver

[English](README.md) · **简体中文** · [运行示例](#运行示例) · [MIT 许可证](LICENSE)

将 HEIC 壁纸制作成 macOS 原生屏保，随当地日照切换画面，在每台显示器上等比例铺满。

![悉尼歌剧院的清晨、傍晚和夜晚](docs/assets/sydney-daylight.png)

**在杭州看悉尼港的日落。** 当夕阳落向西湖，屏幕上悉尼歌剧院的帆形屋顶也染上了金色。允许定位后，带着 Mac 去伦敦，同一张壁纸就会跟随伦敦的日照切换。MacBook 内置屏和外接宽屏显示同一时刻的海港，宽屏能多看到两侧的景色。

[下载悉尼歌剧院 · 4K HEIC](https://raw.githubusercontent.com/AZhangsan/HelioSaver/main/wallpapers/Sydney-Opera-House.heic) · [浏览全部三款壁纸](wallpapers/README.md)

每个 `.saver` 都内置一份壁纸。你可以同时安装多款屏保，在系统设置中切换。移动源文件或更换桌面壁纸后，已安装的屏保仍可独立使用。

## 快速开始

需要一台 Mac、**Xcode 命令行工具**和 `/usr/bin/python3` 提供的 Python 3.9 或更高版本。编译目标为 macOS 13 及以上版本，生成的插件适配本机架构。已在 **macOS 15.7.7、Apple 芯片**上测试。缺少命令行工具时，先运行 `xcode-select --install`。

1. 从 GitHub 下载源码 ZIP 并解压，或克隆仓库。保留完整项目目录。
2. 在访达中双击 **[HelioSaver.command](HelioSaver.command)**，选择 HEIC 壁纸，为屏保取名。要试用上图中的场景，选择 `wallpapers/Sydney-Opera-House.heic`，名称填 `Sydney Harbour`。
3. 完成后，访达会选中 `~/Downloads/HelioSaver/` 下的安装包。双击该文件，选择仅为当前用户安装。
4. 进入**系统设置 → 屏幕保护程序**，选择新屏保并点「预览」。需要多屏同显时，打开「在所有空间中显示」。[Apple 设置说明](https://support.apple.com/zh-cn/guide/mac-help/mchlp1227/15.0/mac/15.0)

工具在本机编译和签名，安装由你确认。如果无法双击启动，在项目根目录打开终端，运行 `bash HelioSaver.command`。

## 运行示例

在项目根目录运行以下命令，生成悉尼歌剧院屏保并打开安装界面。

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
| 含 3 幅或 5 幅画面，且 macOS 能识别其太阳位置规则的 HEIC | 可选当前位置日照、杭州日照、自定时间或固定画面 |
| 仅含浅色和深色两幅图、仅按时钟切换或画面数量不符 | 暂不支持，工具会停止生成 |

日照模式根据 HEIC 中记录的太阳位置选择画面。以 2026 年 12 月 15 日的杭州为例，悉尼港在 17:09 进入暮色，17:47 切换为夜景。日期和地点变化时，面板中的切换时间也会随之调整。

<img src="docs/assets/sydney-options-zh.png" width="604" alt="悉尼港屏保设置，列出从清晨到夜晚的五幅画面及其在杭州的切换时间">

- **随日照切换 · 当前位置**　打开「选项」，点「允许定位」。没有可用的本地时间表时，默认采用杭州日照。如需和桌面同步，两边选用同一份动态 HEIC。定位刷新时间不同，切换时刻可能略有差异。
- **随日照切换 · 杭州**　固定按杭州的太阳位置切换，无需请求 Mac 定位。
- **自定切换时间**　按本地时间为每幅画面设置一个递增的开始时刻。例如三幅图设为 `06:00`、`08:00`、`18:00`，夜景将持续到次日 06:00。
- **固定显示**　所有显示器全天使用选中的一幅画面。

## 多显示器、隐私与卸载

**多显示器。** 16:9 外接屏与比例较窄的 MacBook 内置屏会显示同一场景，左右取景范围略有差异。屏保根据当前视图尺寸重新裁切，拔掉外接屏后内置屏仍能单独铺满，系统分辨率保持不变。默认居中裁切，动态屏保可以关闭居中以保留更多左侧画面。原图自带的黑边仍属于图片内容。

**隐私。** 获得授权后，定位程序通过 Core Location 获取位置，在本机计算切换时间并退出。`~/Library/Application Support/local.heliosaver.<id>/Sunlight.plist` 保存切换时刻、画面编号和更新状态，不写入经纬度。安装包中包含完整 HEIC 原图及其元数据。分享项目时可直接使用自带示例，避免公开私人照片。

**兼容性。** 日照模式依赖 macOS 的非公开框架 `DynamicDesktop`，系统更新可能改变接口。每份动态屏保内置从生成当年起六个自然年的杭州备用时间表。静态屏保通过 ImageIO 和 ScreenSaver 工作，无需日照框架。[查看架构与回退规则](docs/architecture.md)

**卸载。** 先切换到其他屏保，退出系统设置，再删除 `~/Library/Screen Savers/` 下对应的 `.saver`。如需清理时间表，可一并删除对应的数据目录。删除下载目录里的安装包不会影响已安装的屏保。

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
make test      # 运行 Python 单元测试
make verify    # 运行单元测试，在临时目录构建并验证两份示例
```

测试覆盖单屏和双屏渲染、选图、预览、签名及固定测试地点的日照计算。测试不会安装屏保，也不会请求 Mac 的实际位置。

| 目录 | 职责 |
| --- | --- |
| [src/generator](src/generator/) | 文件选择、命令行、HEIC 检查、编译和签名 |
| [src/saver](src/saver/) | 共用渲染逻辑、动态设置面板和双语资源 |
| [src/solar](src/solar/) | Swift 日照查询和杭州备用时间表 |
| [src/location](src/location/) | 可选定位程序和时间表读取 |
| [wallpapers](wallpapers/) | 三份原创 4K 日照动态 HEIC 壁纸 |
| [examples](examples/) · [tests](tests/) | 原创示例生成器和测试 |

[参与开发](CONTRIBUTING.md) · [版本记录](CHANGELOG.md) · [MIT 许可证](LICENSE)

许可证适用于项目源码和原创示例。自行导入的壁纸按其原有授权使用。
