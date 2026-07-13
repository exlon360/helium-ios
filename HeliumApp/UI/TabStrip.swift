import SwiftUI
import UIKit

struct TabStrip: View {
    @EnvironmentObject private var browser: BrowserStore
    @Binding var isExpanded: Bool
    @Binding var isShowingSettings: Bool
    var isPhoneOverlay = false
    var isRightAligned = false

    @AppStorage("helium.verticalTabs.width") private var savedExpandedWidth = 200.0
    @State private var isSearchingTabs = false
    @State private var searchQuery = ""
    @State private var resizeStartWidth: CGFloat?

    private let collapsedWidth: CGFloat = 42

    private var width: CGFloat {
        guard isExpanded else { return collapsedWidth }
        if isPhoneOverlay { return 264 }
        return min(max(CGFloat(savedExpandedWidth), 160), 340)
    }

    var body: some View {
        VStack(spacing: 0) {
            toggleRow

            if isExpanded, isSearchingTabs {
                tabSearchRow
            }

            ScrollViewReader { reader in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        if isShowingSettings {
                            VerticalSettingsTabRow(
                                isExpanded: isExpanded,
                                close: { isShowingSettings = false }
                            )
                        }

                        ForEach(filteredTabs) { tab in
                            VerticalTabRow(
                                tab: tab,
                                isExpanded: isExpanded,
                                isRightAligned: isRightAligned
                            ) {
                                isShowingSettings = false
                                browser.select(tab)
                            }
                            .environmentObject(browser)
                            .id(tab.id)
                        }

                        newTabRow
                    }
                    .padding(.horizontal, isExpanded ? 6 : 6)
                    .padding(.bottom, 6)
                }
                .onChange(of: browser.selectedTabID) { _, id in
                    guard let id else { return }
                    withAnimation(.easeInOut(duration: 0.18)) {
                        reader.scrollTo(id, anchor: .center)
                    }
                }
            }
        }
        .frame(width: width)
        .background(HeliumTheme.sidebar)
        .overlay(alignment: isRightAligned ? .leading : .trailing) {
            ZStack {
                Rectangle()
                    .fill(HeliumTheme.subtleBorder)
                    .frame(width: 0.5)

                if isExpanded, !isPhoneOverlay {
                    Color.clear
                        .frame(width: 10)
                        .contentShape(Rectangle())
                        .gesture(resizeGesture)
                        .accessibilityLabel("Resize vertical tabs")
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isExpanded)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Vertical tabs")
        .zIndex(20)
    }

    private var toggleRow: some View {
        HStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                Image(systemName: isRightAligned ? "rectangle.rightthird.inset.filled" : "rectangle.leftthird.inset.filled")
                    .font(.system(size: 13, weight: .semibold))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(.white)
                    .frame(width: 66, height: 22)
                    .background(
                        HeliumTheme.accent,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.white.opacity(0.22), lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isExpanded ? "Collapse vertical tabs" : "Expand vertical tabs")

            if isExpanded, !isRightAligned {
                railToolbarButton("line.3.horizontal.decrease", label: "Search tabs") {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        isSearchingTabs.toggle()
                        if !isSearchingTabs { searchQuery = "" }
                    }
                }
                railToolbarButton("chevron.left", label: "Back", isDisabled: !(browser.selectedTab?.canGoBack ?? false)) {
                    browser.selectedTab?.goBack()
                }
                railToolbarButton("chevron.right", label: "Forward", isDisabled: !(browser.selectedTab?.canGoForward ?? false)) {
                    browser.selectedTab?.goForward()
                }
                railToolbarButton(
                    browser.selectedTab?.isLoading == true ? "xmark" : "arrow.clockwise",
                    label: browser.selectedTab?.isLoading == true ? "Stop" : "Reload"
                ) {
                    browser.selectedTab?.reloadOrStop()
                }
            }
        }
        .frame(
            width: width,
            height: 34,
            alignment: isRightAligned ? .trailing : .leading
        )
        .offset(x: isRightAligned ? -6 : 6)
        .zIndex(30)
    }

    private func railToolbarButton(
        _ systemName: String,
        label: String,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(HeliumTheme.secondaryText)
                .frame(width: 29, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityLabel(label)
    }

    private var tabSearchRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(HeliumTheme.secondaryText)
            TextField("Search tabs", text: $searchQuery)
                .font(.system(size: 12))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button {
                searchQuery = ""
                isSearchingTabs = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close tab search")
        }
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(HeliumTheme.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 6).stroke(HeliumTheme.border, lineWidth: 0.75) }
        .padding(.horizontal, 6)
        .padding(.bottom, 3)
    }

    private var filteredTabs: [BrowserTab] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return browser.tabs }
        return browser.tabs.filter { tab in
            tab.title.localizedCaseInsensitiveContains(query) ||
                (tab.url?.absoluteString.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    private var resizeGesture: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                if resizeStartWidth == nil { resizeStartWidth = width }
                let direction: CGFloat = isRightAligned ? -1 : 1
                let proposed = (resizeStartWidth ?? width) + value.translation.width * direction
                savedExpandedWidth = Double(min(max(proposed, 160), 340))
            }
            .onEnded { _ in resizeStartWidth = nil }
    }

    private var newTabRow: some View {
        Button {
            isShowingSettings = false
            browser.newTab()
        } label: {
            if isExpanded {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 18, height: 18)
                    Text("New Tab")
                        .font(.system(size: 12.5))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(HeliumTheme.tertiaryText)
                .padding(.horizontal, 7)
                .frame(height: 30)
                .contentShape(Rectangle())
            } else {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(HeliumTheme.secondaryText)
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New tab")
    }
}

