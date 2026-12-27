#!/bin/sh
# Builds ./harness next to this script; callable from any directory.
set -eu
dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
rustc --edition=2021 -C opt-level=3 -o "$dir/harness" "$dir/src/main.rs"
echo "$(rustc --version), -C opt-level=3" > "$dir/version"
