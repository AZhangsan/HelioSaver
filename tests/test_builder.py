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

    def test_only_original_examples_are_bundled(self):
        files = list(APP.rglob("*.heic"))
        self.assertEqual(sorted(f.name for f in files), [
            "Leifeng-Pagoda.heic", "Louvre-Pyramid.heic", "Sydney-Opera-House.heic"])
        for f in files:
            self.assertEqual(f.read_bytes(), (ROOT / "wallpapers" / f.name).read_bytes())

    def test_language_keys_match(self):
        def keys(file):
            return re.findall(r'^"([^"]+)" = ', file.read_text(), re.MULTILINE)
        for english in ROOT.glob("src/*/Resources/en.lproj/*.strings"):
            chinese = english.parent.parent / "zh-Hans.lproj" / english.name
            self.assertTrue(keys(english))
            self.assertEqual(sorted(keys(english)), sorted(keys(chinese)))
        saver = ROOT / "src/saver"
        used = re.findall(r'HSText\([^,]+, @"([^"]+)"\)', (saver / "Dynamic.m").read_text())
        self.assertEqual(set(used), set(keys(saver / "Resources/en.lproj/Localizable.strings")))


if __name__ == "__main__":
    unittest.main()
