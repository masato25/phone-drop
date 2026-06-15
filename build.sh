#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p bin
swiftc Sources/PhoneDrop.swift Sources/main.swift -o bin/PhoneDrop -framework Cocoa
printf 'Built: %s\n' "$(pwd)/bin/PhoneDrop"
