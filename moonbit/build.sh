#!/bin/sh
# Builds ./harness. rap.mbt is generated from rap.json on every build.
set -eu
dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PATH="$PATH:$HOME/.moon/bin"
{
  printf '///|\nlet rap_benchmark_minified : String = "'
  sed 's/\\/\\\\/g; s/"/\\"/g' "$dir/rap.json" | tr -d '\n'
  printf '"\n'
} > "$dir/rap.mbt"
moon -C "$dir" build --target native --release
cp "$dir/_build/native/release/build/harness.exe" "$dir/harness"
echo "$(moon version | head -n 1), --release" > "$dir/version"
