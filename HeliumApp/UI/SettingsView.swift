import SwiftUI
import HeliumCore

struct SettingsView: View {
    @EnvironmentObject private var browser: BrowserStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var selectedCategory: SettingsCategory = .appearance
    @State private var searchText = ""
    @State private var isCategoryDrawerPresented = false
    @State private var isSearchPresented = false
    @State private var showingClearConfirmation = false
    @State private var showingResetConfirmation = false
    @State private var isClearing = false
    @FocusState private var isSearchFocused: Bool

    // These keys are intentionally shared with the browser shell. Settings changes
    // should alter the live chrome rather than remain cosmetic preferences.
    @AppStorage("helium.theme") private var theme = "System"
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
    @AppStorage("helium.performance.memorySaver") private var memorySaver = true
    @AppStorage("helium.performance.preloadPages") private var preloadPages = false
    @AppStorage("helium.startup.behavior") private var startupBehavior = "Open the New Tab page"
    @AppStorage("helium.accessibility.fullKeyboardAccess") private var fullKeyboardAccess = true
    @AppStorage("helium.system.backgroundActivity") private var backgroundActivity = true

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                VStack(spacing: 0) {
                    settingsToolbar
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
            "Restore Helium appearance settings to their defaults?",
            isPresented: $showingResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("Restore Defaults", role: .destructive, action: restoreAppearanceDefaults)
        }
    }

    private var settingsToolbar: some View {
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
        .frame(height: 54)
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
                        Button {
                            selectedCategory = category
                            isCategoryDrawerPresented = false
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: category.symbol)
                                    .font(.system(size: 14, weight: .medium))
                                    .frame(width: 20)
                                Text(category.rawValue)
                                    .font(.system(size: 14, weight: .medium))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .foregroundStyle(
                                selectedCategory == category
                                    ? HeliumTheme.primaryText
                                    : HeliumTheme.secondaryText
                            )
                            .padding(.horizontal, 14)
                            .frame(height: 36)
                            .background(
                                selectedCategory == category ? HeliumTheme.selected : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selectedCategory == category ? .isSelected : [])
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
        ScrollView(.vertical, showsIndicators: false) {
            categoryDetail
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, horizontalSizeClass == .regular ? 28 : 16)
                .padding(.top, horizontalSizeClass == .regular ? 31 : 20)
                .padding(.bottom, 36)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func drawerWidth(for availableWidth: CGFloat) -> CGFloat {
        min(300, max(260, availableWidth - 48))
    }

    @ViewBuilder
    private var categoryDetail: some View {
        switch selectedCategory {
        case .profiles:
            informationalSection(
                title: "Profiles",
                rows: [
                    ("Personal profile", "Bookmarks, history, and preferences are stored on this device."),
                    ("Private browsing", "Private tabs use a non-persistent WebKit data store.")
                ]
            )
        case .appearance:
            appearanceSection
        case .privacy:
            privacySection
        case .performance:
            performanceSection
        case .searchEngine:
            searchEngineSection
        case .defaultBrowser:
            informationalSection(
                title: "Default browser",
                rows: [("Make Helium your default", "Choose Helium in the iOS or iPadOS Default Browser App setting.")]
            )
        case .onStartup:
            startupSection
        case .languages:
            informationalSection(
                title: "Languages",
                rows: [("App language", "Helium currently follows your system language and region settings.")]
            )
        case .downloads:
            informationalSection(
                title: "Downloads",
                rows: [("Download location", "Downloads are managed through the iOS share and Files interfaces.")]
            )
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

    private var appearanceSection: some View {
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
                SettingsValueRow(title: "Theme", value: "", showsExternalLink: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Theme, \(theme)")
            SettingsDivider()
            Menu {
                Toggle("Show home button", isOn: $showHomeButton)
                Toggle("Center the address bar", isOn: $centerAddressBar)
                Toggle("Minimal address bar", isOn: $minimalAddressBar)
            } label: {
                SettingsValueRow(title: "Customize your toolbar", value: "", showsExternalLink: true)
            }
            .buttonStyle(.plain)
            SettingsDivider()
            SettingsPickerRow(
                title: "Browser layout",
                selection: $browserLayout,
                options: ["Classic", "Dynamic", "Compact", "Vertical"]
            )
            SettingsToggleRow(title: "Show vertical tabs on right side", isOn: $verticalTabsRight, inset: true)
            SettingsToggleRow(title: "Center the address bar", isOn: $centerAddressBar, inset: true)
            SettingsToggleRow(title: "Minimal address bar", isOn: $minimalAddressBar, inset: true)
            SettingsToggleRow(
                title: "Frameless mode",
                subtitle: "Automatically hide browser UI until you hover the window edge",
                isOn: $framelessMode
            )
            SettingsDivider()
            SettingsToggleRow(title: "Show a rounded frame around web contents", isOn: $roundedWebContent)
            SettingsDivider()
            SettingsToggleRow(
                title: "Show home button",
                subtitle: showHomeButton ? "Enabled" : "Disabled",
                isOn: $showHomeButton
            )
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
                options: ["Right", "Left"]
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
            SettingsPickerRow(
                title: "Page zoom",
                selection: $pageZoom,
                options: ["75%", "80%", "90%", "100%", "110%", "125%", "150%"]
            )
            SettingsDivider()
            SettingsToggleRow(title: "Open new tabs next to the active tab", isOn: $openTabsNextToActive)
            SettingsToggleRow(title: "Cycle tabs in recently used order with Ctrl+Tab", isOn: $ctrlTabMRU)
            SettingsToggleRow(title: "Quick page link copying", isOn: $quickLinkCopying)
            SettingsToggleRow(title: "Use Command+S to toggle vertical tabs", isOn: $commandSTogglesVerticalTabs)
            SettingsToggleRow(title: "Automatically pin new tab groups", isOn: $automaticallyPinTabGroups)
            SettingsToggleRow(title: "Drag and drop tabs into split view", isOn: $splitViewDragAndDrop)
        }
    }

    private var privacySection: some View {
        settingsSection(title: "Privacy and security") {
            SettingsPickerRow(
                title: "Protection level",
                selection: privacyBinding(\.shieldLevel),
                options: ShieldLevel.allCases,
                titleForOption: { $0.rawValue.capitalized }
            )
            SettingsDivider()
            SettingsToggleRow(title: "Block ads", isOn: privacyBinding(\.blockAds))
            SettingsToggleRow(title: "Block trackers", isOn: privacyBinding(\.blockTrackers))
            SettingsToggleRow(title: "Block third-party cookies", isOn: privacyBinding(\.blockThirdPartyCookies))
            SettingsToggleRow(title: "Fingerprint protection", isOn: privacyBinding(\.blockFingerprinting))
            SettingsToggleRow(title: "Upgrade connections to HTTPS", isOn: privacyBinding(\.upgradeConnections))
            SettingsToggleRow(title: "Global Privacy Control", isOn: privacyBinding(\.sendGlobalPrivacyControl))
            SettingsToggleRow(title: "Do Not Track", isOn: privacyBinding(\.sendDoNotTrack))
        }
    }

    private var performanceSection: some View {
        settingsSection(title: "Performance") {
            SettingsToggleRow(
                title: "Memory Saver",
                subtitle: "Reduce memory used by tabs you have not opened recently",
                isOn: $memorySaver
            )
            SettingsDivider()
            SettingsToggleRow(
                title: "Preload pages",
                subtitle: "Load likely destinations before you select them",
                isOn: $preloadPages
            )
        }
    }

    private var searchEngineSection: some View {
        settingsSection(title: "Search engine") {
            SettingsPickerRow(
                title: "Search engine used in the address bar",
                selection: preferenceBinding(\.searchEngine),
                options: SearchEngine.allCases,
                titleForOption: { $0.displayName }
            )
        }
    }

    private var startupSection: some View {
        settingsSection(title: "On startup") {
            SettingsPickerRow(
                title: "When Helium starts",
                selection: $startupBehavior,
                options: ["Open the New Tab page", "Continue where you left off"]
            )
        }
    }

    private var accessibilitySection: some View {
        settingsSection(title: "Accessibility") {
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
        VStack(alignment: .leading, spacing: 14) {
            Text("Reset settings")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(HeliumTheme.secondaryText)

            VStack(spacing: 0) {
                Button {
                    showingResetConfirmation = true
                } label: {
                    SettingsValueRow(title: "Restore appearance settings", value: "")
                }
                .buttonStyle(.plain)

                SettingsDivider()

                Button(role: .destructive) {
                    showingClearConfirmation = true
                } label: {
                    HStack {
                        Text("Clear browsing data")
                            .foregroundStyle(Color.red)
                        Spacer()
                        if isClearing {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                }
                .buttonStyle(.plain)
                .disabled(isClearing)
            }
            .background(
                SettingsPalette.card,
                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
        }
    }

    private var aboutSection: some View {
        settingsSection(title: "About Helium") {
            SettingsValueRow(title: "Engine", value: "Apple WebKit")
            SettingsDivider()
            SettingsValueRow(title: "Version", value: "0.1.0")
            SettingsDivider()
            Link(destination: URL(string: "https://helium.computer")!) {
                SettingsValueRow(title: "Official Helium project", value: "", showsExternalLink: true)
            }
            .buttonStyle(.plain)
            SettingsDivider()
            Text("Unofficial community port. Not affiliated with or endorsed by imput LLC. No analytics or first-party advertising.")
                .font(.system(size: 12.5))
                .foregroundStyle(HeliumTheme.secondaryText)
                .padding(16)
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
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return SettingsCategory.allCases }
        return SettingsCategory.allCases.filter {
            $0.rawValue.localizedCaseInsensitiveContains(query)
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

    private func restoreAppearanceDefaults() {
        theme = "System"
        browserLayout = "Classic"
        verticalTabsRight = false
        centerAddressBar = false
        minimalAddressBar = false
        framelessMode = false
        roundedWebContent = true
        showHomeButton = false
        bookmarksBar = "Only show on New Tab page"
        showBookmarkGroups = true
        sidePanel = "Right"
        showTabPreviews = true
        showTabMemoryUsage = false
        fontSize = "Medium (Recommended)"
        pageZoom = "100%"
        openTabsNextToActive = false
        ctrlTabMRU = false
        quickLinkCopying = true
        commandSTogglesVerticalTabs = true
        automaticallyPinTabGroups = true
        splitViewDragAndDrop = true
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
    case appearance = "Appearance"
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
    }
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
