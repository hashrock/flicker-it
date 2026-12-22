#!/bin/bash
# Command Line Tools だけの環境では、swift test が Swift Testing のマクロを見つけられないので場所を渡す。
set -euo pipefail
cd "$(dirname "$0")/.."
plugins="$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
swift test -Xswiftc -plugin-path -Xswiftc "$plugins" "$@"
