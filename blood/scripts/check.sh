#!/usr/bin/env bash
# Reproduce the CI gate: fetch pinned packages, type-check, test, build.
set -euo pipefail
cd "$(dirname "$0")/.."

blood pkg fetch
blood check
blood test
blood build blotrix.cli.main -o ./build/blotrix
blood build blotrix.cli.bt.main -o ./build/blotrix-bt
blood build blotrix.cli.bt_seed.main -o ./build/blotrix-bt-seed
blood build aria2.cli.main -o ./build/aria2c
blood build blotrix.ui.main -o ./build/blotrix-ui
echo "check ok"
