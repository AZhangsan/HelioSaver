"""Compile the host app, three renderers and the optional daylight components."""
import hashlib
import os
from pathlib import Path
import platform
import plistlib
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "src"
SAVER = SRC / "saver"
SOLAR = SRC / "solar"
LOCATION = SRC / "location"
BUILD = ROOT / "build"
FRAMEWORKS = ("AppKit", "ScreenSaver", "Foundation", "ImageIO", "CoreGraphics", "QuartzCore")
DYNAMIC_DESKTOP = "/System/Library/PrivateFrameworks/DynamicDesktop.framework/Versions/A/DynamicDesktop"
SWIFT = ["xcrun", "swiftc", "-target", platform.machine() + "-apple-macos13", "-parse-as-library"]
EXAMPLES = ("Leifeng-Pagoda", "Sydney-Opera-House", "Louvre-Pyramid")


def run(*args):
    subprocess.run(list(map(str, args)), check=True, cwd=ROOT)


def clang(*args):
    libs = [arg for framework in FRAMEWORKS for arg in ("-framework", framework)]
    run("xcrun", "clang", "-O2", "-fobjc-arc", "-mmacosx-version-min=13.0",
        "-I", SOLAR, "-I", LOCATION, "-I", SAVER, *libs, *args)


def sign(path):
    run("codesign", "--force", "--sign", "-", "--timestamp=none", path)


def runtime_version():
    # Different source revisions may coexist in a single screen saver host.
    digest = hashlib.sha256(Path(__file__).read_bytes())
    for folder in (SAVER, SOLAR, LOCATION):
        for source in sorted(folder.glob("*")):
            if source.suffix in (".m", ".h", ".swift"):
                digest.update(source.read_bytes())
    return digest.hexdigest()[:16]


def compile_solar(work, kit, helpers, module):
    # Have the active Swift compiler write a link description for the system framework.
    run(*SWIFT, "-enable-library-evolution", "-module-name", "DynamicDesktop",
        "-emit-module", "-emit-module-path", work / "DynamicDesktop.swiftmodule",
        "-emit-tbd", "-emit-tbd-path", work / "libDynamicDesktop.tbd",
        "-Xfrontend", "-tbd-install_name", "-Xfrontend", DYNAMIC_DESKTOP,
        SOLAR / "DynamicDesktop.swift")
    swift = SWIFT + ["-O", "-I", work, "-L", work, "-lDynamicDesktop", SOLAR / "Solar.swift"]
    engine = kit / "libHelioSolar.dylib"
    run(*swift, "-module-name", module, "-emit-library", "-Xlinker", "-install_name",
        "-Xlinker", "@rpath/libHelioSolar.dylib", "-o", engine)
    sign(engine)
    calendar = helpers / "HelioCalendar"
    run(*swift, SOLAR / "CalendarCache.swift", "-o", calendar)
    sign(calendar)


def compile_renderers(kit, version, engine):
    classes = ("HSImageView", "HSDynamicView", "HSDaylight", "HSNearby", "HSPanelBackground")
    for count in (1, 3, 5):
        folder = kit / str(count)
        folder.mkdir()
        suffix = f"_{version}_{count}"
        base = ("HSImageView" if count == 1 else "HSDynamicView") + suffix
        sources = [SAVER / "HSImageView.m"]
        if count > 1:
            sources += [SAVER / "Dynamic.m", SOLAR / "HSDaylight.m", LOCATION / "HSNearby.m"]
        flags = [f"-D{cls}={cls}{suffix}" for cls in classes]
        renderer = folder / "libHelioRenderer.dylib"
        clang(*flags, engine, f"-DSCENES={count}", "-dynamiclib", *sources,
              "-install_name", "@loader_path/libHelioRenderer.dylib", "-o", renderer)
        sign(renderer)
        clang("-bundle", f'-DHELIO_BASE_CLASS=@"{base}"', SAVER / "Entry.m", "-o", folder / "HelioSaver")


def assemble(work):
    app = work / "HelioSaver.app"
    contents = app / "Contents"
    resources = contents / "Resources"
    kit = resources / "Kit"
    helpers = contents / "Helpers"
    examples = resources / "Examples"
    for folder in (kit, helpers, examples, contents / "MacOS"):
        folder.mkdir(parents=True)
    shutil.copy2(SRC / "app/Info.plist", contents)
    shutil.copytree(SRC / "app/Resources", resources, dirs_exist_ok=True)
    shutil.copy2(ROOT / "LICENSE", resources)
    for name in EXAMPLES:
        shutil.copyfile(ROOT / "wallpapers" / (name + ".heic"), examples / (name + ".heic"))
    version = runtime_version()
    module = "HelioSolar" + version
    engine = f'-DHELIO_ENGINE_CLASS=@"{module}.SolarEngine"'
    compile_solar(work, kit, helpers, module)
    compile_renderers(kit, version, engine)
    clang(engine, LOCATION / "LocationHelper.m", "-framework", "CoreLocation",
          "-o", kit / "HelioLocation")
    shutil.copytree(LOCATION / "Resources", kit / "LocationStrings")
    shutil.copytree(SAVER / "Resources", kit / "SaverStrings")
    shutil.copy2(LOCATION / "LocationInfo.plist", kit)
    info = plistlib.loads((SAVER / "Info.plist").read_bytes())
    info["HSSolarClass"] = module + ".SolarEngine"
    (kit / "SaverInfo.plist").write_bytes(plistlib.dumps(info))
    icons = work / "HelioSaver.iconset"
    icons.mkdir()
    run("xcrun", "swiftc", ROOT / "scripts/Icon.swift", "-o", work / "draw-icon")
    run(work / "draw-icon", icons)
    run("iconutil", "-c", "icns", icons, "-o", resources / "HelioSaver.icns")
    sources = sorted((SRC / "app").glob("*.swift")) + sorted((SRC / "generator").glob("*.swift"))
    run(*SWIFT, "-O", *sources, "-o", contents / "MacOS/HelioSaver")
    sign(app)
    run("codesign", "--verify", "--deep", "--strict", app)
    target = BUILD / app.name
    if target.exists():
        target.rename(work / "previous.app")
    app.rename(target)


if __name__ == "__main__":
    os.environ["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
    BUILD.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".app-", dir=BUILD) as staging:
        assemble(Path(staging))
