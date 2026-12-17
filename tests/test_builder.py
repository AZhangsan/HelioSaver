"""Exercise the native exporter through the same entry point as the app."""
import hashlib
import os
from pathlib import Path
import plistlib
import re
import subprocess
import tempfile
import unittest
import unicodedata

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "build/HelioSaver.app"
EXEC = APP / "Contents/MacOS/HelioSaver"


class GeneratorTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        fixtures = tempfile.TemporaryDirectory()
        cls.addClassCleanup(fixtures.cleanup)
        cls.images = Path(fixtures.name)
        tool = cls.images / "fixtures"
        subprocess.run(["xcrun", "swiftc", ROOT / "tests/Fixtures.swift", "-o", tool], check=True)
        subprocess.run([tool, cls.images], check=True)

    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)
        self.photo = self.images / "frame 1.HEIC"
        self.output = self.root / "导出 folder"

    def export(self, name, image=None, success=False):
        args = [EXEC, "--build", image or self.photo, name, self.output]
        result = subprocess.run(args, text=True, capture_output=True,
                                env=dict(os.environ, DEVELOPER_DIR=str(self.root / "no-toolchain")))
        if success:
            self.assertEqual(result.returncode, 0, result.stderr)
            return Path(result.stdout.splitlines()[-1])
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertFalse(list(self.output.glob(".heliosaver-*")))

    def test_default_output_in_user_application_support(self):
        # 使用独立的用户目录，避免把测试屏保写到真实的应用数据目录。
        env = dict(os.environ, HOME=str(self.root), CFFIXED_USER_HOME=str(self.root))
        result = subprocess.run([EXEC, "--build", self.photo, self.root.name],
                                text=True, capture_output=True, env=env, check=True)
        folder = self.root / "Library/Application Support/HelioSaver"
        target = folder / (self.root.name + ".saver")
        self.assertEqual(Path(result.stdout.splitlines()[-1]).resolve(), target.resolve())
        self.assertTrue((target / "Contents/Resources/Wallpaper.heic").is_file())

    def test_unicode_and_whitespace(self):
        target = self.export("  杭州 Cafe\u0301 ", success=True)
        self.assertEqual(unicodedata.normalize("NFC", target.name), "杭州 Café.saver")
        info = plistlib.loads((target / "Contents/Info.plist").read_bytes())
        self.assertEqual(info["CFBundleDisplayName"], "杭州 Café")
        photo = target / "Contents/Resources/Wallpaper.heic"
        self.assertEqual(photo.read_bytes(), self.photo.read_bytes())
        self.assertFalse((target / "Contents/Helpers").exists())

    def test_invalid_names(self):
        for value in ("", " ", ".secret", "../out", "a/b", "a:b", "a\\b", "x\ny", "X.SAVER", "A"*41):
            with self.subTest(name=value):
                self.export(value)
        self.assertFalse(self.output.exists())

    def test_identifier_matches_legacy_cli(self):
        for name in ("Alpha", "Beta"):
            target = self.export(name, success=True)
            info = plistlib.loads((target / "Contents/Info.plist").read_bytes())
            digest = hashlib.sha256(self.photo.read_bytes()).digest()
            expected = hashlib.sha256(name.encode() + b"\0" + digest).hexdigest()[:16]
            self.assertEqual(info["CFBundleIdentifier"], "local.heliosaver." + expected)
            self.assertEqual(info["NSPrincipalClass"], "HSWallpaper_" + expected)

    def test_no_build_for_non_heic(self):
        other = self.root / "picture.jpg"
        other.touch()
        self.export("Test", other)
        self.assertFalse(self.output.exists())

    def test_invalid_heic(self):
        bad = self.root / "invalid.heic"
        bad.write_bytes(b"invalid")
        self.export("Test", bad)
        self.assertFalse(list(self.output.iterdir()))

    def test_existing_output_is_preserved(self):
        self.output.mkdir()
        existing = self.output / "Example.saver"
        existing.write_bytes(b"original")
        self.export("Example")
        self.assertEqual(existing.read_bytes(), b"original")

    def test_dangling_link_is_preserved(self):
        self.output.mkdir()
        target = self.output / "Link.saver"
        target.symlink_to(self.root / "missing")
        self.export("Link")
        self.assertTrue(target.is_symlink())

    def test_unsupported_count_cleans_work_directory(self):
        self.export("Two", self.images / "frame 2.HEIC")
        self.assertFalse(list(self.output.iterdir()))

    def test_missing_solar_data(self):
        self.export("Not solar", self.images / "frame 3.HEIC")
        self.assertFalse(list(self.output.iterdir()))

    def test_macos_15_arm64_build(self):
        contents = APP / "Contents"
        kit = contents / "Resources/Kit"
        for path in (contents / "Info.plist", kit / "SaverInfo.plist", kit / "LocationInfo.plist"):
            with self.subTest(plist=path.name):
                info = plistlib.loads(path.read_bytes())
                self.assertEqual(info["LSMinimumSystemVersion"], "15.0")

        for binary in (EXEC, contents / "Helpers/HelioCalendar", kit / "HelioLocation",
                       kit / "SaverEntry", kit / "libHelioRenderer.dylib", kit / "libHelioSolar.dylib"):
            with self.subTest(component=binary.name):
                archs = subprocess.check_output(["lipo", "-archs", binary], text=True)
                self.assertEqual(archs.split(), ["arm64"])
                build = subprocess.check_output(["xcrun", "vtool", "-show-build", binary], text=True)
                self.assertRegex(build, r"(?m)^\s*minos\s+15\.0(?:\.0)?$")

    def test_portable_solar_dependencies(self):
        paths = ["Helpers/HelioCalendar", "Resources/Kit/libHelioSolar.dylib",
                 "Resources/Kit/HelioLocation", "MacOS/HelioSaver"]
        for item in paths:
            with self.subTest(component=item):
                deps = subprocess.check_output(["otool", "-L", APP / "Contents" / item])
                self.assertNotIn(b"DynamicDesktop", deps)

    def test_sydney_hangzhou_schedule(self):
        image = ROOT / "wallpapers/Sydney-Opera-House.heic"
        bundle = self.export(self.root.name, image, success=True)
        days = plistlib.loads((bundle / "Contents/Resources/Hangzhou.plist").read_bytes())
        self.assertIn(len(days), (2190, 2191, 2192))
        for row in days.values():
            self.assertEqual(row[0][0], 0)
            self.assertEqual([index for _, index in row], [4, 0, 1, 2, 3, 4])
            self.assertTrue(all(0 <= previous[0] < current[0] < 86400
                                for previous, current in zip(row, row[1:])))
        # Reference times on macOS 15.7.7, 2026-12-16 in Hangzhou.
        if "1797350400" in days:
            expected = [0, 22638, 30582, 55055, 61779, 64049]
            for (start, _), reference in zip(days["1797350400"], expected):
                self.assertLessEqual(abs(start - reference), 60)

    def test_only_original_examples_are_bundled(self):
        files = list(APP.rglob("*.heic"))
        self.assertEqual(sorted(f.name for f in files), [
            "Leifeng-Pagoda.heic", "Louvre-Pyramid.heic", "Sydney-Opera-House.heic"])
        for f in files:
            self.assertEqual(f.read_bytes(), (ROOT / "wallpapers" / f.name).read_bytes())

    def test_language_keys_match(self):
        def keys(file):
            return re.findall(r'^"([^"]+)" = ', file.read_text(), re.MULTILINE)
        resources = [file for module in ("MacApp", "ScreenSaver", "LocationHelper")
                     for file in (ROOT / module).glob("Resources/en.lproj/*.strings")]
        self.assertEqual(len(resources), 4)
        for english in resources:
            chinese = english.parent.parent / "zh-Hans.lproj" / english.name
            self.assertTrue(keys(english))
            self.assertEqual(sorted(keys(english)), sorted(keys(chinese)))
        saver = ROOT / "ScreenSaver"
        used = re.findall(r'text\("([^"]+)"\)', (saver / "OptionsView.swift").read_text())
        self.assertEqual(set(used), set(keys(saver / "Resources/en.lproj/Localizable.strings")))


if __name__ == "__main__":
    unittest.main()
