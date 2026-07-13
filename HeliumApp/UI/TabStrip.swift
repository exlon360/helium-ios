import SwiftUI

struct TabStrip: View {
    @EnvironmentObject private var browser: BrowserStore
    @Binding var isExpanded: Bool
    @Binding var isShowingSettings: Bool
    var isPhoneOverlay = false
    var isRightAligned = false

    @AppStorage("helium.verticalTabs.width") private var savedExpandedWidth = 200.0

    private let collapsedWidth: CGFloat = 42

    private var width: CGFloat {
        guard isExpanded else { return collapsedWidth }
        if isPhoneOverlay { return 264 }
        return min(max(CGFloat(savedExpandedWidth), 160), 340)
    }

    var body: some View {
        VStack(spacing: 0) {
            toggleRow
            settingsRow

            ScrollViewReader { reader in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(browser.tabs) { tab in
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
            Rectangle()
                .fill(HeliumTheme.subtleBorder)
                .frame(width: 0.5)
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
                Image(systemName: "rectangle.leftthird.inset.filled")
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
                railToolbarButton("line.3.horizontal.decrease", label: "Search tabs") { }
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

    private var settingsRow: some View {
        Button {
            isShowingSettings = true
        } label: {
            if isExpanded {
                HStack(spacing: 8) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 18, height: 18)
                    Text("Settings")
                        .font(.system(size: 12.5))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if isShowingSettings {
                        Image(systemName: "xmark")
                            .font(.system(size: 9.5, weight: .semibold))
                            .frame(width: 20, height: 24)
                    }
                }
                .padding(.leading, 7)
                .padding(.trailing, 3)
                .frame(height: 30)
                .background(
                    isShowingSettings ? HeliumTheme.selected : Color.clear,
                    in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                )
            } else {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 30, height: 30)
                    .background(
                        isShowingSettings ? HeliumTheme.selected : Color.clear,
                        in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                    )
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(isShowingSettings ? HeliumTheme.primaryText : HeliumTheme.secondaryText)
        .padding(.horizontal, 6)
        .frame(height: 32)
        .accessibilityLabel("Settings")
        .accessibilityAddTraits(isShowingSettings ? .isSelected : [])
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
                .frame(height: 32)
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

struct HorizontalTabStrip: View {
    @EnvironmentObject private var browser: BrowserStore
    @Binding var isShowingSettings: Bool

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 3) {
                Button {
                    isShowingSettings = true
                } label: {
                    Label("Settings", systemImage: "gearshape.fill")
                        .font(.system(size: 12.5))
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(
                            isShowingSettings ? HeliumTheme.selected : Color.clear,
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                }
                .buttonStyle(.plain)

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
        .background(HeliumTheme.sidebar)
        .overlay(alignment: .bottom) {
            Rectangle().fill(HeliumTheme.subtleBorder).frame(height: 0.5)
        }
    }
}

private struct HorizontalTabRow: View {
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    let select: () -> Void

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
            .accessibilityLabel("Close \(tab.title)")
        }
        .padding(.leading, 9)
        .padding(.trailing, 3)
        .frame(width: 178, height: 28)
        .background(
            browser.selectedTabID == tab.id ? HeliumTheme.selected : Color.clear,
            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: select)
        .contextMenu {
            Button("Close Tab", systemImage: "xmark") { browser.close(tab) }
            Button("Open in Split View", systemImage: "rectangle.split.2x1") {
                browser.openInSplitView(tab)
            }
        }
    }
}

private struct VerticalTabRow: View {
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    let isExpanded: Bool
    let isRightAligned: Bool
    let select: () -> Void

    private var isSelected: Bool { browser.selectedTabID == tab.id }

    var body: some View {
        Group {
            if isExpanded { expandedRow } else { collapsedRow }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: select)
        .contextMenu {
            Button("Close Tab", systemImage: "xmark") { browser.close(tab) }
            Button("Open in Split View", systemImage: "rectangle.split.2x1") {
                browser.openInSplitView(tab)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tab.title)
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
            .accessibilityLabel("Close \(tab.title)")
        }
        .padding(.leading, 7)
        .padding(.trailing, 3)
        .frame(height: 32)
        .background(
            isSelected ? HeliumTheme.selected : Color.clear,
            in: RoundedRectangle(cornerRadius: 5, style: .continuous)
        )
    }

    private var collapsedRow: some View {
        TabFavicon(tab: tab)
            .frame(width: 30, height: 30)
            .background(
                isSelected ? HeliumTheme.selected : Color.clear,
                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
            )
    }
}

private struct TabFavicon: View {
    @ObservedObject var tab: BrowserTab

    var body: some View {
        Group {
            if tab.url == nil {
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
    }

    private var fallback: some View {
        Image(systemName: "globe")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(HeliumTheme.secondaryText)
            .frame(width: 16, height: 16)
    }
}
