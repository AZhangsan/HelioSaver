#!/bin/bash
set -eu
# Keep the caller's working directory so relative input and output paths work.
root="$(cd "$(dirname "$0")" && pwd)"
exec /usr/bin/python3 "$root/src/generator/cli.py" "$@"
