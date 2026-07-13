import SwiftUI

struct BrowserRootView: View {
    @EnvironmentObject private var browser: BrowserStore
    @State private var sheet: BrowserSheet?
    @State private var isShowingSettings = false
    @State private var isRailOverlayPresented = false

    @AppStorage("helium.browser.layout") private var browserLayout = "Classic"
    @AppStorage("helium.browser.verticalTabsRight") private var verticalTabsRight = false
    @AppStorage("helium.browser.roundedContent") private var roundedWebContent = true
    @AppStorage("helium.browser.framelessMode") private var framelessMode = false
    @AppStorage("helium.browser.bookmarksBar") private var bookmarksBar = "Only show on New Tab page"
    @AppStorage("helium.browser.tabGroupsInBookmarks") private var showBookmarkGroups = true
    @AppStorage("helium.verticalTabs.collapsed") private var verticalTabsCollapsed = true

    private var usesVerticalTabs: Bool { browserLayout == "Vertical" }

    var body: some View {
        GeometryReader { proxy in
            let mode = BrowserShellMode(
                width: proxy.size.width,
                idiom: UIDevice.current.userInterfaceIdiom
            )

            ZStack {
                Group {
                    if let tab = browser.selectedTab {
                        browserView(tab: tab, mode: mode)
                    } else {
                        ProgressView()
                            .tint(HeliumTheme.primaryText)
                            .task { browser.newTab() }
                    }
                }

                if usesVerticalTabs, mode.usesOverlayRail, isRailOverlayPresented {
                    Color.black.opacity(0.52)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { dismissRailOverlay() }
                        .accessibilityHidden(true)

                    TabStrip(
                        isExpanded: overlayExpansionBinding,
                        isShowingSettings: $isShowingSettings,
                        isPhoneOverlay: true,
                        isRightAligned: verticalTabsRight
                    )
                    .environmentObject(browser)
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity,
                        alignment: verticalTabsRight ? .trailing : .leading
                    )
                    .transition(.move(edge: verticalTabsRight ? .trailing : .leading).combined(with: .opacity))
                    .zIndex(200)
                }
            }
            .background(HeliumTheme.window)
            .onChange(of: browserLayout) { _, _ in dismissRailOverlay() }
            .onChange(of: verticalTabsRight) { _, _ in dismissRailOverlay() }
            .onChange(of: browser.selectedTabID) { _, _ in
                if mode.usesOverlayRail { dismissRailOverlay() }
            }
            .onChange(of: isShowingSettings) { _, _ in
                if mode.usesOverlayRail { dismissRailOverlay() }
            }
        }
        .background(HeliumTheme.window.ignoresSafeArea())
        .sheet(item: $sheet) { destination in
            switch destination {
            case .shields:
                if let tab = browser.selectedTab {
                    ShieldsPanel(tab: tab)
                        .environmentObject(browser)
                        .presentationDetents([.height(430), .large])
                        .presentationDragIndicator(.visible)
                }
            case .library:
                LibraryView()
                    .environmentObject(browser)
            }
        }
    }

    @ViewBuilder
    private func browserView(tab: BrowserTab, mode: BrowserShellMode) -> some View {
        if usesVerticalTabs {
            HStack(spacing: 0) {
                if !verticalTabsRight {
                    verticalRail(mode: mode)
                }

                mainBrowserColumn(
                    tab: tab,
                    mode: mode,
                    hasLeadingRailToggleOverlap: !verticalTabsRight,
                    hasTrailingRailToggleOverlap: verticalTabsRight
                )

                if verticalTabsRight {
                    verticalRail(mode: mode)
                }
            }
        } else {
            VStack(spacing: 0) {
                HorizontalTabStrip(isShowingSettings: $isShowingSettings)
                    .environmentObject(browser)

                mainBrowserColumn(
                    tab: tab,
                    mode: mode,
                    hasLeadingRailToggleOverlap: false,
                    hasTrailingRailToggleOverlap: false
                )
            }
        }
    }

    @ViewBuilder
    private func verticalRail(mode: BrowserShellMode) -> some View {
        if mode.usesOverlayRail {
            TabStrip(
                isExpanded: collapsedRailBinding,
                isShowingSettings: $isShowingSettings,
                isRightAligned: verticalTabsRight
            )
            .environmentObject(browser)
        } else {
            TabStrip(
                isExpanded: persistentExpansionBinding,
                isShowingSettings: $isShowingSettings,
                isRightAligned: verticalTabsRight
            )
            .environmentObject(browser)
        }
    }

    private func mainBrowserColumn(
        tab: BrowserTab,
        mode: BrowserShellMode,
        hasLeadingRailToggleOverlap: Bool,
        hasTrailingRailToggleOverlap: Bool
    ) -> some View {
        let showsBookmarks = shouldShowBookmarksBar(for: tab)

        return ZStack(alignment: .top) {
            workspace(tab: tab, mode: mode)
                .padding(.top, 34 + (showsBookmarks ? 28 : 0))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .zIndex(0)

            if showsBookmarks {
                BookmarksBar(tab: tab, isShowingSettings: $isShowingSettings)
                    .environmentObject(browser)
                    .padding(.top, 34)
                    .zIndex(50)
            }

            BrowserChrome(
                tab: tab,
                isShowingSettings: $isShowingSettings,
                sheet: $sheet,
                hasLeadingRailToggleOverlap: hasLeadingRailToggleOverlap,
                hasTrailingRailToggleOverlap: hasTrailingRailToggleOverlap,
                verticalRailExpanded: usesVerticalTabs && !mode.usesOverlayRail && !verticalTabsCollapsed
            )
            .environmentObject(browser)
            .zIndex(100)
        }
    }

    private func shouldShowBookmarksBar(for tab: BrowserTab) -> Bool {
        let hasItems = !browser.bookmarks.isEmpty || (showBookmarkGroups && !browser.tabGroups.isEmpty)
        guard !isShowingSettings, hasItems else { return false }
        switch bookmarksBar {
        case "Always":
            return true
        case "Only show on New Tab page":
            return tab.url == nil
        default:
            return false
        }
    }

    @ViewBuilder
    private func workspace(tab: BrowserTab, mode: BrowserShellMode) -> some View {
        let content = Group {
            if isShowingSettings {
                SettingsView()
                    .environmentObject(browser)
            } else {
                BrowserWorkspace(
                    primaryTab: tab,
                    splitTab: mode.supportsSplitView ? browser.splitTab : nil
                )
            }
        }
        .background(HeliumTheme.content)

        if roundedWebContent, !framelessMode {
            content
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(HeliumTheme.border, lineWidth: 0.75)
                }
                .padding(.trailing, 4)
                .padding(.bottom, 4)
        } else {
            content
        }
    }

    private var persistentExpansionBinding: Binding<Bool> {
        Binding(
            get: { !verticalTabsCollapsed },
            set: { verticalTabsCollapsed = !$0 }
        )
    }

    private var collapsedRailBinding: Binding<Bool> {
        Binding(
            get: { false },
            set: { requestedExpansion in
                guard requestedExpansion else { return }
                withAnimation(.easeInOut(duration: 0.2)) {
                    isRailOverlayPresented = true
                }
            }
        )
    }

    private var overlayExpansionBinding: Binding<Bool> {
        Binding(
            get: { true },
            set: { requestedExpansion in
                guard !requestedExpansion else { return }
                dismissRailOverlay()
            }
        )
    }

    private func dismissRailOverlay() {
        withAnimation(.easeInOut(duration: 0.18)) {
            isRailOverlayPresented = false
        }
    }
}

