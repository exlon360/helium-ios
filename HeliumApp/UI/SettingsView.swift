import SwiftUI
import UIKit
import HeliumCore

struct SettingsView: View {
    @EnvironmentObject private var browser: BrowserStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var selectedCategory: SettingsCategory = .appearance
    @State private var selectedSubpage: SettingsSubpage?
    @State private var searchText = ""
    @State private var isCategoryDrawerPresented = false
    @State private var isSearchPresented = false
    @State private var showingClearConfirmation = false
    @State private var showingResetConfirmation = false
    @State private var showingAddAlwaysActiveSite = false
    @State private var newAlwaysActiveSite = ""
    @State private var isClearing = false
    @State private var pendingSearchAnchor: String?
    @FocusState private var isSearchFocused: Bool

    // These keys are intentionally shared with the browser shell. Settings changes
    // should alter the live chrome rather than remain cosmetic preferences.
    @AppStorage("helium.theme") private var theme = "System"
    @AppStorage("helium.profile.name") private var profileName = "You"
    @AppStorage("helium.browser.layout") private var browserLayout = "Classic"
    @AppStorage("helium.browser.verticalTabsRight") private var verticalTabsRight = false
    @AppStorage("helium.browser.centerAddressBar") private var centerAddressBar = false
    @AppStorage("helium.browser.minimalAddressBar") private var minimalAddressBar = false
    @AppStorage("helium.browser.framelessMode") private var framelessMode = false
    @AppStorage("helium.browser.roundedContent") private var roundedWebContent = true
    @AppStorage("helium.browser.showHomeButton") private var showHomeButton = false
    @AppStorage("helium.browser.bookmarksBar") private var bookmarksBar = "Only show on New Tab page"
    @AppStorage("helium.browser.tabGroupsInBookmarks") private var showBookmarkGroups = true
    @AppStorage("helium.browser.sidePanels") private var sidePanel = "Right"
    @AppStorage("helium.browser.tabPreviews") private var showTabPreviews = true
    @AppStorage("helium.browser.tabMemoryUsage") private var showTabMemoryUsage = false
    @AppStorage("helium.browser.fontSize") private var fontSize = "Medium (Recommended)"
    @AppStorage("helium.browser.pageZoom") private var pageZoom = "100%"
    @AppStorage("helium.browser.openTabsNextToActive") private var openTabsNextToActive = false
    @AppStorage("helium.browser.ctrlTabMRU") private var ctrlTabMRU = false
    @AppStorage("helium.browser.quickLinkCopying") private var quickLinkCopying = true
    @AppStorage("helium.browser.commandSTogglesVerticalTabs") private var commandSTogglesVerticalTabs = true
    @AppStorage("helium.browser.automaticallyPinTabGroups") private var automaticallyPinTabGroups = true
    @AppStorage("helium.browser.splitViewDragAndDrop") private var splitViewDragAndDrop = true
    @AppStorage("helium.browser.framelessPinSidebar") private var framelessPinSidebar = false
    @AppStorage("helium.browser.framelessPinTopBar") private var framelessPinTopBar = false
    @AppStorage("helium.browser.nativeFrameMaterials") private var nativeFrameMaterials = false
    @AppStorage("helium.browser.standardFont") private var standardFont = "System"
    @AppStorage("helium.browser.minimumFontSize") private var minimumFontSize = "None"
    @AppStorage("helium.performance.issueAlerts") private var performanceIssueAlerts = true
    @AppStorage("helium.performance.inactiveTabsAppearance") private var inactiveTabsAppearance = true
    @AppStorage("helium.performance.memorySaver") private var memorySaver = true
    @AppStorage("helium.performance.memorySaverMode") private var memorySaverMode = "Balanced (recommended)"
    @AppStorage("helium.performance.energySaver") private var energySaver = true
    @AppStorage("helium.performance.energySaverMode") private var energySaverMode = "Turn on only when your battery is at 20% or lower"
    @AppStorage("helium.performance.preloadPages") private var preloadPages = false
    @AppStorage("helium.performance.cpuOverride") private var cpuOverride = "Don't override"
    @AppStorage("helium.performance.alwaysActiveSites") private var alwaysActiveSitesStorage = ""
    @AppStorage("helium.startup.behavior") private var startupBehavior = "Open the New Tab page"
    @AppStorage("helium.search.suggestions") private var searchSuggestions = true
    @AppStorage("helium.accessibility.fullKeyboardAccess") private var fullKeyboardAccess = true
    @AppStorage("helium.accessibility.focusHighlight") private var focusHighlight = false
    @AppStorage("helium.accessibility.caretBrowsing") private var caretBrowsing = false
    @AppStorage("helium.accessibility.imageDescriptions") private var imageDescriptions = false
    @AppStorage("helium.accessibility.backgroundActionToasts") private var backgroundActionToasts = true
    @AppStorage("helium.system.backgroundActivity") private var backgroundActivity = true
    @AppStorage("helium.system.graphicsAcceleration") private var graphicsAcceleration = true
    @AppStorage("helium.system.tabHighlightsLinks") private var tabHighlightsLinks = true
    @AppStorage("helium.system.warnBeforeQuitting") private var warnBeforeQuitting = true
    @AppStorage("helium.downloads.askWhereToSave") private var askWhereToSave = false
    @AppStorage("helium.downloads.showWhenFinished") private var showDownloadsWhenFinished = true
    @AppStorage("helium.languages.spellCheck") private var spellCheck = true
    @AppStorage(HeliumOnboardingKeys.servicesEnabled) private var servicesEnabled = true
    @AppStorage(HeliumOnboardingKeys.servicesConsent) private var servicesConsent = false
    @AppStorage(HeliumOnboardingKeys.bangsUpdates) private var bangsUpdates = true
    @AppStorage(HeliumOnboardingKeys.filterUpdates) private var filterUpdates = true
    @AppStorage("helium.services.ext_proxy") private var extensionProxy = true
    @AppStorage("helium.services.browser_updates") private var browserUpdates = true
    @AppStorage("helium.services.spellcheck_files") private var spellcheckFiles = true
    @AppStorage("helium.services.origin_override") private var servicesOriginOverride = ""

