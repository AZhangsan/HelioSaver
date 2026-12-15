"""Offline tests for the generator, independent of the macOS screen saver host."""
from pathlib import Path
import re
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src/generator"))
import builder


class GeneratorTests(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)
        self.photo = self.root / "test photo.HEIC"
        self.photo.write_bytes(b"input")
        self.output = self.root / "output"

    def test_unicode_and_whitespace(self):
        self.assertEqual(builder.validate_name("  杭州 Cafe\u0301 "), "杭州 Café")

    def test_invalid_names(self):
        for value in ("", " ", ".secret", "../out", "a/b", "a:b", "a\\b", "a\0b", "X.SAVER", "A"*41):
            with self.subTest(name=value), self.assertRaises(ValueError):
                builder.validate_name(value)

    def test_identifier_depends_on_name_and_contents(self):
        initial = builder.wallpaper_key("A", self.photo)
        self.assertEqual(initial, builder.wallpaper_key("A", self.photo))
        self.assertNotEqual(initial, builder.wallpaper_key("B", self.photo))
        self.photo.write_bytes(b"another picture")
        self.assertNotEqual(initial, builder.wallpaper_key("A", self.photo))

    def test_no_build_for_non_heic(self):
        other = self.root / "picture.jpg"
        other.touch()
        with self.assertRaises(ValueError):
            builder.build(other, "Test", self.output)
        self.assertFalse(self.output.exists())

    def test_existing_output_is_preserved(self):
        self.output.mkdir()
        existing = self.output / "Example.saver"
        existing.write_bytes(b"original")
        with self.assertRaises(FileExistsError):
            builder.build(self.photo, "Example", self.output)
        self.assertEqual(existing.read_bytes(), b"original")

    def test_dangling_link_is_preserved(self):
        self.output.mkdir()
        target = self.output / "Link.saver"
        target.symlink_to(self.root / "missing")
        with self.assertRaises(FileExistsError):
            builder.build(self.photo, "Link", self.output)
        self.assertTrue(target.is_symlink())

    def test_unsupported_count_cleans_work_directory(self):
        with patch.object(builder, "clang"), patch.object(builder, "run", return_value="2"):
            with self.assertRaisesRegex(ValueError, "2 images"):
                builder.build(self.photo, "Two", self.output)
        self.assertEqual(list(self.output.iterdir()), [])
        self.assertEqual(self.photo.read_bytes(), b"input")

    def test_language_keys_match(self):
        for english in ROOT.glob("src/*/Resources/en.lproj/*.strings"):
            chinese = english.parent.parent / "zh-Hans.lproj" / english.name
            def keys(file):
                return re.findall(r'^"([^"]+)" = ', file.read_text(), re.MULTILINE)
            self.assertTrue(keys(english))
            self.assertEqual(sorted(keys(english)), sorted(keys(chinese)))
        labels = builder.SAVER / "Resources/en.lproj/Localizable.strings"
        used = re.findall(r'HSText\(@"([^"]+)"\)', (builder.SAVER / "Dynamic.m").read_text())
        self.assertEqual(set(used), set(keys(labels)))


if __name__ == "__main__":
    unittest.main()
