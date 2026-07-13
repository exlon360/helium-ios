# Design QA

## Source and implementation evidence

- Live desktop source: Helium 0.14.5.1 in `/Applications/Helium.app`, dark appearance, 1024 × 768 capture window.
- Desktop New Tab: `design-audit/live-20260712/00-desktop-new-tab.png`.
- Desktop Appearance settings: `design-audit/live-20260712/02-desktop-settings-appearance.png`.
- Desktop Privacy and security: `design-audit/live-20260712/03-desktop-settings-privacy.png`.
- Desktop Helium Services: `design-audit/live-20260712/04-desktop-settings-services.png`.
- Desktop Performance and Accessibility: `design-audit/live-20260712/05-desktop-settings-performance.png` and `06-desktop-settings-accessibility.png`.
- Final iPad expanded vertical tabs: `design-audit/implementation-final-20260712/ipad/ipad-vertical-expanded.png` (iPad Pro 13-inch landscape, 2752 × 2064).
- Final iPad Shields: `design-audit/implementation-final-20260712/ipad/ipad-shields.png`.
- Final iPad Appearance settings after the last comparison fix: `design-audit/implementation-final-20260712/ipad-settings-pass9/ipad-settings-reference.png`.
- Final iPhone expanded vertical tabs, Settings, and Shields: `design-audit/implementation-final-20260712/iphone/iphone-vertical-expanded.png`, `iphone-settings-reference.png`, and `iphone-shields.png` (iPhone 17 Pro landscape, 2622 × 1206).

Reference and implementation images were opened together in the same visual comparison input for the expanded rail, Appearance settings, and Shields states. The source and implementation use different physical viewports, so judgment focused on hierarchy, chrome geometry, spacing rhythm, option order, control state, typography, color, borders, and platform-appropriate responsive behavior rather than forced pixel scaling.

## Final findings

No actionable P0, P1, or P2 visual differences remain in the compared states.

- The iPad shell preserves Helium's compact desktop density: collapsed and expanded vertical rails, matching control order, toolbar/address alignment, tab rows, selected states, rounded content frame, and muted dark palette.
- Classic, Compact, Dynamic, and Vertical layouts are all real runtime layouts. Vertical can be placed on either side; frameless, centered/minimal address, native-material, rounded-frame, home, bookmarks-bar, and tab-preview options affect the shell.
- Regular-width Settings now mirrors the desktop structure with a persistent category rail, always-visible top search field, full `Appearance and behavior` label, matching category order, and desktop-matched option group order. Compact widths use the responsive category/search presentation needed on iPhone.
- Shields matches the source panel hierarchy while exposing functional global and per-site protection states, standard/aggressive controls, script blocking, fingerprint protection, and live blocked-resource status.
- Private tabs carry visible indicators, never fetch remote favicon imagery, and retain the same shell hierarchy.
- Onboarding follows Helium's setup sequence and factory defaults using the bundled Instrument Sans variable font.
- The Helium menu, settings search, tab search, layout controls, split panes, downloads, library actions, and Shields controls are interactive rather than screenshot-only approximations.

Accepted platform differences are limited to iOS/iPadOS windowing, touch targets, compact-width compression, SF Symbols for system controls, and WKWebView replacing desktop Chromium/Blink. Alternative browser engines require Apple entitlements and a separately maintained engine host, so the sideload build does not expose a fake Blink setting. The Apple-approved default-browser entitlement and desktop-only service integrations are also absent from this unsigned build.

## Comparison and correction history

- P0: the earlier port did not reproduce Helium's setup flow or fresh-profile defaults. Added the official setup sequence and reset behavior for System theme, Classic layout, DuckDuckGo, New Tab startup, tab groups enabled, rounded contents enabled, home disabled, and bookmarks on New Tab only.
- P1: vertical tabs opened expanded, the status bar shifted the chrome, Settings navigation diverged, and menu content was approximate. Matched the rail states, removed the gap, rebuilt the Settings categories, and corrected menu hierarchy/density.
- P1: lower menu rows were visible but not hittable. Extended the chrome hit-test host across the workspace and verified complete navigation.
- P2: rail controls and the omnibox began at the wrong horizontal position. Rebuilt their shared geometry and aligned the address field to the rail boundary.
- P2: the New Tab omnibox lacked the source's muted focus outline. Added it and recaptured the state.
- P1: the iPad Settings implementation initially used a compact drawer while the desktop source has a persistent rail and top search field. Added the regular-width desktop structure while preserving the iPhone response.
- P2: the first post-fix Settings capture duplicated search and vertically offset the content. Removed sidebar search, fixed the 48-point search header, and aligned the content start.
- P2: `Appearance and behavior` was still truncated in the next iPad capture. Tightened category typography and rail spacing; the pass-9 side-by-side confirms the full label and no remaining actionable mismatch.
- Behavior audit: fixed fresh-session reset, independent per-scene restoration, private-window propagation, active split-pane targeting, real download storage, live tab search, Home/zoom preferences, and per-site privacy state.

## Functional and build checks

- `swift test`: 31 HeliumCore tests passed across three suites, including generation and WebKit compilation of the 8,000-domain blocker snapshot.
- iPad final UI suite (`helium-final-ipad-pass13.xcresult`): vertical shell, searchable Settings, and Shields passed 3/3 with zero failures; the pass-9 Settings recapture passed after the final label fix.
- iPhone final UI suite (`helium-final-iphone-pass13.xcresult`): vertical shell, searchable Settings, and Shields passed 3/3 with zero failures.
- A final read-only runtime audit found no actionable P1/P2 issues after HTTPS downgrade hardening, exact pending-request replay, shared multiwindow state, split-tab normalization, scene-correct downloads, and security-scope lifetime fixes.
- The fresh profile, Settings persistence, six search engines, startup behavior, bookmarks and groups, per-scene restoration, split-pane focus, downloads, and Shields interactions are wired to runtime state.
- Browser-console checks are not applicable to the native SwiftUI/WKWebView shell; SwiftPM tests, simulator builds, and XCUITest runs are the executable checks.

final result: passed
