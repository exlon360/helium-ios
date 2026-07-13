#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
CRATE="$ROOT/Vendor/BraveAdblock"
OUTPUT="$CRATE/HeliumBraveAdblock.xcframework"
TARGET_DIR="$CRATE/target"
TOOLCHAIN=1.96.1

rustup toolchain install "$TOOLCHAIN" --profile minimal
rustup target add --toolchain "$TOOLCHAIN" \
    aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios

CARGO_BIN=$(rustup which --toolchain "$TOOLCHAIN" cargo)
RUSTC_BIN=$(rustup which --toolchain "$TOOLCHAIN" rustc)
REMAPPED_RUSTFLAGS="--remap-path-prefix=$HOME=/build/home --remap-path-prefix=$ROOT=/src/helium-ios"

if [ -d /Applications/Xcode.app/Contents/Developer ]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

build_target() {
    target=$1
    IPHONEOS_DEPLOYMENT_TARGET=17.0 \
        RUSTC="$RUSTC_BIN" \
        RUSTFLAGS="$REMAPPED_RUSTFLAGS ${RUSTFLAGS:-}" \
        ZERO_AR_DATE=1 \
        "$CARGO_BIN" build \
        --manifest-path "$CRATE/Cargo.toml" \
        --target-dir "$TARGET_DIR" \
        --target "$target" \
        --release \
        --locked
}

build_target aarch64-apple-ios
build_target aarch64-apple-ios-sim
build_target x86_64-apple-ios

rm -rf "$TARGET_DIR/xcframework" "$OUTPUT"
mkdir -p "$TARGET_DIR/xcframework"

xcrun lipo -create \
    "$TARGET_DIR/aarch64-apple-ios-sim/release/libhelium_brave_adblock.a" \
    "$TARGET_DIR/x86_64-apple-ios/release/libhelium_brave_adblock.a" \
    -output "$TARGET_DIR/xcframework/libhelium_brave_adblock-simulator.a"

xcodebuild -create-xcframework \
    -library "$TARGET_DIR/aarch64-apple-ios/release/libhelium_brave_adblock.a" \
    -headers "$CRATE/include" \
    -library "$TARGET_DIR/xcframework/libhelium_brave_adblock-simulator.a" \
    -headers "$CRATE/include" \
    -output "$OUTPUT"

echo "Built $OUTPUT"