enum HorizontalTabStripStyle {
    case classic
    case dynamic
}

struct HorizontalTabStrip: View {
    @EnvironmentObject private var browser: BrowserStore
    @Binding var isShowingSettings: Bool
    var style: HorizontalTabStripStyle = .classic

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 3) {
                if isShowingSettings {
                    HorizontalSettingsTabRow {
                        isShowingSettings = false
                    }
                }

                ForEach(browser.tabs) { tab in
                    HorizontalTabRow(tab: tab) {
                        browser.select(tab)
                        isShowingSettings = false
                    }
                    .environmentObject(browser)
                }

                Button {
                    browser.newTab()
                    isShowingSettings = false
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 30, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("New tab")
            }
            .padding(.horizontal, 6)
        }
        .frame(height: 34)
        .foregroundStyle(HeliumTheme.primaryText)
        .background(style == .dynamic ? HeliumTheme.toolbar : HeliumTheme.sidebar)
        .overlay(alignment: style == .dynamic ? .top : .bottom) {
            Rectangle().fill(HeliumTheme.subtleBorder).frame(height: 0.5)
        }
        .accessibilityLabel(style == .dynamic ? "Dynamic tabs" : "Tabs")
    }
}

struct CompactTabStrip: View {
    @EnvironmentObject private var browser: BrowserStore
    @Binding var isShowingSettings: Bool

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                if isShowingSettings {
                    CompactSettingsTabRow { isShowingSettings = false }
                }

                ForEach(browser.tabs) { tab in
                    CompactTabRow(tab: tab) {
                        browser.select(tab)
                        isShowingSettings = false
                    }
                    .environmentObject(browser)
                }

                Button {
                    browser.newTab()
                    isShowingSettings = false
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 27, height: 27)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("New tab")
            }
        }
        .frame(minWidth: 96, maxWidth: 360, minHeight: 30, maxHeight: 30)
        .accessibilityLabel("Compact tabs")
    }
}

private struct VerticalSettingsTabRow: View {
    let isExpanded: Bool
    let close: () -> Void

