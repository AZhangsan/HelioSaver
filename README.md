# HelioSaver

**English** · [简体中文](README.zh-CN.md) · [Try the demo](#try-the-demo) · [MIT](LICENSE)

Turn a HEIC wallpaper into a native macOS screen saver that follows local daylight and fills each display without stretching the image.

**[Download v0.1.0 for Apple silicon · DMG](https://github.com/AZhangsan/HelioSaver/releases/download/v0.1.0/HelioSaver-0.1.0-arm64.dmg)** · [Release notes and checksum](https://github.com/AZhangsan/HelioSaver/releases/tag/v0.1.0)

![Sydney Opera House at dawn, sunset and night](docs/assets/sydney-daylight.png)

**Sunset over Sydney Harbour, timed to your city.** In Hangzhou, the sails of the Sydney Opera House turn gold as the sun sinks over West Lake. Take your Mac to London with location enabled, and the same scene follows the sun there. On a MacBook and a wide monitor, you'll see the same light and a slightly different view of the harbour.

[Download Sydney Opera House · 4K HEIC](https://raw.githubusercontent.com/AZhangsan/HelioSaver/main/wallpapers/Sydney-Opera-House.heic) · [Browse all three wallpapers](wallpapers/README.md)

Each `.saver` includes a copy of its wallpaper. You can install several, switch between them in System Settings and change your desktop wallpaper independently.

## Quick start

1. Open the [Apple silicon disk image](https://github.com/AZhangsan/HelioSaver/releases/download/v0.1.0/HelioSaver-0.1.0-arm64.dmg) and drag **HelioSaver.app** into **Applications**. If you have the source, [build the app first](#build-from-source).
2. Click **Choose HEIC** or drop a file into the window. You can also pick Sydney Opera House, Leifeng Pagoda or the Louvre Pyramid from **Examples**. Clicking a thumbnail changes the preview. The export keeps all frames.
3. Name your saver, choose a folder and click **Create screen saver**. The default is `~/Downloads/HelioSaver/`. Solar wallpapers take a little longer while the app calculates the daylight schedule.
4. Click **Open installer** or double-click the new `.saver` in Finder. After installation, select it in **System Settings → Screen Saver** and click **Preview**. Enable **Show on all Spaces** to use it on every display. [Apple's settings guide](https://support.apple.com/guide/mac-help/mchlp1227/15.0/mac/15.0)

<img src="docs/assets/app-en.png" width="800" alt="HelioSaver with five scenes of Sydney Harbour and controls for the name and output folder">

## Build from source

Source builds use Xcode Command Line Tools and `/usr/bin/python3` on a Mac. Run `xcode-select --install` if the tools are missing. Extract the source ZIP or clone this repository, then double-click [Build-DMG.command](Build-DMG.command) or run the following command at the repository root.

```sh
make dmg
```

- `build/HelioSaver.app` is a standalone Mac app. Run `make app` to build just the app, or double-click [HelioSaver.command](HelioSaver.command) to build and open it.
- `dist/` contains the disk image and its SHA-256 checksum. The filename includes the version and build architecture, for example `HelioSaver-0.1.0-arm64.dmg`. The app and screen savers target macOS 13 or later. Tested on macOS 15.7.7 on Apple silicon.
- Once you have the app, exporting a saver requires no source tree, Python or Xcode. The default build uses an ad hoc signature and has no Developer ID signature or Apple notarization. macOS may block downloaded copies on other Macs.

## Try the demo

The command line and the app use the same generator. From the repository root, build the Sydney Harbour saver and open the installer.

```sh
./HelioSaver.command "wallpapers/Sydney-Opera-House.heic" "Sydney Harbour" ./build/savers
open "build/savers/Sydney Harbour.saver"
```

Select **Sydney Harbour → Options → Daylight · My location** and click **Allow location**. To use the same scene on your desktop, choose the same HEIC as a dynamic wallpaper in System Settings.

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

The HEIC maps the sun's position to a scene. On December 15, 2026 in Hangzhou, the Sydney Harbour saver switches to Dusk at 17:09 and Night at 17:47. The times change with the date and location.

<img src="docs/assets/sydney-options-en.png" width="604" alt="Sydney Harbour settings showing five scenes from dawn to night and the start time for each in Hangzhou">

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

<details>
<summary>Generate the Ridge examples from Swift</summary>

![Ridge Solar at dawn, in daylight and at night](docs/assets/ridge.png)

```sh
make demo
open "build/savers/Ridge Solar.saver"
```

[MakeWallpaper.swift](examples/MakeWallpaper.swift) draws a landscape and writes two HEIC files to `build/examples/`. The build produces **Ridge.saver** for a still and **Ridge Solar.saver** for daylight changes. In Ridge Solar the warm sky appears twice a day, so the first scene has two start times.

<img src="docs/assets/options-en.png" width="604" alt="Ridge Solar settings with two start times for the first scene">

</details>

```sh
make test      # Check export, input validation and localized resources
make verify    # Also test 1, 3 and 5 frames, dual displays and multiple savers
```

The checks exercise single and dual displays, scene selection, previews, signatures and local schedules using fixed test locations. They do not install a saver or request your location.

| Directory | Responsibility |
| --- | --- |
| [src/app](src/app/) | SwiftUI window, file picker, preview and CLI entry point |
| [src/generator](src/generator/) | Swift HEIC inspection, bundle assembly and signing |
| [scripts](scripts/) | Compile app and saver components, draw the icon and package the DMG |
| [src/saver](src/saver/) | Shared renderer, dynamic settings and translations |
| [src/solar](src/solar/) | Swift daylight queries and Hangzhou calendar |
| [src/location](src/location/) | Optional location helper and schedule reader |
| [wallpapers](wallpapers/) | Three original 4K solar HEIC files |
| [examples](examples/) · [tests](tests/) | Original sample generator and validation |

[Contributing](CONTRIBUTING.md) · [Release notes](CHANGELOG.md) · [MIT license](LICENSE)

The license covers the project's source and original examples. Wallpapers you supply retain their own terms.
