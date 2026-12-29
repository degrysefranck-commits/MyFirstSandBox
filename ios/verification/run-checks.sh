#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
mkdir -p .build

node extract-matcher.js
node generate-expected.js

swiftc -O ../FamilleEnOr/Game/*.swift Checks.swift -o .build/checks
.build/checks
