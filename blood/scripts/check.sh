#!/usr/bin/env bash
# Reproduce the CI gate locally: fetch pinned packages, type-check, test, build.
set -euo pipefail
cd "$(dirname "$0")/.."

blood pkg fetch
blood check
blood test
blood build motrix.cli.main -o ./build/motrix
echo "check ok"
