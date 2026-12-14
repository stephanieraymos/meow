#!/bin/sh
# Runs MeowdokuTests (Swift Testing, pure engine) on the Mac host: no simulator.
# The engine files are plain Foundation, so they compile unchanged under a throwaway
# SwiftPM package assembled in a temp dir. Same sources as the Xcode MeowdokuTests
# target (`make test-sim`).
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/Sources/Dummy" "$tmp/Tests/T"
: > "$tmp/Sources/Dummy/d.swift"
for f in MeowBoard MeowSolver PuzzleGenerator SeededGenerator; do
  cp "$root/Meowdoku/Engine/$f.swift" "$tmp/Tests/T/"
done
cp "$root"/MeowdokuTests/*.swift "$tmp/Tests/T/"
cat > "$tmp/Package.swift" <<'PKG'
// swift-tools-version:6.0
import PackageDescription
let package = Package(name: "MeowdokuEngineTests",
  targets: [.target(name: "Dummy"), .testTarget(name: "T", path: "Tests/T")])
PKG
cd "$tmp" && swift test