    var body: some View {
        Button(action: close) {
            if isExpanded {
                HStack(spacing: 7) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 18, height: 18)
                    Text("Settings")
                        .font(.system(size: 12.5))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .semibold))
                        .frame(width: 20, height: 24)
                }
                .padding(.leading, 7)
                .padding(.trailing, 3)
                .frame(height: 30)
                .background(HeliumTheme.selected, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            } else {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 30, height: 30)
                    .background(HeliumTheme.selected, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(HeliumTheme.primaryText)
        .padding(.horizontal, 6)
        .accessibilityLabel("Close Settings tab")
        .accessibilityAddTraits(.isSelected)
    }
}

private struct HorizontalSettingsTabRow: View {
    let close: () -> Void

    var body: some View {
        Button(action: close) {
            HStack(spacing: 7) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 11.5, weight: .medium))
                Text("Settings")
                    .font(.system(size: 12.5))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .frame(width: 20, height: 24)
            }
            .padding(.leading, 9)
            .padding(.trailing, 3)
            .frame(width: 190, height: 31)
            .background(HeliumTheme.selected, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close Settings tab")
        .accessibilityAddTraits(.isSelected)
    }
}

private struct CompactSettingsTabRow: View {
    let close: () -> Void

    var body: some View {
        Button(action: close) {
            HStack(spacing: 5) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 10.5, weight: .medium))
                Text("Settings")
                    .font(.system(size: 11.5))
                    .lineLimit(1)
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .semibold))
            }
            .padding(.horizontal, 7)
            .frame(width: 116, height: 27)
            .background(HeliumTheme.selected, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close Settings tab")
        .accessibilityAddTraits(.isSelected)
    }
}

private struct CompactTabRow: View {
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    let select: () -> Void

    private var isSelected: Bool { browser.selectedTabID == tab.id }
    private var accessibilityTitle: String {
        tab.isPrivate ? "Incognito tab, \(tab.title)" : "Tab, \(tab.title)"
    }
    private var closeAccessibilityTitle: String {
        tab.isPrivate ? "Close incognito tab, \(tab.title)" : "Close \(tab.title)"
    }

    var body: some View {
        HStack(spacing: 5) {
            TabFavicon(tab: tab)
            Text(tab.title)
                .font(.system(size: 11.5))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                browser.close(tab)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .semibold))
                    .frame(width: 17, height: 21)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(closeAccessibilityTitle)
        }
        .padding(.leading, 7)
        .padding(.trailing, 2)
        .frame(width: 126, height: 27)
        .background(
            browser.selectedTabID == tab.id ? HeliumTheme.selected : Color.clear,
            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: select)
        .contextMenu {
            TabContextMenuItems(tab: tab)
                .environmentObject(browser)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: "Select tab", select)
        .accessibilityAction(named: "Close tab") { browser.close(tab) }
    }
}

private struct HorizontalTabRow: View {
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    let select: () -> Void

    private var isSelected: Bool { browser.selectedTabID == tab.id }
    private var accessibilityTitle: String {
        tab.isPrivate ? "Incognito tab, \(tab.title)" : "Tab, \(tab.title)"
    }
    private var closeAccessibilityTitle: String {
        tab.isPrivate ? "Close incognito tab, \(tab.title)" : "Close \(tab.title)"
    }

    var body: some View {
        HStack(spacing: 7) {
            TabFavicon(tab: tab)
            Text(tab.title)
                .font(.system(size: 12.5))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                browser.close(tab)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .frame(width: 20, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(closeAccessibilityTitle)
        }
        .padding(.leading, 9)
        .padding(.trailing, 3)
        .frame(width: 190, height: 31)
        .background(
            browser.selectedTabID == tab.id ? HeliumTheme.selected : Color.clear,
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: select)
        .contextMenu {
            TabContextMenuItems(tab: tab)
                .environmentObject(browser)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: "Select tab", select)
        .accessibilityAction(named: "Close tab") { browser.close(tab) }
    }
}

private struct VerticalTabRow: View {
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    let isExpanded: Bool
    let isRightAligned: Bool
    let select: () -> Void

    private var isSelected: Bool { browser.selectedTabID == tab.id }
    private var accessibilityTitle: String {
        tab.isPrivate ? "Incognito tab, \(tab.title)" : "Tab, \(tab.title)"
    }
    private var closeAccessibilityTitle: String {
        tab.isPrivate ? "Close incognito tab, \(tab.title)" : "Close \(tab.title)"
    }

