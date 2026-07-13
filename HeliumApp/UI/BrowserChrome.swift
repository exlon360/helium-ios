import SwiftUI
import UIKit

struct BrowserChrome: View {
    @EnvironmentObject private var browser: BrowserStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.openWindow) private var openWindow
    @ObservedObject var tab: BrowserTab
    @Binding var isShowingSettings: Bool
    @Binding var sheet: BrowserSheet?
    var hasLeadingRailToggleOverlap = false
    var hasTrailingRailToggleOverlap = false
    var verticalRailExpanded = false

    @AppStorage("helium.browser.centerAddressBar") private var centerAddressBar = false
    @AppStorage("helium.browser.minimalAddressBar") private var minimalAddressBar = false
    @AppStorage("helium.browser.showHomeButton") private var showHomeButton = false

    @State private var isShowingMenu = false
    @State private var isShowingTabGroupsMenu = false
    @State private var isShowingExtensions = false
    @State private var isShowingProfile = false
    @State private var zoomPercent = 100

    private var isWide: Bool { horizontalSizeClass == .regular }

    var body: some View {
        HStack(spacing: 2) {
            if hasLeadingRailToggleOverlap {
                if !verticalRailExpanded {
                    Color.clear.frame(width: 47)
                    Button { } label: {
                        chromeIcon("line.3.horizontal.decrease")
                    }
                    .accessibilityLabel("Search tabs")
                }
            }

            if !minimalAddressBar && !(hasLeadingRailToggleOverlap && verticalRailExpanded) {
                navigationButtons
            }

            if centerAddressBar { Spacer(minLength: 0) }

            AddressField(
                tab: tab,
                displayOverride: isShowingSettings ? "helium://settings" : nil,
                onNavigate: { isShowingSettings = false }
            )
            .environmentObject(browser)
            .frame(maxWidth: centerAddressBar ? 686 : .infinity)

            if centerAddressBar { Spacer(minLength: 0) }

            trailingControls

            if hasTrailingRailToggleOverlap {
                Color.clear.frame(width: 31)
            }
        }
        .padding(.horizontal, 4)
        .frame(height: 34)
        .buttonStyle(.plain)
        .foregroundStyle(HeliumTheme.primaryText)
        .background(HeliumTheme.toolbar)
        // The custom desktop menu draws below the 34pt toolbar. Its host must
        // span the browser workspace so those out-of-toolbar rows remain hittable.
        .frame(maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .topTrailing) {
            if isShowingMenu {
                browserMenu
                    .offset(x: -3, y: 33)
                    .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .topTrailing)))
                    .zIndex(1000)
            }
        }
        .animation(.easeOut(duration: 0.12), value: isShowingMenu)
        .onChange(of: isShowingMenu) { _, isPresented in
            if !isPresented { isShowingTabGroupsMenu = false }
        }
    }

    private var navigationButtons: some View {
        HStack(spacing: 0) {
            Button {
                if isShowingSettings { isShowingSettings = false } else { tab.goBack() }
            } label: {
                chromeIcon("chevron.left")
            }
            .disabled(!isShowingSettings && !tab.canGoBack)
            .accessibilityLabel("Back")

            Button(action: tab.goForward) {
                chromeIcon("chevron.right")
            }
            .disabled(isShowingSettings || !tab.canGoForward)
            .accessibilityLabel("Forward")

            Button {
                if !isShowingSettings { tab.reloadOrStop() }
            } label: {
                chromeIcon(tab.isLoading ? "xmark" : "arrow.clockwise")
            }
            .disabled(isShowingSettings)
            .accessibilityLabel(tab.isLoading ? "Stop" : "Reload")

            if showHomeButton {
                Button {
                    isShowingSettings = false
                    browser.navigate("https://www.google.com", in: tab)
                } label: {
                    chromeIcon("house")
                }
                .accessibilityLabel("Home")
            }
        }
    }

    private var trailingControls: some View {
        HStack(spacing: 0) {
            Button {
                sheet = .shields
            } label: {
                Image(systemName: browser.shieldsAreEnabled(for: tab.url) ? "shield.lefthalf.filled" : "shield.slash.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(HeliumTheme.shield)
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Privacy shields")

            if isWide {
                Button {
                    isShowingExtensions.toggle()
                } label: {
                    chromeIcon("puzzlepiece.extension")
                }
                .accessibilityLabel("Extensions")
                .popover(isPresented: $isShowingExtensions, arrowEdge: .top) {
                    compactInfoPopover(
                        icon: "puzzlepiece.extension",
                        title: "Extensions",
                        detail: "Helium Shields is built into this iOS port."
                    )
                    .presentationCompactAdaptation(.popover)
                }

                Button {
                    isShowingProfile.toggle()
                } label: {
                    chromeIcon("person.circle")
                }
                .accessibilityLabel("Profile")
                .popover(isPresented: $isShowingProfile, arrowEdge: .top) {
                    compactInfoPopover(
                        icon: "person.circle.fill",
                        title: "You",
                        detail: "Bookmarks and preferences stay on this device."
                    )
                    .presentationCompactAdaptation(.popover)
                }
            }

            Button {
                isShowingMenu.toggle()
            } label: {
                chromeIcon("ellipsis", rotation: 90)
            }
            .accessibilityLabel("Helium menu")
        }
    }

    private var browserMenu: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 0) {
                if isShowingTabGroupsMenu {
                    tabGroupsMenu
                } else {
                    Group {
                menuButton("New Tab", icon: "rectangle.badge.plus", shortcut: "⌘T") {
                    browser.newTab()
                    isShowingSettings = false
                }
                menuButton("New Window", icon: "macwindow.badge.plus", shortcut: "⌘N") {
                    if supportsMultipleWindows {
                        openWindow(
                            id: HeliumSceneID.browserWindow,
                            value: HeliumSceneState()
                        )
                    } else {
                        browser.newTab()
                        isShowingSettings = false
                    }
                }
                menuButton("New Incognito Window", icon: "eyeglasses", shortcut: "⇧⌘N") {
                    if supportsMultipleWindows {
                        openWindow(
                            id: HeliumSceneID.browserWindow,
                            value: HeliumSceneState(startsPrivate: true)
                        )
                    } else {
                        browser.newTab(isPrivate: true)
                        isShowingSettings = false
                    }
                }

                menuDivider

                menuButton("History", icon: "clock.arrow.circlepath", disclosure: true) {
                    sheet = .library
                }
                menuButton("Downloads", icon: "arrow.down.to.line", shortcut: "⌥⌘L") {
                    sheet = .library
                }
                menuButton("Bookmarks", icon: "star", disclosure: true) {
                    sheet = .library
                }
                menuButton(
                    "Tab Groups",
                    icon: "square.grid.2x2",
                    disclosure: true,
                    dismissesMenu: false
                ) {
                    isShowingTabGroupsMenu = true
                }
                menuButton("Extensions", icon: "puzzlepiece.extension") {
                    isShowingExtensions = true
                }
                menuButton("Delete Browsing Data…", icon: "trash", shortcut: "⇧⌘⌫") {
                    isShowingSettings = true
                }

                menuDivider
                zoomRow
                menuDivider

                menuButton("Print…", icon: "printer", shortcut: "⌘P") {
                    presentPrintPanel()
                }
                menuButton("Find and Edit", icon: "doc.text.magnifyingglass", disclosure: true) { }
                menuButton("Cast, Save, and Share", icon: "doc.badge.arrow.up", disclosure: true) { }
                menuButton("More Tools", icon: "briefcase", disclosure: true) { }

                menuDivider

                menuButton("About Helium", icon: "info.circle") {
                    isShowingSettings = true
                }
                menuButton("Customize Helium", icon: "pencil") {
                    isShowingSettings = true
                }
                menuButton("Settings", icon: "gearshape", shortcut: "⌘,") {
                    isShowingSettings = true
                }
                    }
                }
            }
            .padding(.vertical, 5)
        }
        .frame(width: 303)
        .frame(maxHeight: max(360, UIScreen.main.bounds.height - 100))
        .background(
            HeliumTheme.menu,
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.white.opacity(0.24), lineWidth: 0.75)
        }
        .shadow(color: .black.opacity(0.55), radius: 12, y: 5)
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Helium menu")
    }

    private var tabGroupsMenu: some View {
        VStack(spacing: 0) {
            menuButton(
                "Tab Groups",
                icon: "chevron.left",
                dismissesMenu: false
            ) {
                isShowingTabGroupsMenu = false
            }

            menuDivider

            menuButton(
                "Save tabs as new group",
                icon: "plus",
                dismissesMenu: false
            ) {
                browser.saveCurrentTabsAsGroup()
            }

            if !browser.tabGroups.isEmpty {
                menuDivider
                ForEach(browser.tabGroups) { group in
                    menuButton(group.title, icon: "square.grid.2x2") {
                        browser.openTabGroup(group)
                    }
                }
            }
        }
    }

    private var zoomRow: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .frame(width: 17)
            Text("Zoom")
                .font(.system(size: 13))
            Spacer(minLength: 4)
            menuSquareButton("minus", label: "Zoom out") { adjustZoom(by: -10) }
            Text("\(zoomPercent)%")
                .font(.system(size: 13))
                .frame(width: 44)
            menuSquareButton("plus", label: "Zoom in") { adjustZoom(by: 10) }
            Rectangle()
                .fill(Color.white.opacity(0.18))
                .frame(width: 1, height: 28)
            menuSquareButton("arrow.up.left.and.arrow.down.right", label: "Full screen") {
                isShowingMenu = false
            }
        }
        .foregroundStyle(HeliumTheme.primaryText)
        .padding(.horizontal, 12)
        .frame(height: 44)
    }

    private func menuSquareButton(
        _ icon: String,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 29, height: 29)
                .background(
                    Color.white.opacity(0.07),
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func menuButton(
        _ title: String,
        icon: String,
        shortcut: String? = nil,
        disclosure: Bool = false,
        dismissesMenu: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            if dismissesMenu { isShowingMenu = false }
            action()
        } label: {
            BrowserMenuRow(
                title: title,
                icon: icon,
                shortcut: shortcut,
                showsDisclosure: disclosure
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private var menuDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.20))
            .frame(height: 0.75)
            .padding(.vertical, 5)
    }

    private func compactInfoPopover(icon: String, title: String, detail: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundStyle(HeliumTheme.primaryText)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(HeliumTheme.secondaryText)
            }
        }
        .padding(16)
        .frame(width: 270, alignment: .leading)
        .background(HeliumTheme.raised)
        .environment(\.colorScheme, .dark)
    }

    private func chromeIcon(_ systemName: String, rotation: Double = 0) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 13, weight: .medium))
            .rotationEffect(.degrees(rotation))
            .foregroundStyle(HeliumTheme.secondaryText)
            .frame(width: 29, height: 30)
            .contentShape(Rectangle())
    }

    private func adjustZoom(by amount: Int) {
        zoomPercent = min(max(zoomPercent + amount, 25), 500)
        tab.webView.pageZoom = CGFloat(zoomPercent) / 100
    }

    private func presentPrintPanel() {
        let controller = UIPrintInteractionController.shared
        controller.printFormatter = tab.webView.viewPrintFormatter()
        controller.present(
            from: CGRect(x: tab.webView.bounds.midX, y: 0, width: 1, height: 1),
            in: tab.webView,
            animated: true,
            completionHandler: nil
        )
    }

    private var supportsMultipleWindows: Bool {
        UIDevice.current.userInterfaceIdiom == .pad && UIApplication.shared.supportsMultipleScenes
    }
}

