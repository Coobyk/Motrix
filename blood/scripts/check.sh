#!/usr/bin/env bash
# Reproduce the CI gate: fetch pinned packages, type-check, test, build.
set -euo pipefail
cd "$(dirname "$0")/.."

blood pkg fetch
blood check
blood test
blood build motrix.cli.main -o ./build/motrix
blood build motrix.cli.bt.main -o ./build/motrix-bt
blood build aria2.cli.main -o ./build/aria2c
blood build motrix.ui.main -o ./build/motrix-ui
echo "check ok"
