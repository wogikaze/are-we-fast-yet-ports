#!/bin/sh
# Builds ./harness next to this script.
set -eu
cd "$(dirname "$0")"
"${ZIG:-zig}" build-exe -O ReleaseFast -mcpu=baseline \
  --cache-dir .zig-cache -femit-bin=harness src/main.zig
echo "zig $("${ZIG:-zig}" version), -O ReleaseFast" > version
