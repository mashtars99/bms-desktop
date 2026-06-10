#!/bin/bash
# =============================================================
# BMS Desktop — Build Script
#
# Builds the desktop app for the current platform.
# Usage:
#   ./scripts/build.sh [platform] [--release]
#
# Platforms: macos (default), windows, linux
# Options:
#   --release   Build in release mode (default: debug)
#
# Examples:
#   ./scripts/build.sh                    # macOS debug
#   ./scripts/build.sh macos --release    # macOS release
#   ./scripts/build.sh windows --release  # Windows release
#   ./scripts/build.sh linux --release    # Linux release
#
# Pre-requisites:
#   - Flutter SDK with desktop support enabled
#   - SQLCipher development libraries installed:
#       macOS:   brew install sqlcipher
#       Linux:   sudo apt-get install libsqlcipher-dev
#       Windows: bundled via sqlcipher_flutter_libs
# =============================================================

set -euo pipefail

# Default values.
PLATFORM="${1:-macos}"
MODE="debug"

# Parse flags.
for arg in "$@"; do
  case "$arg" in
    --release) MODE="release" ;;
  esac
done

echo "╔════════════════════════════════════════════════╗"
echo "║  BMS Desktop Build                            ║"
echo "║  Platform: $PLATFORM                          ║"
echo "║  Mode: $MODE                                  ║"
echo "╚════════════════════════════════════════════════╝"

# Navigate to the flutter_desktop directory.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_DIR"

echo ""
echo "── Step 1: Verify dependencies ──────────────────"
flutter pub get

echo ""
echo "── Step 2: Build $PLATFORM ($MODE) ──────────────"

case "$PLATFORM" in
  macos)
    flutter build macos --$MODE
    echo ""
    echo "✅ Build complete: build/macos/Build/Products/"
    ;;
  windows)
    flutter build windows --$MODE
    echo ""
    echo "✅ Build complete: build/windows/x64/runner/"
    ;;
  linux)
    flutter build linux --$MODE
    echo ""
    echo "✅ Build complete: build/linux/x64/release/bundle/"
    ;;
  *)
    echo "❌ Unknown platform: $PLATFORM"
    echo "   Supported: macos, windows, linux"
    exit 1
    ;;
esac

echo ""
echo "── Build Summary ────────────────────────────────"
echo "  Project: BMS Desktop"
echo "  Platform: $PLATFORM"
echo "  Mode: $MODE"
echo "  Time: $(date)"
echo ""
