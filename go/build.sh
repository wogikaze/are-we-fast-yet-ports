#!/bin/sh
set -eu
cd "$(dirname "$0")"
GOTOOLCHAIN=local GOPROXY=off go build -trimpath -o harness .
