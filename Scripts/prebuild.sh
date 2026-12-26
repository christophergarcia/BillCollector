#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app/Contents/Developer ]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
case "$#:$*" in
    0:|1:--quick) set -- --skip BillFuzzTests ;;
    1:--fuzz) set -- ;;
    *) echo "Usage: $0 [--quick|--fuzz]" >&2; exit 64 ;;
esac

# Keep SwiftPM's host compiler and test scratch files separate from the iOS SDK.
work="${TARGET_TEMP_DIR:-$PWD/.build}/BillCollectorChecks"
mkdir -p "$work/tmp"
export TMPDIR="$work/tmp" CLANG_MODULE_CACHE_PATH="$work/modules"
export SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
exec xcrun --sdk macosx swift test --disable-sandbox --disable-xctest \
    --scratch-path "$work/build" --cache-path "$work/cache" \
    --config-path "$work/config" --security-path "$work/security" "$@"
