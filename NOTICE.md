# Notices

Helium is an open-source browser by imput LLC. This repository is an independent, unofficial Swift implementation and is not endorsed by the Helium team.

The Helium mark and application icon are redistributed from the official Helium brand kit to identify this compatibility port. Their source is <https://helium.computer/brand>. They must not be used to imply official affiliation or endorsement; see the upstream brand guidance.

Web pages are rendered with Apple's WebKit framework. Apple, WebKit, Brave, Chromium, and Helium names belong to their respective owners.

The Shields implementation links Brave's `adblock-rust` 0.12.5 library, as resolved by BraveCore revision `07d37f9ebbb777ce5c0c2f8c9d6e3b4827f1cff2` in `third_party/rust/chromium_crates_io/Cargo.lock`. `adblock-rust` is Copyright The Brave Authors and contributors and is licensed under MPL-2.0. Its source is <https://crates.io/crates/adblock/0.12.5>; the MPL text is included at `Vendor/BraveAdblock/LICENSE-MPL-2.0.txt`. The small C ABI wrapper is part of this GPL-3.0-only project. A complete inventory and the license/notice files shipped by every locked Rust dependency are bundled as `ThirdPartyNotices.txt`.

The bundled filter snapshot is resolved from Brave's default-enabled iOS catalog at revision `da7887026943b13dc1db9b56c08cf4d4a7142b70` and Brave's download mirror at revision `46634bc6513a6902e2199383328c939c0d83cc5b`. uBO conditionals are evaluated for mobile WebKit, and active relative includes missing from the mirror are pinned to upstream commits. The complete source URL, checksum, preprocessing environment, and license mapping is recorded in `HeliumApp/Resources/BraveFilters/manifest.json`.

The snapshot includes work by The Brave Authors (MPL-2.0), the uBlock Origin contributors (GPL-3.0), The EasyList authors (GPL-3.0-or-later or CC BY-SA 3.0-or-later), EasyList Cookie and Fanboy Mobile Notifications contributors (CC BY 3.0), and abuse.ch/URLhaus filter tooling (MIT). Their filter headers and attribution notices are preserved in the bundled component files.
