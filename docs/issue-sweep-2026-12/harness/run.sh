#!/bin/sh
# Compiles the real sync/API sources against a mocked URL layer (no network).
set -e
here=$(cd "$(dirname "$0")" && pwd)
src="$here/../../../Meowdoku"
out=$(mktemp -d)
swiftc -o "$out/harness" "$src/Engine/ProgressSync.swift" "$src/Network/MeowAPI.swift" \
  "$src/Network/Match.swift" "$src/Network/MeowConfig.swift" "$here/main.swift"
"$out/harness"
