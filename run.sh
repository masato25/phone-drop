#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -x bin/PhoneDrop || Sources/PhoneDrop.swift -nt bin/PhoneDrop ]]; then
  ./build.sh
fi
open -a Terminal >/dev/null 2>&1 || true
exec ./bin/PhoneDrop