    var body: some View {
        Group {
            if isExpanded { expandedRow } else { collapsedRow }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: select)
        .contextMenu {
            TabContextMenuItems(tab: tab)
                .environmentObject(browser)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: "Select tab", select)
        .accessibilityAction(named: "Close tab") { browser.close(tab) }
    }

    private var expandedRow: some View {
        HStack(spacing: 7) {
            TabFavicon(tab: tab)
            Text(tab.title)
                .font(.system(size: 12.5))
                .foregroundStyle(HeliumTheme.primaryText)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                browser.close(tab)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(HeliumTheme.secondaryText)
                    .frame(width: 20, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(closeAccessibilityTitle)
        }
        .padding(.leading, 7)
        .padding(.trailing, 3)
        .frame(height: 30)
        .background(
            isSelected ? HeliumTheme.selected : Color.clear,
            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
        )
    }

    private var collapsedRow: some View {
        TabFavicon(tab: tab)
            .frame(width: 30, height: 30)
            .background(
                isSelected ? HeliumTheme.selected : Color.clear,
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
            )
    }
}

private struct TabContextMenuItems: View {
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var tab: BrowserTab

    private var index: Int? {
        browser.tabs.firstIndex { $0.id == tab.id }
    }

    var body: some View {
        Button(tab.isLoading ? "Stop Loading" : "Reload", systemImage: tab.isLoading ? "xmark" : "arrow.clockwise") {
            tab.reloadOrStop()
        }
        Button("Duplicate Tab", systemImage: "plus.square.on.square") {
            browser.newTab(isPrivate: tab.isPrivate, url: tab.url)
        }
        if let url = tab.url {
            Button("Copy URL", systemImage: "link") {
                UIPasteboard.general.string = url.absoluteString
            }
        }
        Button("Open in Split View", systemImage: "rectangle.split.2x1") {
            browser.openInSplitView(tab)
        }

        Divider()

        Button("Close Tabs to Left", systemImage: "rectangle.leadinghalf.inset.filled") {
            closeTabsToLeft()
        }
        .disabled((index ?? 0) == 0)

        Button("Close Tabs to Right", systemImage: "rectangle.trailinghalf.inset.filled") {
            closeTabsToRight()
        }
        .disabled((index ?? max(browser.tabs.count - 1, 0)) >= browser.tabs.count - 1)

        Button("Close Other Tabs", systemImage: "rectangle.on.rectangle.slash") {
            browser.tabs.filter { $0.id != tab.id }.forEach(browser.close)
        }
        .disabled(browser.tabs.count <= 1)

        Button("Close Tab", systemImage: "xmark") {
            browser.close(tab)
        }
    }

    private func closeTabsToLeft() {
        guard let index else { return }
        Array(browser.tabs.prefix(index)).forEach(browser.close)
    }

    private func closeTabsToRight() {
        guard let index, index + 1 < browser.tabs.count else { return }
        Array(browser.tabs.suffix(from: index + 1)).forEach(browser.close)
    }
}

private struct TabFavicon: View {
    @ObservedObject var tab: BrowserTab

    var body: some View {
        Group {
            if tab.isPrivate {
                // AsyncImage uses URLSession caching outside the tab's
                // non-persistent WKWebsiteDataStore, so private tabs always use
                // a local incognito glyph instead of making a favicon request.
                Image(systemName: "eyeglasses")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(HeliumTheme.primaryText)
            } else if tab.url == nil {
                Image(systemName: "asterisk")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(HeliumTheme.primaryText)
            } else if let faviconURL = tab.faviconURL {
                AsyncImage(url: faviconURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFit()
                    } else {
                        fallback
                    }
                }
            } else {
                fallback
            }
        }
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    }

    private var fallback: some View {
        Image(systemName: "globe")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(HeliumTheme.secondaryText)
            .frame(width: 16, height: 16)
    }
}
