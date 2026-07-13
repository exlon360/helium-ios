# Helium for iPhone and iPad

An **unofficial community port** of the Helium browser experience, rebuilt in SwiftUI for iOS and iPadOS. Its onboarding, browser chrome, layout choices, new-tab page, settings, menus, and blocker panel are matched directly against the desktop Helium app while using Apple's supported WebKit engine.

> This project is not created, reviewed, or endorsed by imput LLC or the official Helium project. “Helium” and the upstream mark identify the intended compatibility port. Get written brand permission or rename the app before an App Store release.

| iPhone | iPad |
| --- | --- |
| <img src="Docs/iphone-new-tab.png" alt="Helium new tab on iPhone" width="260"> | <img src="Docs/ipad-new-tab.png" alt="Helium new tab on iPad" width="520"> |

| Settings | Shields |
| --- | --- |
| <img src="Docs/ipad-settings.png" alt="Helium settings on iPad" width="520"> | <img src="Docs/ipad-shields.png" alt="Helium Shields on iPad" width="520"> |

## What works

- Desktop-matched Helium setup flow with Instrument Sans and the stock fresh-profile preset: System theme, Classic layout, DuckDuckGo, New Tab startup, tab groups enabled, rounded web content, home off, and bookmarks on New Tab only
- Classic, Dynamic, Compact, and adaptive Vertical layouts; Vertical uses the desktop-style rail on wide iPads and a slide-out drawer on iPhone and compact windows
- System-adaptive Chromium-density toolbar, rounded web-content frame, empty Helium new-tab state, and embedded `helium://settings` surface
- Multiple persistent tabs and visibly marked non-persistent private tabs
- Independent restorable iPad windows, private iPad windows, and safe iPhone tab fallbacks
- iPad two-page split view with independent active-pane focus for the toolbar, address field, Shields, and menu
- Address/search field with HTTPS-first navigation, common local `!bangs`, live tab search, Home/search-engine routing, and global page zoom
- Brave's real `adblock-rust` iOS converter, backed by the six default-enabled Brave iOS filter components and applied through WebKit content rules
- Per-site Shields override, standard/aggressive modes, script blocking, and fingerprint hardening
- Real `WKDownload` handling with collision-safe filenames, Quick Look, share/delete actions, Files app visibility, and download-completion preferences
- Bookmarks bar, saved tab groups, local history, six search-engine choices, share sheet, and find/reload/back/forward basics
- No analytics, accounts, first-party ads, or Google service dependency
- Privacy manifest, core tests, and a ready-to-enable GitHub Actions simulator-build template

## Engine choice

The worldwide build uses `WKWebView`. Apple App Review Guideline 2.5.6 requires WebKit for ordinary browser apps. Apple allows alternative engines only through special regional entitlements (currently the EU and, with different limits, Japan), and Chromium documents iOS Blink as experimental/analysis-only.

For that reason, Blink is **not** hidden behind a fake setting in this project. A real Blink edition would require a separate BrowserEngineKit host plus rendering, networking, and content extensions; Apple approval; an engine security program; and region-specific distribution. See [ENGINE.md](ENGINE.md) for the practical path.

## Build

Requirements: macOS, Xcode 16 or newer, and [XcodeGen](https://github.com/yonaskolb/XcodeGen). The prebuilt Brave static XCFramework is checked in; Rust is needed only when rebuilding that dependency.

```sh
brew install xcodegen
xcodegen generate
open Helium.xcodeproj
```

Choose the `Helium` scheme and an iPhone or iPad simulator. Set your development team before installing on a physical device.

If command-line tools are selected instead of Xcode:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project Helium.xcodeproj -scheme Helium \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

Run the platform-independent tests with:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift test
```

The checked-in `HeliumUITests` target verifies the vertical-tab shell, settings route, and Shields panel on iPhone and iPad simulators.

For older KSign builds, first make an unsigned Release device build, then use the legacy packager. It creates a flat arm64 IPA with no nested frameworks or provisioning profile and adds a replaceable dual-hash ad-hoc signature so the Mach-O already contains the signature slot older signers expect:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project Helium.xcodeproj -scheme Helium \
  -configuration Release -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  CONFIGURATION_BUILD_DIR=/tmp/helium-release build

Scripts/package-legacy-ipa.sh /tmp/helium-release/Helium.app helium.ipa
```

`Config/ios-ci.yml.example` can be copied to `.github/workflows/ios.yml` to enable the included CI checks. GitHub credentials need `workflow` scope for that path.

## Default-browser entitlement

Apple separately approves the `com.apple.developer.web-browser` entitlement. After Apple grants it for your App ID, copy the keys from `Config/DefaultBrowser.entitlements.example` into a real entitlements file, add it to the target's code-signing settings, and register the required HTTP/HTTPS URL schemes. Do not add the entitlement to an unapproved signing profile.

## Privacy model

The blocker calls Brave's MPL-2.0 `adblock-rust` 0.12.5 converter on-device, using the same network-only conversion and 150,000-rule limit as current Brave iOS. It also makes a second conversion pass for the cosmetic rules that Apple's public API can express. Standard mode adds Brave's first-party exception; Aggressive leaves those requests eligible for blocking.

The pinned Brave mirror snapshot contains all six currently default-enabled iOS components: default ads, default privacy, iOS-specific fixes, first-party rules, cookie notices, and mobile promos. Its 34 component inputs (33 unique upstream files after resolving active includes) cover EasyList, EasyPrivacy, uBlock Origin, Brave-specific rules, and URLhaus. uBO conditionals are evaluated for mobile WebKit before about 124,000 supported network rules and 58,000 supported cosmetic rules convert without truncation. The source manifest, checksums, include pins, and preprocessing environment are in `HeliumApp/Resources/BraveFilters/manifest.json`.

Rules are compiled by `WKContentRuleListStore`. Private tabs use `WKWebsiteDataStore.nonPersistent()`, do not write history or download metadata, and do not load remote favicons. Settings and filter data stay on-device.

This uses genuine Brave blocking code and Brave's current lists, but WKWebView still cannot expose every hook used by the full Brave browser. Unsupported uBO scriptlets, redirects, procedural cosmetics, and Chromium network interception are skipped, so no fixed ad-block test score is guaranteed. A production release should add signed filter-list updates and ongoing regression tests.

## License and upstream

This repository is GPL-3.0-only to remain compatible with Helium's licensing direction. The linked Brave `adblock-rust` code and Brave filter components remain MPL-2.0; uAssets and EasyList/EasyPrivacy retain their upstream GPL-compatible licenses. This repository does not include Chromium or upstream Helium browser source.

`Scripts/update-rust-notices.rb` regenerates the complete dependency inventory and license texts bundled in the app whenever the Rust lockfile changes.

- Official Helium: <https://github.com/imputnet/helium>
- Official site: <https://helium.computer/>
- Helium brand guidance: <https://helium.computer/brand>
- Apple browser-engine requirements: <https://developer.apple.com/support/alternative-browser-engines/>
