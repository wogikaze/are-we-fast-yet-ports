#!/bin/sh
# Builds ./harness next to this script.
set -eu
cd "$(dirname "$0")"
exec "${ZIG:-zig}" build-exe -O ReleaseFast -mcpu=baseline \
  --cache-dir .zig-cache -femit-bin=harness src/main.zig
