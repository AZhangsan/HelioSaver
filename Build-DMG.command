#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
/usr/bin/make dmg
/usr/bin/open "$PWD/dist"
