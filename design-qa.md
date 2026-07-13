# Design QA

Final result: passed.

## Source and implementation evidence

- Desktop Helium 0.14.5.1 fresh New Tab: `design-audit/reference/01-default-new-tab.png` (1024 × 659, macOS, dark state).
- Desktop expanded vertical tabs: `design-audit/reference/02-expanded-tabs.png` (1024 × 659, macOS, dark state).
- Desktop Appearance settings: `design-audit/reference/03-settings-appearance-reference.png` (1024 × 659, macOS, dark state).
- iPad onboarding: `design-audit/implementation-pass1/01-ipad-onboarding-rotated.png` (2752 × 2064, iPad Pro 13-inch landscape).
- iPad expanded vertical tabs: `design-audit/implementation-pass3/ipad-vertical-expanded.png` (2752 × 2064, iPad Pro 13-inch landscape).
- iPad Appearance settings: `design-audit/implementation-pass3/ipad-settings-reference-state.png` (2752 × 2064, iPad Pro 13-inch landscape).
- Final iPhone expanded vertical tabs: `design-audit/implementation-final-iphone/iphone-vertical-expanded.png` (2622 × 1206, iPhone 17 Pro landscape).
- Final iPhone settings: `design-audit/implementation-final-iphone/iphone-settings-reference.png`.
- Final iPhone Shields: `design-audit/implementation-final-iphone/iphone-shields.png`.
- Same-scale combined comparison, expanded tabs: `design-audit/comparisons/vertical-expanded-side-by-side-pass3.png`.
- Same-scale combined comparison, settings: `design-audit/comparisons/settings-side-by-side-pass3.png`.

The combined comparisons place the 1024 × 659 desktop reference beside the top-left 1024 × 659 point-equivalent region of the iPad capture. This keeps the chrome, rail, type, and settings density comparable without scaling either side. The full iPad screenshots remain the source of truth for responsive centering below the chrome.

## Final findings

No actionable P0, P1, or P2 visual differences remain in the compared states.

- Chrome geometry matches the desktop reference: 200-point expanded rail, 42-point collapsed rail, 34-point toolbar, address field beginning at the rail boundary, compact controls, rounded web content, and hidden status-bar gap.
- The expanded rail matches the source hierarchy and density: layout pill, collapse, back, forward, reload, Settings, selected New Tab, and add-tab row.
- The New Tab page uses the same sparse centered shortcut treatment, dark grayscale canvas, purple edit control, and muted red New Tab omnibox focus outline.
- Settings uses the desktop in-page surface, hidden category drawer, compact search affordance, centered dense card, exact control order, and the matching vertical-layout state.
- Onboarding follows the official Helium sequence and visual language with the bundled Instrument Sans variable font.
- The Helium menu, Settings route, search field, vertical-tab expansion, shortcut control, and Shields panel are interactive rather than screenshot-only approximations.

Accepted platform differences are limited to iOS-native windowing and touch behavior, iPhone responsive compression, and WKWebView replacing desktop Chromium/Blink. The Apple-approved default-browser entitlement and desktop Helium service endpoints are intentionally absent from the sideload build, so the unavailable setup step is skipped and service consent remains local. The larger iPad height naturally places vertically centered New Tab content lower than the shorter desktop window; the point-scale chrome comparison still matches. SF Symbols are used for platform controls where the desktop icon package is unavailable.

## Comparison history

- Pass 1, P0: the prior port did not reproduce Helium's setup flow or stock defaults. Added the official setup sequence and reset behavior for Classic layout, System theme, DuckDuckGo, New Tab startup, tab groups enabled, rounded web contents enabled, home disabled, and bookmarks on New Tab only.
- Pass 1, P1: vertical tabs opened expanded, Settings used an always-visible sidebar, the status bar shifted the chrome, and menu content was approximate. Changed the rail to start collapsed, hid the Settings drawer, removed the status gap, and matched menu order and density.
- Pass 2, P1: lower Helium menu rows were visible but not hittable because the chrome host did not span the workspace. Extended the hit-test host across the browser and confirmed the complete route to Settings.
- Pass 2, P2: expanded toolbar controls and the omnibox began at the wrong x-position. Rebuilt the rail toolbar within the 200-point column and aligned the address field to its edge.
- Pass 3, P2: the New Tab omnibox lacked the source's muted focus outline in the captured state. Added the outline and confirmed it in the final iPhone capture.
- Pass 3: the combined expanded-tabs and settings comparisons contained no remaining actionable P0/P1/P2 mismatch.
- Final behavior audit, P1: `Use defaults` could reveal a session restored before onboarding completed. It now resets the active scene to one fresh New Tab after applying the stock startup preset.
- Final behavior audit, P1: initial multiwindow support shared live state and then a persisted session key. Windows now carry stable scene values, own independent stores, and restore through per-scene session keys.
- Final behavior audit, P2: New Window/Incognito and tab-group bookmark settings lacked complete platform behavior. iPad now opens independent normal/private windows, iPhone falls back safely to normal/private tabs, and saved tab groups are surfaced by the bookmarks-bar preference.
- Final behavior audit, P1: follow-on tabs and pop-ups inside a private window could fall back to persistent storage. Private-window mode now propagates to every new, replacement, split, grouped, and pop-up tab.
- Final behavior audit, P2: the Tab Groups disclosure initially saved immediately instead of opening management. It now opens a dedicated menu with an explicit save action and existing groups.

## Functional and build checks

- `swift test`: 29 HeliumCore tests passed across three suites.
- iPad visual UI suite: expanded tabs and Settings tests passed after the pass-3 fixes.
- iPhone final UI suite: all three tests passed with zero failures (`testVerticalTabsAndNewTabShell`, `testSettingsSurface`, and `testShieldsPanel`).
- The fresh profile setup, six search-engine choices, Settings persistence keys, startup behavior, quick shortcuts, bookmarks and saved tab groups, per-scene window restoration, and Shields interactions are wired to runtime state.
- Browser-console checks are not applicable to the native SwiftUI/WKWebView shell; the Xcode build and XCTest runs completed without application errors.
