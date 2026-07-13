import SwiftUI

struct BrowserRootView: View {
    @EnvironmentObject private var browser: BrowserStore
    @State private var sheet: BrowserSheet?
    @State private var sheetTargetTabID: UUID?
    @State private var isShowingSettings = false
    @State private var isRailOverlayPresented = false
    @State private var isFramelessChromeRevealed = false
    @State private var isFullScreen = false
    @State private var focusedTabID: UUID?

    @AppStorage("helium.browser.layout") private var browserLayout = "Classic"
    @AppStorage("helium.browser.verticalTabsRight") private var verticalTabsRight = false
    @AppStorage("helium.browser.roundedContent") private var roundedWebContent = true
    @AppStorage("helium.browser.framelessMode") private var framelessMode = false
    @AppStorage("helium.browser.bookmarksBar") private var bookmarksBar = "Only show on New Tab page"
    @AppStorage("helium.browser.tabGroupsInBookmarks") private var showBookmarkGroups = true
    @AppStorage("helium.verticalTabs.collapsed") private var verticalTabsCollapsed = true
    @AppStorage("helium.browser.framelessPinSidebar") private var framelessPinSidebar = false
    @AppStorage("helium.browser.framelessPinTopBar") private var framelessPinTopBar = false

    private var layout: HeliumBrowserLayout {
        HeliumBrowserLayout(rawValue: browserLayout) ?? .classic
    }

    private var usesVerticalTabs: Bool { layout == .vertical }
    private var framelessTopBarIsVisible: Bool {
        !framelessMode || framelessPinTopBar || isFramelessChromeRevealed
    }
    private var framelessSidebarIsVisible: Bool {
        !framelessMode || framelessPinSidebar || isFramelessChromeRevealed
    }
    private var shellIsVisible: Bool {
        !isFullScreen && (framelessTopBarIsVisible || (usesVerticalTabs && framelessSidebarIsVisible))
    }

