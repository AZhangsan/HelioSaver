# HelioSaver

**English** · [简体中文](README.zh-CN.md) · [Try the demo](#try-the-demo) · [MIT](LICENSE)

Turn a HEIC wallpaper into a native macOS screen saver. Each display gets its own proportional crop, and a solar wallpaper can follow daylight as you travel.

![The three scenes in the Ridge Solar example, shown at dawn, in daylight and at night](docs/assets/ridge.png)

HelioSaver builds one self-contained `.saver` per wallpaper. Install several, switch between them in System Settings, and keep the original files wherever you like. Changing your desktop wallpaper later leaves the selected saver in place.

## Quick start

Use a Mac with **Xcode Command Line Tools** and Python 3.9 or later at `/usr/bin/python3`. The build targets macOS 13 or later and the architecture of the Mac running the command. Tested on **macOS 15.7.7, Apple silicon**. If the tools are missing, run `xcode-select --install`.

1. Download the source ZIP from GitHub or clone this repository. Keep the extracted folder together.
2. Double-click **[HelioSaver.command](HelioSaver.command)** in Finder. Choose a HEIC file and give the saver a name.
3. Finder selects the finished bundle in `~/Downloads/HelioSaver/`. Double-click it and install for the current user.
4. In **System Settings → Screen Saver**, select your saver and click **Preview**. Enable **Show on all Spaces** to use it on every display. [Apple's settings guide](https://support.apple.com/guide/mac-help/mchlp1227/15.0/mac/15.0)

The command builds and signs the bundle locally. Installation stays under your control. If Finder cannot run the launcher, open Terminal in the project folder and run `bash HelioSaver.command`.

## Try the demo

No wallpaper collection needed. In a fresh checkout, run the following from the repository root.

```sh
make demo
open "build/savers/Ridge Solar.saver"
```

[The example script](examples/MakeWallpaper.swift) draws a landscape and writes two original HEIC files under `build/examples/`. The generator creates **Ridge.saver** for a still and **Ridge Solar.saver** for daylight changes. The second command starts the installer for the dynamic example.

To build a saver from your own wallpaper, supply the input, a display name and an optional output folder.

```sh
./HelioSaver.command "$HOME/Pictures/Lake.heic" "Lake at Dusk" ./build/savers
```

The result is `build/savers/Lake at Dusk.saver`. An existing output or installed saver with the same name is protected. Use a different name or move the previous copy first.

## Which HEIC files work?

| Input | Result |
| --- | --- |
| Single-image HEIC | A still that fills the display. No location helper. |
| Three or five images with solar metadata recognized by macOS | Local daylight, Hangzhou daylight, custom times or a fixed scene. |
| Light/dark pairs, clock-only files, other image counts | Unsupported. The generator stops before installation. |

The solar mode reads the wallpaper's own mapping from sun position to scene. A picture can appear more than once in a day. In this example, the same warm sky appears in the morning and again before sunset.

<img src="docs/assets/options-en.png" width="604" alt="Ridge Solar settings showing two start times for the warm scene and an optional location button">

- **Daylight · My location** — Click **Allow location** in Options. Without a recent local schedule, the saver uses Hangzhou. To match your desktop, select the same dynamic HEIC for both. Location refresh times can differ slightly.
- **Daylight · Hangzhou** — Follows the sun in Hangzhou, China, without requesting the Mac's position.
- **Custom schedule** — Set one increasing local start time per scene. For three images, try `06:00`, `08:00` and `18:00`. The night scene stays up until 06:00 the next day.
- **Always show** — Keep one scene on every display.

## Displays, privacy and removal

**Displays.** A 16:9 monitor and a taller MacBook display show the same scene with different crops. The saver recalculates the crop from each view's bounds, including when a monitor is disconnected. It leaves the display resolution unchanged. Centering is the default. Dynamic savers also offer a left-biased crop. Borders already in an image remain part of the picture.

**Privacy.** With permission, a short-lived Core Location helper computes the local schedule on your Mac. It stores transition times, frame numbers and refresh status in `~/Library/Application Support/local.heliosaver.<id>/Sunlight.plist`. It does not write your coordinates. Each bundle contains an exact copy of the source HEIC, including any embedded metadata. Share the generator or a sample you created if your image is private.

**Compatibility.** Solar mode uses Apple's private `DynamicDesktop` framework. Its interface can change with macOS updates. Each dynamic bundle includes six calendar years of fallback schedules for Hangzhou. Still images use ImageIO and ScreenSaver independently of that framework. [Architecture and fallback behavior](docs/architecture.md)

**Removal.** Select another saver, close System Settings and remove the installed copy from `~/Library/Screen Savers/`. You can also remove its matching schedule folder. Deleting the installer in Downloads leaves the installed copy intact.

## Development

```sh
make test      # Python unit tests
make verify    # Unit tests plus native builds in a temporary directory
```

The checks exercise single and dual displays, scene selection, previews, signatures and local schedules using fixed test locations. They do not install a saver or request your location.

| Directory | Responsibility |
| --- | --- |
| [src/generator](src/generator/) | File picker, CLI, HEIC inspection, build and signing |
| [src/saver](src/saver/) | Shared renderer, dynamic settings and translations |
| [src/solar](src/solar/) | Swift daylight queries and Hangzhou calendar |
| [src/location](src/location/) | Optional location helper and schedule reader |
| [examples](examples/) · [tests](tests/) | Original sample generator and validation |

[Contributing](CONTRIBUTING.md) · [Release notes](CHANGELOG.md) · [MIT license](LICENSE)

The license covers the project's source and original examples. Wallpapers you supply retain their own terms.