private struct BrowserMenuRow: View {
    let title: String
    let icon: String
    var shortcut: String? = nil
    var showsDisclosure = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 18)
            Text(title)
                .font(.system(size: 13))
                .lineLimit(1)
            Spacer(minLength: 4)
            if let shortcut {
                Text(shortcut)
                    .font(.system(size: 12))
                    .foregroundStyle(HeliumTheme.secondaryText)
            }
            if showsDisclosure {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(HeliumTheme.secondaryText)
            }
        }
        .foregroundStyle(HeliumTheme.primaryText)
        .padding(.horizontal, 12)
        .frame(height: 29)
        .contentShape(Rectangle())
    }
}

private struct AddressField: View {
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    let displayOverride: String?
    let onNavigate: () -> Void

    @FocusState private var isFocused: Bool
    @State private var text = ""

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: tab.url == nil && displayOverride == nil ? "magnifyingglass" : "globe")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(HeliumTheme.secondaryText)
                .frame(width: 17, height: 17)
                .accessibilityHidden(true)

            TextField("Search \(browser.preferences.searchEngine.displayName) or type a URL", text: $text)
                .font(.system(size: 13))
                .foregroundStyle(HeliumTheme.primaryText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.webSearch)
                .submitLabel(.go)
                .focused($isFocused)
                .onSubmit {
                    onNavigate()
                    browser.navigate(text, in: tab)
                    isFocused = false
                }
                .onChange(of: isFocused) { _, focused in
                    text = focused ? editableText : displayText
                }
                .onChange(of: tab.url) { _, _ in
                    if !isFocused { text = displayText }
                }
                .onChange(of: displayOverride) { _, _ in
                    if !isFocused { text = displayText }
                }

            if isFocused, !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(HeliumTheme.tertiaryText)
                        .frame(width: 18, height: 18)
                }
                .accessibilityLabel("Clear address")
            } else if displayOverride == nil, tab.url != nil {
                Button {
                    browser.toggleBookmark(for: tab)
                } label: {
                    Image(systemName: isBookmarked ? "star.fill" : "star")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isBookmarked ? Color.yellow : HeliumTheme.secondaryText)
                        .frame(width: 18, height: 18)
                }
                .accessibilityLabel(isBookmarked ? "Remove bookmark" : "Add bookmark")
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 27)
        .background(HeliumTheme.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(
                    showsNewTabFocusRing ? HeliumTheme.focus : HeliumTheme.border,
                    lineWidth: showsNewTabFocusRing ? 1.5 : 1
                )
        }
        .onAppear { text = displayText }
    }

    private var showsNewTabFocusRing: Bool {
        isFocused || (tab.url == nil && displayOverride == nil)
    }

    private var displayText: String {
        if let displayOverride { return displayOverride }
        guard let url = tab.url else { return "" }
        return url.host(percentEncoded: false) ?? url.absoluteString
    }

    private var editableText: String {
        displayOverride ?? tab.url?.absoluteString ?? ""
    }

    private var isBookmarked: Bool {
        guard let url = tab.url else { return false }
        return browser.isBookmarked(url)
    }
}