    var body: some View {
        GeometryReader { proxy in
            if usesPersistentSidebar(for: proxy.size.width) {
                HStack(spacing: 0) {
                    persistentCategorySidebar
                        .frame(width: 240)

                    VStack(spacing: 0) {
                        settingsToolbar(showsMenuButton: false)
                        settingsContent
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(SettingsPalette.page)
            } else {
                ZStack(alignment: .leading) {
                    VStack(spacing: 0) {
                        settingsToolbar(showsMenuButton: true)
                        settingsContent
                    }

                    if isCategoryDrawerPresented {
                        drawerScrim
                        categoryDrawer(width: drawerWidth(for: proxy.size.width))
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(SettingsPalette.page)
            }
        }
        .foregroundStyle(HeliumTheme.primaryText)
        .animation(.easeOut(duration: 0.18), value: isCategoryDrawerPresented)
        .confirmationDialog(
            "Clear history, cookies, caches, and website storage?",
            isPresented: $showingClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("Clear Browsing Data", role: .destructive, action: clearBrowsingData)
        }
        .confirmationDialog(
            "Restore Helium settings to their original defaults?",
            isPresented: $showingResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("Reset settings", role: .destructive, action: restoreSettingsDefaults)
        }
        .alert("Add site", isPresented: $showingAddAlwaysActiveSite) {
            TextField("example.com", text: $newAlwaysActiveSite)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Cancel", role: .cancel) {
                newAlwaysActiveSite = ""
            }
            Button("Add") {
                addAlwaysActiveSite()
            }
            .disabled(normalizedAlwaysActiveSite.isEmpty)
        } message: {
            Text("Sites you add will always stay active and memory won't be freed up from them.")
        }
    }

    private func settingsToolbar(showsMenuButton: Bool) -> some View {
        Group {
            if showsMenuButton {
                HStack(spacing: 4) {
                    Button {
                        isSearchFocused = false
                        isCategoryDrawerPresented.toggle()
                    } label: {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 18, weight: .regular))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isCategoryDrawerPresented ? "Close settings categories" : "Show settings categories")

                    Text("Settings")
                        .font(.system(size: 23, weight: .semibold))
                        .lineLimit(1)

                    Spacer(minLength: 10)

                    if isSearchPresented {
                        searchField
                            .frame(maxWidth: horizontalSizeClass == .regular ? 264 : .infinity)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    } else {
                        Button {
                            withAnimation(.easeOut(duration: 0.16)) {
                                isSearchPresented = true
                            }
                            Task { @MainActor in isSearchFocused = true }
                        } label: {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 15, weight: .medium))
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Search settings")
                    }
                }
                .padding(.leading, 11)
                .padding(.trailing, 33)
            } else {
                searchField
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 28)
            }
        }
        .frame(height: showsMenuButton ? 54 : 48)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(SettingsPalette.border)
                .frame(height: 1)
        }
    }

    private var drawerScrim: some View {
        Color.black.opacity(0.28)
            .contentShape(Rectangle())
            .onTapGesture {
                isCategoryDrawerPresented = false
            }
            .transition(.opacity)
            .accessibilityHidden(true)
    }

    private var persistentCategorySidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Settings")
                .font(.system(size: 22, weight: .semibold))
                .padding(.horizontal, 18)
                .frame(height: 48, alignment: .leading)

            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 2) {
                    ForEach(filteredCategories) { category in
                        categoryButton(category)
                    }

                    if filteredCategories.isEmpty {
                        Text("No matching categories")
                            .font(.system(size: 13))
                            .foregroundStyle(HeliumTheme.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(18)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 16)
            }
        }
        .frame(maxHeight: .infinity)
        .background(SettingsPalette.drawer)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(SettingsPalette.border)
                .frame(width: 1)
        }
    }

    private func categoryDrawer(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    isCategoryDrawerPresented = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close settings categories")

                Text("Settings")
                    .font(.system(size: 20, weight: .semibold))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(height: 54)

            if !searchText.isEmpty {
                searchField
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }

            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 2) {
                    ForEach(filteredCategories) { category in
                        categoryButton(category)
                    }

                    if filteredCategories.isEmpty {
                        Text("No matching categories")
                            .font(.system(size: 13))
                            .foregroundStyle(HeliumTheme.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(18)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 16)
            }
        }
        .frame(width: width)
        .frame(maxHeight: .infinity)
        .background(SettingsPalette.drawer)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(SettingsPalette.border)
                .frame(width: 1)
        }
        .shadow(color: .black.opacity(0.36), radius: 18, x: 8)
    }

    private func categoryButton(_ category: SettingsCategory) -> some View {
        Button {
            selectCategory(category)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: category.symbol)
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 20)
                Text(category.rawValue)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(
                selectedCategory == category
                    ? HeliumTheme.primaryText
                    : HeliumTheme.secondaryText
            )
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(
                selectedCategory == category ? HeliumTheme.selected : Color.clear,
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selectedCategory == category ? .isSelected : [])
    }

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(HeliumTheme.secondaryText)

            TextField("Search settings", text: $searchText)
                .font(.system(size: 13.5))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isSearchFocused)
                .submitLabel(.search)
                .onSubmit { openFirstSearchResult() }

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(HeliumTheme.secondaryText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear settings search")
            } else {
                Button {
                    isSearchFocused = false
                    withAnimation(.easeOut(duration: 0.16)) {
                        isSearchPresented = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(HeliumTheme.secondaryText)
                        .frame(width: 24, height: 32)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close settings search")
            }
        }
        .padding(.leading, 11)
        .padding(.trailing, 4)
        .frame(height: 34)
        .background(
            SettingsPalette.field,
            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(HeliumTheme.focus, lineWidth: 1.5)
        }
    }

    private var settingsContent: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                Group {
                    if normalizedSearchQuery.isEmpty {
                        categoryDetail
                    } else {
                        searchResultsDetail
                    }
                }
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, horizontalSizeClass == .regular ? 28 : 16)
                .padding(.top, horizontalSizeClass == .regular ? 24 : 20)
                .padding(.bottom, 36)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: pendingSearchAnchor) { _, anchor in
                guard let anchor else { return }
                Task { @MainActor in
                    // Let the selected category/subpage replace the search
                    // results before resolving the destination row.
                    try? await Task.sleep(for: .milliseconds(100))
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(SettingsSearchAnchor.row(anchor), anchor: .center)
                    }
                    pendingSearchAnchor = nil
                }
            }
        }
    }

    private func drawerWidth(for availableWidth: CGFloat) -> CGFloat {
        min(300, max(260, availableWidth - 48))
    }

    private func usesPersistentSidebar(for availableWidth: CGFloat) -> Bool {
        horizontalSizeClass == .regular && availableWidth >= 700
    }

    private func selectCategory(_ category: SettingsCategory) {
        selectedCategory = category
        selectedSubpage = nil
        searchText = ""
        isSearchPresented = false
        isCategoryDrawerPresented = false
        isSearchFocused = false
    }

    @ViewBuilder
    private var categoryDetail: some View {
        if let selectedSubpage {
            subpageDetail(selectedSubpage)
        } else {
            switch selectedCategory {
            case .profiles:
                profilesSection
            case .appearance:
                appearanceSection
            case .privacy:
                privacySection
            case .performance:
                performanceSection
            case .searchEngine:
                searchEngineSection
            case .defaultBrowser:
                defaultBrowserSection
            case .onStartup:
                startupSection
            case .languages:
                languagesSection
            case .downloads:
                downloadsSection
            case .accessibility:
                accessibilitySection
            case .system:
                systemSection
            case .reset:
                resetSection
            case .extensions:
                informationalSection(
                    title: "Extensions",
                    rows: [("Browser extensions", "Desktop Chromium extensions are not available in this WebKit-based port.")]
                )
            case .about:
                aboutSection
            }
        }
    }

    private var profilesSection: some View {
        settingsSection(title: "Profiles") {
            SettingsValueRow(title: displayedProfileName, value: "")
            SettingsDivider()
            Button {
                selectedSubpage = .customizeProfile
            } label: {
                SettingsNavigationRow(title: "Customize profile")
            }
            .buttonStyle(.plain)
            SettingsDivider()
            Button {
                selectedSubpage = .importData
            } label: {
                SettingsNavigationRow(title: "Import bookmarks and settings")
            }
            .buttonStyle(.plain)
        }
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 24) {
            settingsSection(title: "Appearance") {
                Menu {
                    ForEach(["System", "Light", "Dark"], id: \.self) { option in
                        Button {
                            theme = option
                        } label: {
                            if theme == option {
                                Label(option, systemImage: "checkmark")
                            } else {
                                Text(option)
                            }
                        }
                    }
                } label: {
                    SettingsNavigationRow(title: "Theme", value: theme)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Theme, \(theme)")
                SettingsDivider()
                Button {
                    selectedSubpage = .toolbar
                } label: {
                    SettingsNavigationRow(title: "Customize your toolbar")
                }
                .buttonStyle(.plain)
                SettingsDivider()
                SettingsPickerRow(
                    title: "Browser layout",
                    selection: $browserLayout,
                    options: ["Classic", "Dynamic", "Compact", "Vertical"]
                )
                if browserLayout == "Vertical" {
                    SettingsToggleRow(title: "Show vertical tabs on right side", isOn: $verticalTabsRight, inset: true)
                }
                SettingsToggleRow(title: "Center the address bar", isOn: $centerAddressBar, inset: true)
                SettingsToggleRow(title: "Minimal address bar", isOn: $minimalAddressBar, inset: true)
                SettingsToggleRow(
                    title: "Frameless mode",
                    subtitle: "Automatically hide browser UI until you hover the window edge",
                    isOn: $framelessMode
                )
                if framelessMode {
                    SettingsToggleRow(title: "Always show the sidebar", isOn: $framelessPinSidebar, inset: true)
                    SettingsToggleRow(title: "Always show the top bar", isOn: $framelessPinTopBar, inset: true)
                }
                SettingsDivider()
                SettingsToggleRow(title: "Show a rounded frame around web contents", isOn: $roundedWebContent)
                SettingsDivider()
                SettingsToggleRow(
                    title: "Use native frame materials (experimental)",
                    subtitle: "Applies native materials to browser frame surfaces. May cause UI clarity issues.",
                    isOn: $nativeFrameMaterials
                )
                SettingsDivider()
                SettingsToggleRow(title: "Show home button", isOn: $showHomeButton)
                SettingsDivider()
                SettingsPickerRow(
                    title: "Bookmarks bar",
                    selection: $bookmarksBar,
                    options: ["Always", "Only show on New Tab page", "Never"]
                )
                SettingsToggleRow(title: "Show tab groups in bookmarks bar", isOn: $showBookmarkGroups)
                SettingsDivider()
                SettingsValueRow(title: "Side panel position", value: "")
                SettingsPickerRow(
                    title: "Helium Panels",
                    selection: $sidePanel,
                    options: ["Left", "Right"]
                )
                SettingsDivider()
                SettingsValueRow(title: "Tab hover preview card", value: "")
                SettingsToggleRow(title: "Show tab preview images", isOn: $showTabPreviews, inset: true)
                SettingsToggleRow(title: "Show tab memory usage", isOn: $showTabMemoryUsage, inset: true)
                SettingsDivider()
                SettingsPickerRow(
                    title: "Font size",
                    selection: $fontSize,
                    options: ["Very small", "Small", "Medium (Recommended)", "Large", "Very large"]
                )
                SettingsDivider()
                Button {
                    selectedSubpage = .fonts
                } label: {
                    SettingsNavigationRow(title: "Customize fonts")
                }
                .buttonStyle(.plain)
                SettingsDivider()
                SettingsPickerRow(
                    title: "Page zoom",
                    selection: $pageZoom,
                    options: ["25%", "33%", "50%", "67%", "75%", "80%", "90%", "100%", "110%", "125%", "150%", "175%", "200%", "250%", "300%", "400%", "500%"]
                )
            }

            settingsSection(title: "Behavior") {
                SettingsToggleRow(title: "Open new tabs next to the active tab", isOn: $openTabsNextToActive)
                SettingsDivider()
                SettingsToggleRow(title: "Cycle through tabs in most recently used order with Ctrl+Tab", isOn: $ctrlTabMRU)
                SettingsDivider()
                SettingsToggleRow(title: "Enable quick page link copying with ⌘+Shift+C", isOn: $quickLinkCopying)
                SettingsDivider()
                SettingsToggleRow(title: "Use ⌘+S to toggle vertical tabs in Vertical layout", isOn: $commandSTogglesVerticalTabs)
                SettingsDivider()
                SettingsToggleRow(title: "Automatically pin new tab groups to the bookmarks bar", isOn: $automaticallyPinTabGroups)
                SettingsDivider()
                SettingsToggleRow(title: "Allow split view drag-and-drop on left or right edge of window", isOn: $splitViewDragAndDrop)
            }
        }
    }

    private var privacySection: some View {
        settingsSection(title: "Privacy and security") {
            Button {
                selectedSubpage = .deleteBrowsingData
            } label: {
                SettingsNavigationRow(
                    title: "Delete browsing data",
                    subtitle: "Delete history, cookies, cache, and more",
                    systemImage: "trash"
                )
            }
            .buttonStyle(.plain)
            SettingsDivider()
            Button {
                selectedSubpage = .siteSettings
            } label: {
                SettingsNavigationRow(
                    title: "Site settings",
                    subtitle: "Manage site permissions and content settings (cookies, pop-ups, and more)",
                    systemImage: "doc.badge.gearshape"
                )
            }
            .buttonStyle(.plain)
            SettingsDivider()
            Button {
                selectedSubpage = .security
            } label: {
                SettingsNavigationRow(
                    title: "Security",
                    subtitle: "Connection security, DNS settings, certificate management, and other security settings",
                    systemImage: "lock"
                )
            }
            .buttonStyle(.plain)
            SettingsDivider()
            Button {
                selectedSubpage = .heliumServices
            } label: {
                SettingsNavigationRow(
                    title: "Helium services",
                    subtitle: "Manage what Helium services are allowed in your browser",
                    systemImage: "network"
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var performanceSection: some View {
        VStack(alignment: .leading, spacing: 24) {
            settingsSection(title: "General") {
                SettingsToggleRow(
                    title: "Performance issue alerts",
                    subtitle: "Get notifications that suggest ways to improve detected performance issues.",
                    isOn: $performanceIssueAlerts
                )
                SettingsDivider()
                SettingsToggleRow(
                    title: "Inactive tabs appearance",
                    subtitle: "A dotted circle appears around site icons.",
                    isOn: $inactiveTabsAppearance
                )
                SettingsDivider()
                Button {
                    selectedCategory = .appearance
                    selectedSubpage = nil
                } label: {
                    SettingsNavigationRow(
                        title: "Tab hover preview card appearance",
                        subtitle: "Choose to show memory usage and images in the tab hover preview card"
                    )
                }
                .buttonStyle(.plain)
                SettingsDivider()
                alwaysActiveSitesSection
            }

            settingsSection(title: "Memory") {
                SettingsToggleRow(
                    title: "Memory Saver",
                    subtitle: "Helium frees up memory from inactive tabs, keeping active tabs and other apps fast.",
                    isOn: $memorySaver
                )
                if memorySaver {
                    SettingsDivider()
                    SettingsPickerRow(
                        title: "Memory saver options",
                        selection: $memorySaverMode,
                        options: ["Moderate", "Balanced (recommended)", "Maximum"]
                    )
                }
            }

            settingsSection(title: "Power") {
                SettingsToggleRow(
                    title: "Energy Saver",
                    subtitle: "Helium conserves battery power by limiting background activity and visual effects.",
                    isOn: $energySaver
                )
                if energySaver {
                    SettingsDivider()
                    SettingsPickerRow(
                        title: "Energy saver options",
                        selection: $energySaverMode,
                        options: [
                            "Turn on only when your battery is at 20% or lower",
                            "Turn on when your device is unplugged"
                        ]
                    )
                }
            }

            settingsSection(title: "Speed") {
                SettingsToggleRow(
                    title: "Preload pages",
                    subtitle: "Helium preloads pages which makes browsing and searching faster.",
                    isOn: $preloadPages
                )
                SettingsDivider()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Override CPU performance tier")
                        .font(.system(size: 13.5))
                    Text("Manually set the CPU performance tier reported to websites")
                        .font(.system(size: 11.5))
                        .foregroundStyle(HeliumTheme.secondaryText)
                    Text(cpuDescription)
                        .font(.system(size: 11.5))
                        .foregroundStyle(HeliumTheme.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                SettingsPickerRow(
                    title: "CPU performance tier",
                    selection: $cpuOverride,
                    options: ["Don't override", "Tier 1: LOW", "Tier 2: MEDIUM", "Tier 3: HIGH", "Tier 4: ULTRA"]
                )
            }
        }
    }

    private var searchEngineSection: some View {
        settingsSection(title: "Search engine") {
            SettingsPickerRow(
                title: "Search engine",
                selection: preferenceBinding(\.searchEngine),
                options: SearchEngine.allCases,
                titleForOption: { $0.displayName }
            )
            SettingsDivider()
            SettingsToggleRow(
                title: "Suggestions from the search engine",
                subtitle: "Send what you type in the address bar to your search engine for predictions.",
                isOn: $searchSuggestions
            )
            SettingsDivider()
            Button {
                selectedSubpage = .searchEngines
            } label: {
                SettingsNavigationRow(title: "Manage search engines and site search")
            }
            .buttonStyle(.plain)
        }
    }

    private var defaultBrowserSection: some View {
        settingsSection(title: "Default browser") {
            VStack(alignment: .leading, spacing: 5) {
                Text("Default browser")
                    .font(.system(size: 13.5))
                Text("Make Helium the default browser")
                    .font(.system(size: 11.5))
                    .foregroundStyle(HeliumTheme.secondaryText)
                Link(destination: URL(string: UIApplication.openSettingsURLString)!) {
                    Text("Make default")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(SettingsPalette.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
    }

    private var startupSection: some View {
        settingsSection(title: "On startup") {
            SettingsPickerRow(
                title: "On startup",
                selection: $startupBehavior,
                options: [
                    "Open the New Tab page",
                    "Continue where you left off",
                    "Open a specific page or set of pages"
                ]
            )
        }
    }

    private var languagesSection: some View {
        VStack(alignment: .leading, spacing: 24) {
            settingsSection(title: "Preferred languages") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Websites in your languages")
                        .font(.system(size: 13.5))
                    Text("Let websites know the languages you speak. They'll show content in those languages, when possible.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(HeliumTheme.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                SettingsDivider()
                ForEach(Array(preferredLanguageNames.prefix(3).enumerated()), id: \.offset) { index, language in
                    SettingsValueRow(title: "\(index + 1). \(language)", value: "")
                    if index < min(preferredLanguageNames.count, 3) - 1 {
                        SettingsDivider()
                    }
                }
                SettingsDivider()
                Link(destination: URL(string: UIApplication.openSettingsURLString)!) {
                    SettingsNavigationRow(title: "Add languages", showsExternalLink: true)
                }
                .buttonStyle(.plain)
            }

            settingsSection(title: "Spell check") {
                SettingsToggleRow(
                    title: "Check for spelling errors when you type text on web pages",
                    isOn: $spellCheck
                )
            }
        }
    }

    private var downloadsSection: some View {
        settingsSection(title: "Downloads") {
            SettingsValueRow(title: "Location", value: "Files / Downloads")
            SettingsDivider()
            SettingsToggleRow(title: "Ask where to save each file before downloading", isOn: $askWhereToSave)
            SettingsDivider()
            SettingsToggleRow(title: "Show downloads when they're done", isOn: $showDownloadsWhenFinished)
        }
    }

    private var accessibilitySection: some View {
        settingsSection(title: "Accessibility") {
            Link(destination: URL(string: UIApplication.openSettingsURLString)!) {
                SettingsNavigationRow(
                    title: "Caption preferences",
                    subtitle: "Customize caption size and style for Live Caption. Some apps and sites will also use this setting.",
                    showsExternalLink: true
                )
            }
            .buttonStyle(.plain)
            SettingsDivider()
            SettingsToggleRow(title: "Show a quick highlight on the focused object", isOn: $focusHighlight)
            SettingsDivider()
            SettingsToggleRow(
                title: "Navigate pages with a text cursor",
                subtitle: "Use a movable cursor to select text and move around web pages.",
                isOn: $caretBrowsing
            )
            SettingsDivider()
            SettingsToggleRow(title: "Get image descriptions from Google", isOn: $imageDescriptions)
            SettingsDivider()
            Link(destination: URL(string: UIApplication.openSettingsURLString)!) {
                SettingsNavigationRow(
                    title: "Swipe between pages",
                    subtitle: "Open system gesture settings to configure back and forward navigation.",
                    showsExternalLink: true
                )
            }
            .buttonStyle(.plain)
            SettingsDivider()
            SettingsToggleRow(title: "Background action confirmation toasts", isOn: $backgroundActionToasts)
            SettingsDivider()
            SettingsToggleRow(
                title: "Full keyboard access",
                subtitle: "Keep browser controls reachable from a hardware keyboard",
                isOn: $fullKeyboardAccess
            )
            SettingsDivider()
            SettingsValueRow(title: "Text size", value: "Managed by iOS")
        }
    }

    private var systemSection: some View {
        settingsSection(title: "System") {
            Button {
                selectedSubpage = .keyboardShortcuts
            } label: {
                SettingsNavigationRow(title: "Keyboard shortcuts")
            }
            .buttonStyle(.plain)
            SettingsDivider()
            SettingsToggleRow(title: "Use graphics acceleration when available", isOn: $graphicsAcceleration)
            SettingsDivider()
            SettingsToggleRow(
                title: "Pressing Tab on a webpage highlights links, as well as form fields",
                isOn: $tabHighlightsLinks
            )
            SettingsDivider()
            SettingsToggleRow(title: "Show warning before quitting with ⌘Q", isOn: $warnBeforeQuitting)
            SettingsDivider()
            Link(destination: URL(string: UIApplication.openSettingsURLString)!) {
                SettingsNavigationRow(title: "Open your computer's proxy settings", showsExternalLink: true)
            }
            .buttonStyle(.plain)
            SettingsDivider()
            SettingsToggleRow(
                title: "Allow background activity",
                subtitle: "Let active transfers finish when Helium leaves the foreground",
                isOn: $backgroundActivity
            )
            SettingsDivider()
            SettingsValueRow(title: "Browser engine", value: "Apple WebKit")
        }
    }

    private var resetSection: some View {
        settingsSection(title: "Reset settings") {
            Button {
                showingResetConfirmation = true
            } label: {
                SettingsNavigationRow(title: "Restore settings to their original defaults")
            }
            .buttonStyle(.plain)
        }
    }

    private var aboutSection: some View {
        settingsSection(title: "About Helium") {
            VStack(alignment: .leading, spacing: 5) {
                Text("Helium")
                    .font(.system(size: 20, weight: .medium))
                Text("Helium is up to date")
                    .font(.system(size: 13.5))
                Text("Version \(appVersion) (Official iOS Build, Apple WebKit)")
                    .font(.system(size: 12))
                    .foregroundStyle(HeliumTheme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            SettingsDivider()
            Text("Copyright \(Calendar.current.component(.year, from: Date())) The Helium Authors. All rights reserved.")
                .font(.system(size: 12.5))
                .foregroundStyle(HeliumTheme.secondaryText)
                .padding(16)
            SettingsDivider()
            HStack(spacing: 4) {
                Text("Helium is made possible by the")
                Link("WebKit open source project", destination: URL(string: "https://webkit.org")!)
                Text("and other open source software.")
            }
            .font(.system(size: 12.5))
            .foregroundStyle(HeliumTheme.secondaryText)
            .padding(16)
        }
    }

    @ViewBuilder
    private func subpageDetail(_ subpage: SettingsSubpage) -> some View {
        switch subpage {
        case .customizeProfile:
            settingsSubpage(title: "Customize profile") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Profile name")
                        .font(.system(size: 12.5))
                        .foregroundStyle(HeliumTheme.secondaryText)
                    TextField("You", text: $profileName)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(SettingsPalette.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .padding(16)
            }
        case .importData:
            settingsSubpage(title: "Import bookmarks and settings") {
                SettingsNavigationRow(
                    title: "Import from another browser",
                    subtitle: "Use the Share or Files interface to bring exported bookmarks into Helium."
                )
            }
        case .toolbar:
            settingsSubpage(title: "Customize your toolbar") {
                SettingsToggleRow(title: "Show home button", isOn: $showHomeButton)
                SettingsDivider()
                SettingsToggleRow(title: "Center the address bar", isOn: $centerAddressBar)
                SettingsDivider()
                SettingsToggleRow(title: "Minimal address bar", isOn: $minimalAddressBar)
            }
        case .fonts:
            settingsSubpage(title: "Customize fonts") {
                SettingsPickerRow(
                    title: "Font size",
                    selection: $fontSize,
                    options: ["Very small", "Small", "Medium (Recommended)", "Large", "Very large"]
                )
                SettingsDivider()
                SettingsPickerRow(
                    title: "Standard font",
                    selection: $standardFont,
                    options: ["System", "Serif", "Sans Serif", "Monospace"]
                )
                SettingsDivider()
                SettingsPickerRow(
                    title: "Minimum font size",
                    selection: $minimumFontSize,
                    options: ["None", "Very small", "Small", "Medium", "Large"]
                )
            }
        case .deleteBrowsingData:
            settingsSubpage(title: "Delete browsing data") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Delete history, cookies, cache, and more")
                        .font(.system(size: 13.5))
                    Text("This clears local browsing history and WebKit website data from this device.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(HeliumTheme.secondaryText)
                    Button(role: .destructive) {
                        showingClearConfirmation = true
                    } label: {
                        HStack(spacing: 8) {
                            if isClearing {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            Text("Delete data")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .disabled(isClearing)
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
        case .siteSettings:
            settingsSubpage(title: "Site settings") {
                SettingsToggleRow(title: "Block ads", isOn: privacyBinding(\.blockAds))
                SettingsDivider()
                SettingsToggleRow(title: "Block trackers", isOn: privacyBinding(\.blockTrackers))
                SettingsDivider()
                SettingsToggleRow(title: "Block third-party cookies", isOn: privacyBinding(\.blockThirdPartyCookies))
                SettingsDivider()
                SettingsToggleRow(title: "Fingerprint protection", isOn: privacyBinding(\.blockFingerprinting))
                SettingsDivider()
                SettingsValueRow(
                    title: "Pop-ups and redirects",
                    value: browser.preferences.privacy.blockPopups ? "Blocked" : "Allowed"
                )
                SettingsDivider()
                SettingsValueRow(title: "Camera, microphone, and location", value: "Ask first")
            }
        case .security:
            settingsSubpage(title: "Security") {
                SettingsPickerRow(
                    title: "Protection level",
                    selection: privacyBinding(\.shieldLevel),
                    options: ShieldLevel.allCases,
                    titleForOption: { $0.rawValue.capitalized }
                )
                SettingsDivider()
                SettingsToggleRow(title: "Upgrade connections to HTTPS", isOn: privacyBinding(\.upgradeConnections))
                SettingsDivider()
                SettingsToggleRow(title: "Global Privacy Control", isOn: privacyBinding(\.sendGlobalPrivacyControl))
                SettingsDivider()
                SettingsToggleRow(title: "Do Not Track", isOn: privacyBinding(\.sendDoNotTrack))
            }
        case .heliumServices:
            heliumServicesSubpage
        case .searchEngines:
            settingsSubpage(title: "Manage search engines and site search") {
                SettingsPickerRow(
                    title: "Default search engine",
                    selection: preferenceBinding(\.searchEngine),
                    options: SearchEngine.allCases,
                    titleForOption: { $0.displayName }
                )
                ForEach(SearchEngine.allCases) { engine in
                    SettingsDivider()
                    SettingsValueRow(
                        title: engine.displayName + (browser.preferences.searchEngine == engine ? " (Default)" : ""),
                        value: searchEngineShortcut(engine)
                    )
                }
            }
        case .keyboardShortcuts:
            settingsSubpage(title: "Keyboard shortcuts") {
                SettingsValueRow(title: "Copy page link", value: "⌘⇧C")
                SettingsDivider()
                SettingsValueRow(title: "Toggle vertical tabs", value: "⌘S")
                SettingsDivider()
                SettingsValueRow(title: "Cycle to next tab", value: "Control+Tab")
                SettingsDivider()
                SettingsValueRow(title: "New tab", value: "⌘T")
                SettingsDivider()
                SettingsValueRow(title: "Close tab", value: "⌘W")
            }
        }
    }

    private var heliumServicesSubpage: some View {
        settingsSubpage(title: "Helium services") {
            if !servicesConsent {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Finish setup to choose which Helium services can connect.")
                        .font(.system(size: 13))
                    Button("Allow services") {
                        servicesConsent = true
                    }
                    .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                SettingsDivider()
            }

            SettingsToggleRow(
                title: "Allow connecting to Helium services",
                subtitle: "Controls all connections to services used for optional browser data updates.",
                isOn: $servicesEnabled
            )
            Group {
                SettingsDivider()
                SettingsToggleRow(
                    title: "Allow extension downloads and proxying",
                    subtitle: "Allows supported extension packages to be downloaded through Helium services.",
                    isOn: $extensionProxy
                )
                SettingsDivider()
                SettingsToggleRow(
                    title: "Allow downloading the !bangs list",
                    subtitle: "Keeps native !bang shortcuts current.",
                    isOn: $bangsUpdates
                )
                SettingsDivider()
                SettingsToggleRow(
                    title: "Allow downloading spellcheck files",
                    subtitle: "Keeps language dictionaries available for spell checking.",
                    isOn: $spellcheckFiles
                )
                SettingsDivider()
                SettingsToggleRow(
                    title: "Allow automatic update checks",
                    subtitle: "Checks whether a newer Helium build is available.",
                    isOn: $browserUpdates
                )
                SettingsDivider()
                SettingsToggleRow(
                    title: "Allow downloading filter lists for Shields",
                    subtitle: "Keeps the bundled ad and tracker filter data current when supported.",
                    isOn: $filterUpdates
                )
            }
            .disabled(!servicesEnabled || !servicesConsent)
            .opacity(servicesEnabled && servicesConsent ? 1 : 0.48)

            SettingsDivider()
            VStack(alignment: .leading, spacing: 6) {
                Text("Custom Helium services server")
                    .font(.system(size: 13.5))
                Text("Leave blank to use the default server. Only HTTPS origins are accepted.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(HeliumTheme.secondaryText)
                TextField("https://services.helium.imput.net", text: $servicesOriginOverride)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(SettingsPalette.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(servicesOriginIsValid ? SettingsPalette.border : Color.red, lineWidth: 1)
                    }
                if !servicesOriginIsValid {
                    Text("Enter a valid HTTPS origin without a path, query, or fragment.")
                        .font(.system(size: 11))
                        .foregroundStyle(.red)
                }
            }
            .padding(16)
        }
    }

    private func settingsSubpage<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                selectedSubpage = nil
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .bold))
                    Text(title)
                        .font(.system(size: 18, weight: .semibold))
                }
                .foregroundStyle(HeliumTheme.primaryText)
                .frame(minHeight: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to \(selectedCategory.rawValue)")

            VStack(spacing: 0, content: content)
                .background(SettingsPalette.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(SettingsPalette.border, lineWidth: 1)
                }
        }
    }

    private var alwaysActiveSitesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Always keep these sites active")
                        .font(.system(size: 13.5))
                    Text("Sites you add will always stay active and memory won't be freed up from them")
                        .font(.system(size: 11.5))
                        .foregroundStyle(HeliumTheme.secondaryText)
                }
                Spacer(minLength: 10)
                Button("Add") {
                    showingAddAlwaysActiveSite = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if alwaysActiveSites.isEmpty {
                Text("No sites added")
                    .font(.system(size: 12.5))
                    .foregroundStyle(HeliumTheme.secondaryText)
            } else {
                ForEach(alwaysActiveSites, id: \.self) { site in
                    HStack {
                        Text(site)
                            .font(.system(size: 12.5))
                            .lineLimit(1)
                        Spacer()
                        Button {
                            removeAlwaysActiveSite(site)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove \(site)")
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
    }

    private var alwaysActiveSites: [String] {
        alwaysActiveSitesStorage
            .split(separator: "\n")
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    private var normalizedAlwaysActiveSite: String {
        var value = newAlwaysActiveSite.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let url = URL(string: value.contains("://") ? value : "https://\(value)"),
           let host = url.host {
            value = host
        }
        return value.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    private func addAlwaysActiveSite() {
        let site = normalizedAlwaysActiveSite
        guard !site.isEmpty else { return }
        var sites = alwaysActiveSites
        if !sites.contains(site) {
            sites.append(site)
            alwaysActiveSitesStorage = sites.joined(separator: "\n")
        }
        newAlwaysActiveSite = ""
    }

    private func removeAlwaysActiveSite(_ site: String) {
        alwaysActiveSitesStorage = alwaysActiveSites
            .filter { $0 != site }
            .joined(separator: "\n")
    }

    private var cpuDescription: String {
        "CPU: \(UIDevice.current.model) (\(ProcessInfo.processInfo.activeProcessorCount) cores)"
    }

    private var preferredLanguageNames: [String] {
        Locale.preferredLanguages.map {
            Locale.current.localizedString(forIdentifier: $0) ?? $0
        }
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private var servicesOriginIsValid: Bool {
        let value = servicesOriginOverride.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return true }
        guard let components = URLComponents(string: value),
              components.scheme?.lowercased() == "https",
              components.host != nil else { return false }
        return (components.path.isEmpty || components.path == "/") &&
            components.query == nil && components.fragment == nil && components.user == nil
    }

    private func searchEngineShortcut(_ engine: SearchEngine) -> String {
        switch engine {
        case .duckDuckGo: "duckduckgo.com"
        case .ecosia: "ecosia.org"
        case .bing: "bing.com"
        case .google: "google.com"
        case .qwant: "qwant.com"
        case .kagi: "kagi.com"
        }
    }

    private func informationalSection(
        title: String,
        rows: [(title: String, detail: String)]
    ) -> some View {
        settingsSection(title: title) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.title)
                        .font(.system(size: 14))
                    Text(row.detail)
                        .font(.system(size: 12.5))
                        .foregroundStyle(HeliumTheme.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)

                if index < rows.count - 1 {
                    SettingsDivider()
                }
            }
        }
    }

    private var displayedProfileName: String {
        let trimmedName = profileName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedName.isEmpty ? "You" : trimmedName
    }

    private var normalizedSearchQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var searchResults: [SettingsSearchItem] {
        guard !normalizedSearchQuery.isEmpty else { return [] }

        var items = SettingsSearchItem.all
        items.append(
            SettingsSearchItem(
                id: "profiles-current-name",
                title: displayedProfileName,
                category: .profiles,
                subpage: .customizeProfile,
                keywords: "profile name account you"
            )
        )
        return items.filter { $0.matches(normalizedSearchQuery) }
    }

    private var searchResultsDetail: some View {
        settingsSection(title: "Search results") {
            if searchResults.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(HeliumTheme.secondaryText)
                    Text("No settings found")
                        .font(.system(size: 13.5, weight: .medium))
                    Text("Try another word or phrase.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(HeliumTheme.secondaryText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .padding(.horizontal, 16)
            } else {
                ForEach(Array(searchResults.enumerated()), id: \.element.id) { index, result in
                    Button {
                        openSearchResult(result)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: result.category.symbol)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(HeliumTheme.secondaryText)
                                .frame(width: 22)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(result.title)
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(HeliumTheme.primaryText)
                                    .lineLimit(2)
                                Text(result.contextLabel)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(HeliumTheme.secondaryText)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 12)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(HeliumTheme.secondaryText)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(result.title), \(result.contextLabel)")

                    if index < searchResults.count - 1 {
                        SettingsDivider()
                    }
                }
            }
        }
    }

    private func settingsSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(HeliumTheme.secondaryText)

            VStack(spacing: 0, content: content)
                .background(
                    SettingsPalette.card,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(SettingsPalette.border, lineWidth: 1)
                }
        }
    }

    private var filteredCategories: [SettingsCategory] {
        guard !normalizedSearchQuery.isEmpty else { return SettingsCategory.allCases }
        return SettingsCategory.allCases.filter { category in
            searchResults.contains { result in
                result.category.rawValue == category.rawValue
            }
        }
    }

    private func openFirstSearchResult() {
        guard let firstResult = searchResults.first else { return }
        openSearchResult(firstResult)
    }

    private func openSearchResult(_ result: SettingsSearchItem) {
        selectedCategory = result.category
        selectedSubpage = result.subpage
        pendingSearchAnchor = searchAnchorTitle(for: result)
        searchText = ""
        isSearchFocused = false
        isSearchPresented = false
        isCategoryDrawerPresented = false
    }

    private func searchAnchorTitle(for result: SettingsSearchItem) -> String? {
        guard !result.id.hasPrefix("category-") else { return nil }
        switch result.title {
        case "Always show the sidebar", "Always show the top bar":
            return "Frameless mode"
        case "Show vertical tabs on right side":
            return "Browser layout"
        case "Memory saver options":
            return "Memory Saver"
        case "Energy saver options":
            return "Energy Saver"
        case "Override CPU performance tier":
            return "CPU performance tier"
        default:
            return result.title
        }
    }

    private func clearBrowsingData() {
        isClearing = true
        Task {
            browser.clearHistory()
            await browser.clearWebsiteData()
            isClearing = false
        }
    }

    private func restoreSettingsDefaults() {
        theme = "System"
        profileName = "You"
        browserLayout = "Classic"
        verticalTabsRight = false
        centerAddressBar = false
        minimalAddressBar = false
        framelessMode = false
        framelessPinSidebar = false
        framelessPinTopBar = false
        roundedWebContent = true
        nativeFrameMaterials = false
        showHomeButton = false
        bookmarksBar = "Only show on New Tab page"
        showBookmarkGroups = true
        sidePanel = "Right"
        showTabPreviews = true
        showTabMemoryUsage = false
        fontSize = "Medium (Recommended)"
        standardFont = "System"
        minimumFontSize = "None"
        pageZoom = "100%"
        openTabsNextToActive = false
        ctrlTabMRU = false
        quickLinkCopying = true
        commandSTogglesVerticalTabs = true
        automaticallyPinTabGroups = true
        splitViewDragAndDrop = true
        performanceIssueAlerts = true
        inactiveTabsAppearance = true
        memorySaver = true
        memorySaverMode = "Balanced (recommended)"
        energySaver = true
        energySaverMode = "Turn on only when your battery is at 20% or lower"
        preloadPages = false
        cpuOverride = "Don't override"
        alwaysActiveSitesStorage = ""
        startupBehavior = "Open the New Tab page"
        searchSuggestions = true
        focusHighlight = false
        caretBrowsing = false
        imageDescriptions = false
        backgroundActionToasts = true
        fullKeyboardAccess = true
        backgroundActivity = true
        graphicsAcceleration = true
        tabHighlightsLinks = true
        warnBeforeQuitting = true
        askWhereToSave = false
        showDownloadsWhenFinished = true
        spellCheck = true
        servicesEnabled = true
        servicesConsent = false
        bangsUpdates = true
        filterUpdates = true
        extensionProxy = true
        browserUpdates = true
        spellcheckFiles = true
        servicesOriginOverride = ""
        browser.preferences = BrowserPreferences()
    }

    private func preferenceBinding<Value>(
        _ keyPath: WritableKeyPath<BrowserPreferences, Value>
    ) -> Binding<Value> {
        Binding(
            get: { browser.preferences[keyPath: keyPath] },
            set: { value in
                var preferences = browser.preferences
                preferences[keyPath: keyPath] = value
                browser.preferences = preferences
            }
        )
    }

    private func privacyBinding<Value>(
        _ keyPath: WritableKeyPath<PrivacySettings, Value>
    ) -> Binding<Value> {
        Binding(
            get: { browser.preferences.privacy[keyPath: keyPath] },
            set: { value in
                var preferences = browser.preferences
                preferences.privacy[keyPath: keyPath] = value
                browser.preferences = preferences
            }
        )
    }
}

private enum SettingsCategory: String, CaseIterable, Identifiable {
    case profiles = "Profiles"
    case appearance = "Appearance and behavior"
    case privacy = "Privacy and security"
    case performance = "Performance"
    case searchEngine = "Search engine"
    case defaultBrowser = "Default browser"
    case onStartup = "On startup"
    case languages = "Languages"
    case downloads = "Downloads"
    case accessibility = "Accessibility"
    case system = "System"
    case reset = "Reset settings"
    case extensions = "Extensions"
    case about = "About Helium"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .profiles: "person.crop.circle"
        case .appearance: "paintbrush"
        case .privacy: "shield.lefthalf.filled"
        case .performance: "speedometer"
        case .searchEngine: "magnifyingglass"
        case .defaultBrowser: "app.badge.checkmark"
        case .onStartup: "power"
        case .languages: "character.book.closed"
        case .downloads: "arrow.down.circle"
        case .accessibility: "figure.arms.open"
        case .system: "laptopcomputer"
        case .reset: "arrow.counterclockwise"
        case .extensions: "puzzlepiece.extension"
        case .about: "info.circle"
        }
    }
}

private enum SettingsSubpage {
    case customizeProfile
    case importData
    case toolbar
    case fonts
    case deleteBrowsingData
    case siteSettings
    case security
    case heliumServices
    case searchEngines
    case keyboardShortcuts
}

private struct SettingsSearchItem: Identifiable {
    let id: String
    let title: String
    let category: SettingsCategory
    let subpage: SettingsSubpage?
    let keywords: String

    init(
        id: String? = nil,
        title: String,
        category: SettingsCategory,
        subpage: SettingsSubpage? = nil,
        keywords: String = ""
    ) {
        self.id = id ?? "\(category.rawValue)-\(title)"
        self.title = title
        self.category = category
        self.subpage = subpage
        self.keywords = keywords
    }

    var contextLabel: String { category.rawValue }

    func matches(_ query: String) -> Bool {
        let searchableText = "\(title) \(category.rawValue) \(keywords)"
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        let terms = query
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .split(whereSeparator: { $0.isWhitespace })
        return terms.allSatisfy { searchableText.contains(String($0)) }
    }

    static let all: [SettingsSearchItem] = SettingsCategory.allCases.map { category in
        SettingsSearchItem(
            id: "category-\(category.id)",
            title: category.rawValue,
            category: category,
            keywords: "settings category section"
        )
    } + [
        item("Profile name", .profiles, .customizeProfile, "account you"),
        item("Customize profile", .profiles, .customizeProfile, "name account"),
        item("Import bookmarks and settings", .profiles, .importData, "browser data"),
        item("Import from another browser", .profiles, .importData, "bookmarks settings files"),

        item("Theme", .appearance, nil, "system light dark appearance"),
        item("Customize your toolbar", .appearance, .toolbar, "browser controls"),
        item("Browser layout", .appearance, nil, "classic dynamic compact vertical"),
        item("Show vertical tabs on right side", .appearance, nil, "layout sidebar"),
        item("Center the address bar", .appearance, .toolbar, "toolbar omnibox"),
        item("Minimal address bar", .appearance, .toolbar, "toolbar omnibox"),
        item("Frameless mode", .appearance, nil, "hide browser UI chrome"),
        item("Always show the sidebar", .appearance, nil, "frameless pin vertical tabs"),
        item("Always show the top bar", .appearance, nil, "frameless pin toolbar"),
        item("Show a rounded frame around web contents", .appearance, nil, "corners"),
        item("Use native frame materials (experimental)", .appearance, nil, "toolbar background"),
        item("Show home button", .appearance, .toolbar, "toolbar homepage house"),
        item("Bookmarks bar", .appearance, nil, "always new tab never favorites"),
        item("Show tab groups in bookmarks bar", .appearance, nil, "favorites"),
        item("Side panel position", .appearance, nil, "left right"),
        item("Helium Panels", .appearance, nil, "side panel left right"),
        item("Tab hover preview card", .appearance, nil, "tabs"),
        item("Show tab preview images", .appearance, nil, "hover card"),
        item("Show tab memory usage", .appearance, nil, "hover card performance"),
        item("Font size", .appearance, .fonts, "very small medium large"),
        item("Customize fonts", .appearance, .fonts, "typeface text"),
        item("Standard font", .appearance, .fonts, "system serif sans monospace"),
        item("Minimum font size", .appearance, .fonts, "text"),
        item("Page zoom", .appearance, nil, "scale percent"),
        item("Open new tabs next to the active tab", .appearance, nil, "behavior"),
        item("Cycle through tabs in most recently used order with Ctrl+Tab", .appearance, nil, "behavior keyboard MRU"),
        item("Enable quick page link copying with ⌘+Shift+C", .appearance, nil, "behavior keyboard copy URL"),
        item("Use ⌘+S to toggle vertical tabs in Vertical layout", .appearance, nil, "behavior keyboard"),
        item("Automatically pin new tab groups to the bookmarks bar", .appearance, nil, "behavior"),
        item("Allow split view drag-and-drop on left or right edge of window", .appearance, nil, "behavior panes multitasking"),

        item("Delete browsing data", .privacy, .deleteBrowsingData, "history cookies cache delete data"),
        item("Site settings", .privacy, .siteSettings, "permissions content cookies pop-ups"),
        item("Block ads", .privacy, .siteSettings, "shields content blocker"),
        item("Block trackers", .privacy, .siteSettings, "shields privacy"),
        item("Block third-party cookies", .privacy, .siteSettings, "cross site tracking"),
        item("Fingerprint protection", .privacy, .siteSettings, "shields tracking"),
        item("Pop-ups and redirects", .privacy, .siteSettings, "block site settings"),
        item("Camera, microphone, and location", .privacy, .siteSettings, "permissions ask first"),
        item("Security", .privacy, .security, "connection DNS certificates"),
        item("Protection level", .privacy, .security, "standard aggressive shields"),
        item("Upgrade connections to HTTPS", .privacy, .security, "secure HTTP"),
        item("Global Privacy Control", .privacy, .security, "GPC"),
        item("Do Not Track", .privacy, .security, "DNT"),
        item("Helium services", .privacy, .heliumServices, "network updates"),
        item("Allow connecting to Helium services", .privacy, .heliumServices, "network updates"),
        item("Allow extension downloads and proxying", .privacy, .heliumServices, "services"),
        item("Allow downloading the !bangs list", .privacy, .heliumServices, "services search shortcuts"),
        item("Allow downloading spellcheck files", .privacy, .heliumServices, "services languages"),
        item("Allow automatic update checks", .privacy, .heliumServices, "services browser updates"),
        item("Allow downloading filter lists for Shields", .privacy, .heliumServices, "services ads trackers"),
        item("Custom Helium services server", .privacy, .heliumServices, "HTTPS origin network"),

        item("Performance issue alerts", .performance, nil, "notifications"),
        item("Inactive tabs appearance", .performance, nil, "site icons dotted circle"),
        item("Tab hover preview card appearance", .performance, nil, "memory images"),
        item("Always keep these sites active", .performance, nil, "memory saver exceptions"),
        item("Memory Saver", .performance, nil, "inactive tabs"),
        item("Memory saver options", .performance, nil, "moderate balanced maximum"),
        item("Energy Saver", .performance, nil, "battery power"),
        item("Energy saver options", .performance, nil, "battery unplugged 20 percent"),
        item("Preload pages", .performance, nil, "speed browsing searching"),
        item("Override CPU performance tier", .performance, nil, "processor websites"),
        item("CPU performance tier", .performance, nil, "low medium high ultra"),

        item("Search engine", .searchEngine, nil, "address bar"),
        item("Suggestions from the search engine", .searchEngine, nil, "predictions address bar"),
        item("Manage search engines and site search", .searchEngine, .searchEngines, "shortcuts"),
        item("Default search engine", .searchEngine, .searchEngines, "provider"),
        item("DuckDuckGo", .searchEngine, .searchEngines, "search provider"),
        item("Ecosia", .searchEngine, .searchEngines, "search provider"),
        item("Bing", .searchEngine, .searchEngines, "search provider"),
        item("Google", .searchEngine, .searchEngines, "search provider"),
        item("Qwant", .searchEngine, .searchEngines, "search provider"),
        item("Kagi", .searchEngine, .searchEngines, "search provider"),

        item("Make Helium the default browser", .defaultBrowser, nil, "iOS settings links"),
        item("Make default", .defaultBrowser, nil, "browser iOS settings"),

        item("On startup", .onStartup, nil, "launch"),
        item("Open the New Tab page", .onStartup, nil, "startup launch"),
        item("Continue where you left off", .onStartup, nil, "startup restore tabs"),
        item("Open a specific page or set of pages", .onStartup, nil, "startup websites"),

        item("Preferred languages", .languages, nil, "locale"),
        item("Websites in your languages", .languages, nil, "content locale"),
        item("Add languages", .languages, nil, "iOS settings locale"),
        item("Spell check", .languages, nil, "dictionary"),
        item("Check for spelling errors when you type text on web pages", .languages, nil, "spellcheck dictionary"),

        item("Location", .downloads, nil, "Files Downloads folder"),
        item("Ask where to save each file before downloading", .downloads, nil, "Files destination"),
        item("Show downloads when they're done", .downloads, nil, "finished files"),

        item("Caption preferences", .accessibility, nil, "Live Caption size style"),
        item("Show a quick highlight on the focused object", .accessibility, nil, "focus"),
        item("Navigate pages with a text cursor", .accessibility, nil, "caret browsing"),
        item("Get image descriptions from Google", .accessibility, nil, "images alt text"),
        item("Swipe between pages", .accessibility, nil, "gestures back forward"),
        item("Background action confirmation toasts", .accessibility, nil, "notifications"),
        item("Full keyboard access", .accessibility, nil, "hardware keyboard controls"),
        item("Text size", .accessibility, nil, "dynamic type iOS"),

        item("Keyboard shortcuts", .system, .keyboardShortcuts, "commands"),
        item("Use graphics acceleration when available", .system, nil, "GPU hardware"),
        item("Pressing Tab on a webpage highlights links, as well as form fields", .system, nil, "keyboard focus navigation"),
        item("Show warning before quitting with ⌘Q", .system, nil, "close exit"),
        item("Open your computer's proxy settings", .system, nil, "network iOS settings"),
        item("Allow background activity", .system, nil, "transfers foreground"),
        item("Browser engine", .system, nil, "Apple WebKit WKWebView"),
        item("Copy page link", .system, .keyboardShortcuts, "command shift C"),
        item("Toggle vertical tabs", .system, .keyboardShortcuts, "command S"),
        item("Cycle to next tab", .system, .keyboardShortcuts, "control Tab"),
        item("New tab", .system, .keyboardShortcuts, "command T"),
        item("Close tab", .system, .keyboardShortcuts, "command W"),

        item("Restore settings to their original defaults", .reset, nil, "reset factory defaults"),
        item("Browser extensions", .extensions, nil, "desktop Chromium unavailable WebKit"),
        item("Helium is up to date", .about, nil, "version update"),
        item("Version", .about, nil, "Official iOS Build Apple WebKit"),
        item("WebKit open source project", .about, nil, "credits software")
    ]

    private static func item(
        _ title: String,
        _ category: SettingsCategory,
        _ subpage: SettingsSubpage? = nil,
        _ keywords: String = ""
    ) -> SettingsSearchItem {
        SettingsSearchItem(
            title: title,
            category: category,
            subpage: subpage,
            keywords: keywords
        )
    }
}

private struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(SettingsPalette.border)
            .frame(height: 1)
    }
}

private struct SettingsValueRow: View {
    let title: String
    let value: String
    var showsExternalLink = false

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 13.5))
                .foregroundStyle(HeliumTheme.primaryText)
            Spacer(minLength: 14)
            if !value.isEmpty {
                Text(value)
                    .font(.system(size: 13))
                    .foregroundStyle(HeliumTheme.secondaryText)
                    .lineLimit(1)
            }
            if showsExternalLink {
                Image(systemName: "arrow.up.right.square")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(HeliumTheme.secondaryText)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 49)
        .contentShape(Rectangle())
        .id(SettingsSearchAnchor.row(title))
    }
}

private struct SettingsNavigationRow: View {
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    var systemImage: String? = nil
    var showsExternalLink = false

    var body: some View {
        HStack(spacing: 12) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(HeliumTheme.secondaryText)
                    .frame(width: 24)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13.5))
                    .foregroundStyle(HeliumTheme.primaryText)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(HeliumTheme.secondaryText)
                        .lineLimit(3)
                }
            }

            Spacer(minLength: 12)

            if let value, !value.isEmpty {
                Text(value)
                    .font(.system(size: 12.5))
                    .foregroundStyle(HeliumTheme.secondaryText)
                    .lineLimit(1)
            }

            Image(systemName: showsExternalLink ? "arrow.up.right.square" : "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(HeliumTheme.secondaryText)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: subtitle == nil ? 49 : 64)
        .contentShape(Rectangle())
        .id(SettingsSearchAnchor.row(title))
    }
}

