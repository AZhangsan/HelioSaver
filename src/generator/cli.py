"""Finder and command-line entry points for HelioSaver."""
import argparse
from pathlib import Path
import subprocess
import sys

from builder import build

OUTPUT = Path.home() / "Downloads/HelioSaver"


def ask(script, *values):
    result = subprocess.run(
        ["/usr/bin/osascript", "-e", "on run argv\n" + script + "\nend run", *map(str, values)],
        capture_output=True, text=True,
    )
    if result.returncode:
        if "-128" in result.stderr:
            raise SystemExit(0)
        raise ValueError(result.stderr)
    return result.stdout.rstrip("\n")


def select():
    image = Path(ask('''activate
set pic to choose file with prompt "选择 HEIC 壁纸 · Choose a wallpaper" of type {"public.heic", "heic"}
return POSIX path of pic'''))
    name = ask('''activate
set answerDialog to display dialog "屏保名称 · Screen saver name" default answer (item 1 of argv) with title "HelioSaver"
return text returned of answerDialog''', image.stem[:40])
    return image, name


def main(argv):
    gui = not argv
    parser = argparse.ArgumentParser(prog="HelioSaver.command",
                                     description="Build a macOS screen saver from a HEIC wallpaper.")
    parser.add_argument("image", type=Path, help="Still or solar .heic file")
    parser.add_argument("name", help="Display name without the .saver extension")
    parser.add_argument("output", type=Path, nargs="?", default=OUTPUT, help="Default ~/Downloads/HelioSaver")
    if sys.platform != "darwin" and not {"--help", "-h"}.intersection(argv):
        parser.error("HelioSaver requires macOS.")
    try:
        if gui:
            image, name = select()
            output = OUTPUT
        else:
            args = parser.parse_args(argv)
            image, name, output = args.image, args.name, args.output
        result = build(image, name, output)
        print("已生成 · Built", result)
        if gui:
            subprocess.run(["/usr/bin/open", "-R", str(result)])
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        reason = ("请查看终端报错 · See Terminal for details."
                  if isinstance(error, subprocess.CalledProcessError) else str(error))
        print("HelioSaver —", reason, file=sys.stderr)
        if gui:
            ask('activate\ndisplay alert "HelioSaver" message (item 1 of argv)', reason)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
