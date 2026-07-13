# Brave adblock-rust bridge

This directory contains a small GPL-3.0 C ABI wrapper and a prebuilt static
XCFramework around Brave's MPL-2.0 `adblock-rust` library. `Cargo.lock` pins the
exact dependency graph. The app links it statically; it is not embedded as a
dynamic framework in the IPA.

The dependency is pinned to `adblock` 0.12.5, the version resolved by BraveCore
revision `07d37f9ebbb777ce5c0c2f8c9d6e3b4827f1cff2` for its current iOS bridge.
The wrapper mirrors Brave's 150,000-rule cap and preserves the converter's
first-party document exception when truncation is necessary.

Rebuild all device and simulator slices from the repository root:

```sh
Scripts/build-brave-adblock.sh
```

The script requires Rustup and Xcode. It pins Rust 1.96.1 and remaps local
source paths before archiving. The resulting XCFramework contains only static
archives for arm64 iOS and arm64/x86_64 iOS Simulator.
