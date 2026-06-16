#!/bin/bash
# Run all bats tests
# Usage: bash run_tests.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BATS="$SCRIPT_DIR/test/bats/bin/bats"

if [ ! -x "$BATS" ]; then
    echo "Error: bats not found at $BATS"
    echo "Run: git submodule update --init (or re-clone test/bats)"
    exit 1
fi

echo "Running all tests..."
"$BATS" "$SCRIPT_DIR/test/"*.bats