    var body: some View {
        GeometryReader { proxy in
            let mode = BrowserShellMode(
                width: proxy.size.width,
                idiom: UIDevice.current.userInterfaceIdiom
            )

            ZStack(alignment: .top) {
                Group {
                    if let tab = browser.selectedTab {
                        if shellIsVisible {
                            browserView(tab: tab, mode: mode)
                        } else {
                            immersiveBrowserView(tab: tab, mode: mode)
                        }
                    } else {
                        ProgressView()
                            .tint(HeliumTheme.primaryText)
                            .task { browser.newTab() }
                    }
                }

                if shellIsVisible,
                   framelessSidebarIsVisible,
                   usesVerticalTabs,
                   mode.usesOverlayRail,
                   isRailOverlayPresented {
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

                if isFullScreen {
                    immersiveControl(
                        icon: "arrow.down.right.and.arrow.up.left",
                        label: "Exit full screen"
                    ) {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            isFullScreen = false
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.top, 6)
                    .padding(.trailing, 8)
                    .zIndex(500)
                } else if framelessMode, !framelessTopBarIsVisible {
                    immersiveControl(icon: "chevron.down", label: "Show browser controls") {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            isFramelessChromeRevealed = true
                        }
                    }
                    .padding(.top, 3)
                    .zIndex(500)
                }
            }
            .background(HeliumTheme.window)
            .onAppear { normalizeFocusedTab(for: mode) }
            .onChange(of: mode) { _, newMode in
                normalizeFocusedTab(for: newMode)
            }
            .onChange(of: browserLayout) { _, _ in dismissRailOverlay() }
            .onChange(of: verticalTabsRight) { _, _ in dismissRailOverlay() }
            .onChange(of: browser.selectedTabID) { _, newValue in
                focusedTabID = newValue
                if mode.usesOverlayRail { dismissRailOverlay() }
            }
            .onChange(of: browser.splitTabID) { oldValue, newValue in
                if let oldValue, focusedTabID == oldValue {
                    focusedTabID = newValue ?? browser.selectedTabID
                }
                normalizeFocusedTab(for: mode)
            }
            .onChange(of: browser.tabs.map(\.id)) { _, _ in
                normalizeFocusedTab(for: mode)
            }
            .onChange(of: isShowingSettings) { _, _ in
                if mode.usesOverlayRail { dismissRailOverlay() }
            }
            .onChange(of: framelessMode) { _, enabled in
                if !enabled { isFramelessChromeRevealed = false }
            }
            .onChange(of: isFullScreen) { _, _ in dismissRailOverlay() }
        }
        .background(HeliumTheme.window.ignoresSafeArea())
        .sheet(item: $sheet) { destination in
            switch destination {
            case .shields:
                if let tab = sheetTargetTab ?? browser.selectedTab {
                    ShieldsPanel(tab: tab)
                        .environmentObject(browser)
                        .presentationDetents([.height(430), .large])
                        .presentationDragIndicator(.visible)
                }
            case .library(let section):
                LibraryView(initialSection: section)
                    .environmentObject(browser)
            case .clearBrowsingData:
                ClearBrowsingDataView()
                    .environmentObject(browser)
                    .presentationDetents([.height(430), .large])
                    .presentationDragIndicator(.visible)
            case .about:
                AboutHeliumView()
                    .presentationDetents([.height(360)])
                    .presentationDragIndicator(.visible)
            case .newTabCustomization:
                NewTabCustomizationView()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    @ViewBuilder
    private func browserView(tab: BrowserTab, mode: BrowserShellMode) -> some View {
        switch layout {
        case .vertical:
            HStack(spacing: 0) {
                if framelessSidebarIsVisible, !verticalTabsRight {
                    verticalRail(mode: mode)
                }

                mainBrowserColumn(
                    tab: tab,
                    mode: mode,
                    showsTopChrome: framelessTopBarIsVisible,
                    hasLeadingRailToggleOverlap: framelessSidebarIsVisible && !verticalTabsRight,
                    hasTrailingRailToggleOverlap: framelessSidebarIsVisible && verticalTabsRight
                )

                if framelessSidebarIsVisible, verticalTabsRight {
                    verticalRail(mode: mode)
                }
            }
        case .classic:
            VStack(spacing: 0) {
                if framelessTopBarIsVisible {
                    HorizontalTabStrip(isShowingSettings: $isShowingSettings, style: .classic)
                        .environmentObject(browser)
                }

                mainBrowserColumn(
                    tab: tab,
                    mode: mode,
                    layout: .classic,
                    showsTopChrome: framelessTopBarIsVisible,
                    hasLeadingRailToggleOverlap: false,
                    hasTrailingRailToggleOverlap: false
                )
            }
        case .compact:
            mainBrowserColumn(
                tab: tab,
                mode: mode,
                layout: .compact,
                showsTopChrome: framelessTopBarIsVisible,
                hasLeadingRailToggleOverlap: false,
                hasTrailingRailToggleOverlap: false
            )
        case .dynamic:
            mainBrowserColumn(
                tab: tab,
                mode: mode,
                layout: .dynamic,
                showsTopChrome: framelessTopBarIsVisible,
                hasLeadingRailToggleOverlap: false,
                hasTrailingRailToggleOverlap: false
            )
        }
    }

    private func immersiveBrowserView(tab: BrowserTab, mode: BrowserShellMode) -> some View {
        workspace(tab: tab, mode: mode, immersive: true)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(HeliumTheme.content)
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
        layout: HeliumBrowserLayout = .vertical,
        showsTopChrome: Bool,
        hasLeadingRailToggleOverlap: Bool,
        hasTrailingRailToggleOverlap: Bool
    ) -> some View {
        let commandTab = commandTarget(primaryTab: tab, mode: mode)
        let showsBookmarks = showsTopChrome && shouldShowBookmarksBar(for: commandTab)
        let showsDynamicTabs = showsTopChrome && layout == .dynamic && (browser.tabs.count > 1 || isShowingSettings)
        let dynamicTabsHeight: CGFloat = showsDynamicTabs ? 34 : 0
        let chromeHeight: CGFloat = showsTopChrome ? 34 : 0

        return ZStack(alignment: .top) {
            workspace(tab: tab, mode: mode)
                .padding(.top, chromeHeight + dynamicTabsHeight + (showsBookmarks ? 28 : 0))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .zIndex(0)

            if showsDynamicTabs {
                HorizontalTabStrip(isShowingSettings: $isShowingSettings, style: .dynamic)
                    .environmentObject(browser)
                    .padding(.top, chromeHeight)
                    .zIndex(40)
            }

            if showsBookmarks {
                BookmarksBar(tab: commandTab, isShowingSettings: $isShowingSettings)
                    .environmentObject(browser)
                    .padding(.top, chromeHeight + dynamicTabsHeight)
                    .zIndex(50)
            }

            if showsTopChrome {
                BrowserChrome(
                    tab: commandTab,
                    isShowingSettings: $isShowingSettings,
                    sheet: sheetBinding(for: commandTab),
                    style: layout == .compact ? .compact : .regular,
                    hasLeadingRailToggleOverlap: hasLeadingRailToggleOverlap,
                    hasTrailingRailToggleOverlap: hasTrailingRailToggleOverlap,
                    verticalRailExpanded: usesVerticalTabs && !mode.usesOverlayRail && !verticalTabsCollapsed,
                    showsFrameControls: framelessMode,
                    isFramePinned: framelessPinTopBar,
                    onToggleFramePin: { framelessPinTopBar.toggle() },
                    onHideFrame: {
                        guard !framelessPinTopBar else { return }
                        withAnimation(.easeInOut(duration: 0.18)) {
                            isFramelessChromeRevealed = false
                        }
                    },
                    onRequestFullScreen: {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            isFullScreen = true
                        }
                    }
                )
                .environmentObject(browser)
                .zIndex(100)
            }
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
    private func workspace(tab: BrowserTab, mode: BrowserShellMode, immersive: Bool = false) -> some View {
        let content = Group {
            if isShowingSettings {
                SettingsView()
                    .environmentObject(browser)
            } else {
                BrowserWorkspace(
                    primaryTab: tab,
                    splitTab: mode.supportsSplitView ? browser.splitTab : nil,
                    focusedTabID: $focusedTabID
                )
            }
        }
        .background(HeliumTheme.content)

        if roundedWebContent, !framelessMode, !immersive {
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

    private var sheetTargetTab: BrowserTab? {
        guard let sheetTargetTabID else { return nil }
        return browser.tabs.first { $0.id == sheetTargetTabID }
    }

    private func commandTarget(primaryTab: BrowserTab, mode: BrowserShellMode) -> BrowserTab {
        guard mode.supportsSplitView,
              let splitTab = browser.splitTab,
              splitTab.id != primaryTab.id,
              focusedTabID == splitTab.id
        else {
            return primaryTab
        }
        return splitTab
    }

    private func normalizeFocusedTab(for mode: BrowserShellMode) {
        guard let selectedTab = browser.selectedTab else {
            focusedTabID = nil
            return
        }

        guard mode.supportsSplitView,
              let splitTab = browser.splitTab,
              splitTab.id != selectedTab.id
        else {
            focusedTabID = selectedTab.id
            return
        }

        if focusedTabID != selectedTab.id && focusedTabID != splitTab.id {
            focusedTabID = selectedTab.id
        }
    }

    private func sheetBinding(for tab: BrowserTab) -> Binding<BrowserSheet?> {
        Binding(
            get: { sheet },
            set: { destination in
                if case .shields? = destination {
                    sheetTargetTabID = tab.id
                } else if destination == nil {
                    sheetTargetTabID = nil
                }
                sheet = destination
            }
        )
    }

    private func immersiveControl(
        icon: String,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(HeliumTheme.primaryText)
                .frame(width: 36, height: 22)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay { Capsule().stroke(HeliumTheme.border, lineWidth: 0.75) }
                .shadow(color: .black.opacity(0.28), radius: 5, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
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

enum HeliumBrowserLayout: String, CaseIterable {
    case classic = "Classic"
    case compact = "Compact"
    case vertical = "Vertical"
    case dynamic = "Dynamic"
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
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var primaryTab: BrowserTab
    var splitTab: BrowserTab?
    @Binding var focusedTabID: UUID?

    @State private var splitRatio: CGFloat = 0.5
    @State private var dragStartRatio: CGFloat?
    @State private var primaryIsLeading = true

    var body: some View {
        Group {
            if let splitTab, splitTab.id != primaryTab.id {
                GeometryReader { proxy in
                    let dividerWidth: CGFloat = 10
                    let availableWidth = max(0, proxy.size.width - dividerWidth)
                    let leadingWidth = availableWidth * splitRatio
                    let trailingWidth = availableWidth - leadingWidth

                    HStack(spacing: 0) {
                        splitPane(
                            tab: primaryIsLeading ? primaryTab : splitTab
                        )
                        .frame(width: leadingWidth)

                        splitDivider(totalWidth: max(proxy.size.width, 1))

                        splitPane(
                            tab: primaryIsLeading ? splitTab : primaryTab
                        )
                        .frame(width: trailingWidth)
                    }
                }
            } else {
                BrowserPage(tab: primaryTab)
            }
        }
        .onAppear { normalizeFocus() }
        .onChange(of: primaryTab.id) { _, _ in normalizeFocus() }
        .onChange(of: splitTab?.id) { oldValue, newValue in
            if newValue == nil {
                splitRatio = 0.5
                primaryIsLeading = true
            }
            if let oldValue, focusedTabID == oldValue {
                focusedTabID = newValue ?? primaryTab.id
            }
            normalizeFocus()
        }
    }

    private func splitPane(tab: BrowserTab) -> some View {
        let isFocused = focusedTabID == tab.id || (focusedTabID == nil && tab.id == primaryTab.id)

        return BrowserPage(tab: tab)
            .overlay {
                Rectangle()
                    .stroke(
                        isFocused ? HeliumTheme.focus.opacity(0.88) : Color.clear,
                        lineWidth: 2
                    )
                    .allowsHitTesting(false)
            }
            .simultaneousGesture(
                TapGesture().onEnded { focusedTabID = tab.id },
                including: .all
            )
            .accessibilityAddTraits(isFocused ? .isSelected : [])
            .accessibilityValue(isFocused ? "Active split pane" : "Inactive split pane")
    }

    private func splitDivider(totalWidth: CGFloat) -> some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(HeliumTheme.toolbar)
            Capsule()
                .fill(HeliumTheme.tertiaryText.opacity(0.8))
                .frame(width: 2, height: 34)
                .frame(maxHeight: .infinity)

            Menu {
                Button("Focus left pane", systemImage: "rectangle.leadinghalf.inset.filled") {
                    focusedTabID = primaryIsLeading ? primaryTab.id : splitTab?.id
                }
                Button("Focus right pane", systemImage: "rectangle.trailinghalf.inset.filled") {
                    focusedTabID = primaryIsLeading ? splitTab?.id : primaryTab.id
                }
                Button("Swap panes", systemImage: "arrow.left.arrow.right") {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        primaryIsLeading.toggle()
                    }
                }
                Divider()
                Button("Exit split view", systemImage: "rectangle") {
                    browser.splitTabID = nil
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(HeliumTheme.primaryText)
                    .frame(width: 24, height: 24)
                    .background(HeliumTheme.raised, in: Circle())
                    .overlay { Circle().stroke(HeliumTheme.border, lineWidth: 0.75) }
            }
            .buttonStyle(.plain)
            .offset(y: 8)
            .accessibilityLabel("Split view options")
        }
        .frame(width: 10)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    if dragStartRatio == nil { dragStartRatio = splitRatio }
                    let start = dragStartRatio ?? splitRatio
                    splitRatio = min(max(start + value.translation.width / totalWidth, 0.22), 0.78)
                }
                .onEnded { _ in dragStartRatio = nil }
        )
    }

    private func normalizeFocus() {
        guard let splitTab, splitTab.id != primaryTab.id else {
            focusedTabID = primaryTab.id
            return
        }
        if focusedTabID != primaryTab.id && focusedTabID != splitTab.id {
            focusedTabID = primaryTab.id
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

enum BrowserSheet: Identifiable {
    case shields
    case library(LibrarySection)
    case clearBrowsingData
    case about
    case newTabCustomization

    var id: String {
        switch self {
        case .shields: "shields"
        case .library(let section): "library-\(section.rawValue)"
        case .clearBrowsingData: "clear-browsing-data"
        case .about: "about"
        case .newTabCustomization: "new-tab-customization"
        }
    }
}
