"""Build and verify a local screen saver without installing it."""
import hashlib
import os
from pathlib import Path
import platform
import plistlib
import re
import shutil
import subprocess
import tempfile
import unicodedata

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "src"
SAVER = SRC / "saver"
SOLAR = SRC / "solar"
LOCATION = SRC / "location"
FRAMEWORKS = ("AppKit", "ScreenSaver", "Foundation", "ImageIO", "CoreGraphics", "QuartzCore")
DYNAMIC_DESKTOP = Path("/System/Library/PrivateFrameworks/DynamicDesktop.framework/Versions/A/DynamicDesktop")


def run(*args, capture=False):
    result = subprocess.run(
        list(map(str, args)), check=True, text=True,
        stdout=subprocess.PIPE if capture else None,
        env=dict(os.environ, PATH="/usr/bin:/bin:/usr/sbin:/sbin"),
    )
    if capture:
        return result.stdout.strip()


def clang(*args):
    libs = [arg for framework in FRAMEWORKS for arg in ("-framework", framework)]
    run("xcrun", "clang", "-O2", "-fobjc-arc", "-mmacosx-version-min=13.0",
        "-I", SOLAR, "-I", LOCATION, "-I", SAVER, *libs, *args)


def sign(path):
    run("codesign", "--force", "--sign", "-", "--timestamp=none", path)


def write_info(template, contents, name, domain, **fields):
    info = plistlib.loads(template.read_bytes())
    info.update(CFBundleName=name, CFBundleDisplayName=name, CFBundleIdentifier=domain, **fields)
    (contents / "Info.plist").write_bytes(plistlib.dumps(info))


def validate_name(value):
    name = unicodedata.normalize("NFC", value.strip())
    if (not 1 <= len(name) <= 40 or name.startswith(".") or name.lower().endswith(".saver")
            or re.search(r"[/\\:\x00-\x1f\x7f]", name)):
        raise ValueError("Use 1–40 characters, without path separators, a leading dot or .saver.")
    return name


def wallpaper_key(name, image):
    digest = hashlib.sha256()
    with image.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    return hashlib.sha256(name.encode() + b"\0" + digest.digest()).hexdigest()[:16]


def inspect(work, image):
    tool = work / "inspect"
    clang(SRC / "generator/Inspect.m", "-o", tool)
    try:
        count = int(run(tool, image, capture=True))
    except subprocess.CalledProcessError as error:
        raise ValueError("ImageIO could not open a valid HEIC file.") from error
    if count not in (1, 3, 5):
        raise ValueError(f"Found {count} images. Choose one still or a 3- or 5-image solar HEIC.")
    return count


def compile_settings(key, count):
    # ScreenSaver can load different bundles into one Objective-C runtime.
    classes = ("HSImageView", "HSDynamicView", "HSDaylight", "HSNearby", "HSPanelBackground")
    return [
        f"-DSCENES={count}",
        f'-DHELIO_DOMAIN=@"local.heliosaver.{key}"',
        f'-DHELIO_ENGINE_CLASS=@"HelioSolar{key}.SolarEngine"',
        *(f"-D{cls}={cls}{key}" for cls in classes),
    ]


def build_helper(contents, name, domain, flags):
    app = contents / "Helpers/HelioLocation.app"
    helper = app / "Contents"
    (helper / "MacOS").mkdir(parents=True)
    purpose = "Calculate local daylight changes for this saver. Coordinates are not stored."
    write_info(LOCATION / "LocationInfo.plist", helper, name + " · HelioSaver", domain + ".location",
               NSLocationUsageDescription=purpose, NSLocationWhenInUseUsageDescription=purpose)
    shutil.copytree(LOCATION / "Resources", helper / "Resources")
    clang(*flags, LOCATION / "LocationHelper.m", "-framework", "CoreLocation",
          "-o", helper / "MacOS/HelioLocation")
    sign(app)


def build_solar(work, contents, image, key):
    # The local SDK does not expose DynamicDesktop. Generate only a link-time
    # description. The plug-in loads the actual implementation from macOS.
    swift = ["xcrun", "swiftc", "-target", platform.machine() + "-apple-macos13", "-parse-as-library"]
    stub = work / "libDynamicDesktop.tbd"
    run(*swift, "-enable-library-evolution", "-module-name", "DynamicDesktop",
        "-emit-module", "-emit-module-path", work / "DynamicDesktop.swiftmodule",
        "-emit-tbd", "-emit-tbd-path", stub, SOLAR / "DynamicDesktop.swift")
    text, changes = re.subn(r"(?m)^install-name:.*$", "install-name: " + str(DYNAMIC_DESKTOP), stub.read_text())
    if changes != 1:
        raise ValueError("Unsupported Swift linker description for DynamicDesktop.")
    stub.write_text(text)
    swift += ["-O", "-I", work, "-L", work, "-lDynamicDesktop", SOLAR / "Solar.swift"]
    engine = contents / "Frameworks/libHelioSolar.dylib"
    engine.parent.mkdir()
    run(*swift, "-module-name", "HelioSolar" + key, "-emit-library", "-Xlinker", "-install_name",
        "-Xlinker", "@rpath/libHelioSolar.dylib", "-o", engine)
    sign(engine)
    run(*swift, SOLAR / "CalendarCache.swift", "-o", work / "cache")
    run(work / "cache", image, contents / "Resources/Hangzhou.plist")


def build(image, name, output):
    name = validate_name(name)
    image = Path(image).expanduser().resolve()
    if image.suffix.lower() != ".heic" or not image.is_file():
        raise ValueError("Choose an existing .heic file.")
    output = Path(output).expanduser().resolve()
    target = output / (name + ".saver")
    for folder in (output, Path.home() / "Library/Screen Savers", Path("/Library/Screen Savers")):
        if os.path.lexists(folder / target.name):
            raise FileExistsError(f"Already exists. Choose another name for {target.name}.")
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".heliosaver-", dir=output) as temp:
        work = Path(temp)
        bundle = work / target.name
        contents = bundle / "Contents"
        resources = contents / "Resources"
        resources.mkdir(parents=True)
        (contents / "MacOS").mkdir()
        embedded = resources / "Wallpaper.heic"
        shutil.copyfile(image, embedded)
        count = inspect(work, embedded)
        key = wallpaper_key(name, embedded)
        flags = compile_settings(key, count)
        domain = "local.heliosaver." + key
        principal = "HSImageView" if count == 1 else "HSDynamicView"
        write_info(SAVER / "Info.plist", contents, name, domain, NSPrincipalClass=principal + key)
        sources = [SAVER / "HSImageView.m"]
        if count > 1:
            print(f"Building a daylight schedule for {count} images…", flush=True)
            sources += [SAVER / "Dynamic.m", SOLAR / "HSDaylight.m", LOCATION / "HSNearby.m"]
            shutil.copytree(SAVER / "Resources", resources, dirs_exist_ok=True)
            build_solar(work, contents, embedded, key)
            build_helper(contents, name, domain, flags)
        clang(*flags, "-bundle", *sources, "-o", contents / "MacOS/HelioSaver")
        print("Checking previews and display sizes…", flush=True)
        clang(*flags, ROOT / "tests/Verify.m", "-o", work / "verify")
        run(work / "verify", bundle, resources)
        sign(bundle)
        run("codesign", "--verify", "--deep", "--strict", bundle)
        if os.path.lexists(target):
            raise FileExistsError(target)
        bundle.rename(target)
    return target