private struct BookmarksBar: View {
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    @Binding var isShowingSettings: Bool
    @AppStorage("helium.browser.tabGroupsInBookmarks") private var showBookmarkGroups = true

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                if showBookmarkGroups, !browser.tabGroups.isEmpty {
                    Menu {
                        ForEach(browser.tabGroups) { group in
                            Button {
                                browser.openTabGroup(group)
                                isShowingSettings = false
                            } label: {
                                Label(group.title, systemImage: "square.grid.2x2")
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "square.grid.2x2")
                                .font(.system(size: 10, weight: .medium))
                            Text("Tab groups")
                                .font(.system(size: 11.5))
                        }
                        .foregroundStyle(HeliumTheme.secondaryText)
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                    }
                    .accessibilityLabel("Tab groups")
                }

                ForEach(browser.bookmarks) { bookmark in
                    Button {
                        isShowingSettings = false
                        browser.navigate(bookmark.url.absoluteString, in: tab)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "globe")
                                .font(.system(size: 10, weight: .medium))
                            Text(bookmark.title.isEmpty ? bookmark.url.host ?? bookmark.url.absoluteString : bookmark.title)
                                .font(.system(size: 11.5))
                                .lineLimit(1)
                        }
                        .foregroundStyle(HeliumTheme.secondaryText)
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(bookmark.title)
                }
            }
            .padding(.horizontal, 5)
        }
        .frame(height: 28)
        .background(HeliumTheme.toolbar)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(HeliumTheme.border)
                .frame(height: 0.5)
        }
    }
}

private enum BrowserShellMode: Equatable {
    case tablet
    case phone

    init(width: CGFloat, idiom: UIUserInterfaceIdiom) {
        self = idiom == .phone || width < 560 ? .phone : .tablet
    }

    var usesOverlayRail: Bool { self == .phone }
    var supportsSplitView: Bool { self == .tablet }
}

private struct BrowserWorkspace: View {
    @ObservedObject var primaryTab: BrowserTab
    var splitTab: BrowserTab?

    var body: some View {
        HStack(spacing: 0) {
            BrowserPage(tab: primaryTab)
            if let splitTab, splitTab.id != primaryTab.id {
                Divider()
                BrowserPage(tab: splitTab)
            }
        }
    }
}

private struct BrowserPage: View {
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var tab: BrowserTab

    var body: some View {
        ZStack {
            if tab.url == nil {
                NewTabView(tab: tab)
                    .environmentObject(browser)
            } else {
                BrowserWebView(tab: tab)
                    .ignoresSafeArea(.keyboard, edges: .bottom)
            }

            if let error = tab.lastError {
                ContentUnavailableView {
                    Label("Couldn’t Open Page", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(error)
                } actions: {
                    Button("Try Again") { tab.reloadOrStop() }
                        .buttonStyle(.borderedProminent)
                }
                .padding()
                .background(.background)
            }
        }
        .overlay(alignment: .top) {
            if tab.isLoading {
                GeometryReader { proxy in
                    Capsule()
                        .fill(.tint)
                        .frame(width: max(8, proxy.size.width * tab.estimatedProgress), height: 2)
                        .animation(.easeOut(duration: 0.15), value: tab.estimatedProgress)
                }
                .frame(height: 2)
            }
        }
    }
}

enum BrowserSheet: String, Identifiable {
    case shields
    case library

    var id: String { rawValue }
}