private struct SettingsToggleRow: View {
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    var inset = false

    var body: some View {
        Button {
            withAnimation(.easeOut(duration: 0.12)) {
                isOn.toggle()
            }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 13.5))
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11.5))
                            .foregroundStyle(HeliumTheme.secondaryText)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 12)
                SettingsSwitch(isOn: isOn)
            }
            .padding(.leading, inset ? 80 : 16)
            .padding(.trailing, inset ? 40 : 20)
            .frame(minHeight: subtitle == nil ? 48 : 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isButton)
        .id(SettingsSearchAnchor.row(title))
    }
}

private struct SettingsSwitch: View {
    let isOn: Bool

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule(style: .continuous)
                .fill(isOn ? SettingsPalette.switchOn : SettingsPalette.switchOff)
                .frame(width: 28, height: 16)

            Circle()
                .fill(isOn ? Color.white : Color(red: 0.70, green: 0.70, blue: 0.73))
                .frame(width: 12, height: 12)
                .offset(x: isOn ? 14 : 2)
        }
        .frame(width: 28, height: 16)
        .accessibilityHidden(true)
    }
}

private struct SettingsPickerRow<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [Value]
    let titleForOption: (Value) -> String

    init(
        title: String,
        selection: Binding<Value>,
        options: [Value],
        titleForOption: @escaping (Value) -> String
    ) {
        self.title = title
        _selection = selection
        self.options = options
        self.titleForOption = titleForOption
    }

    var body: some View {
        HStack(spacing: 14) {
            Text(title)
                .font(.system(size: 13.5))
                .lineLimit(2)
            Spacer(minLength: 12)
            Menu {
                ForEach(options, id: \.self) { option in
                    Button {
                        selection = option
                    } label: {
                        if selection == option {
                            Label(titleForOption(option), systemImage: "checkmark")
                        } else {
                            Text(titleForOption(option))
                        }
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Text(titleForOption(selection))
                        .font(.system(size: 12.5))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(HeliumTheme.secondaryText)
                }
                .padding(.horizontal, 10)
                .frame(minWidth: 140, idealWidth: 200, maxWidth: 200, minHeight: 34)
                .background(
                    SettingsPalette.field,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color(red: 0.40, green: 0.41, blue: 0.44), lineWidth: 1)
                }
            }
            .buttonStyle(.plain)
            .frame(minHeight: 44)
            .layoutPriority(1)
            .accessibilityLabel(title)
            .accessibilityValue(titleForOption(selection))
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 50)
        .id(SettingsSearchAnchor.row(title))
    }
}

private enum SettingsSearchAnchor {
    static func row(_ title: String) -> String { "setting-row:\(title)" }
}

private extension SettingsPickerRow where Value == String {
    init(title: String, selection: Binding<String>, options: [String]) {
        self.init(
            title: title,
            selection: selection,
            options: options,
            titleForOption: { $0 }
        )
    }
}

private enum SettingsPalette {
    static let page = HeliumTheme.window
    static let drawer = HeliumTheme.sidebar
    static let card = HeliumTheme.raised
    static let field = HeliumTheme.field
    static let border = HeliumTheme.border
    static let switchOn = Color(red: 0.48, green: 0.57, blue: 0.98)
    static let switchOff = Color(red: 0.36, green: 0.37, blue: 0.40)
}
