import HeliumCore
import SwiftUI

struct ShieldsPanel: View {
    private enum Scope: String, CaseIterable, Identifiable {
        case site = "This site"
        case global = "All sites"
        var id: String { rawValue }
    }

    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    @State private var isShowingMore = false
    @State private var scope: Scope = .site

    private let panelWidth: CGFloat = 286

    var body: some View {
        GeometryReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                panel
                    .frame(width: min(panelWidth, max(240, proxy.size.width - 24)))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(HeliumTheme.window)
        }
        .foregroundStyle(HeliumTheme.primaryText)
        .background(HeliumTheme.window.ignoresSafeArea())
        .presentationBackground(HeliumTheme.window)
        .preferredColorScheme(.dark)
    }

    private var panel: some View {
        VStack(spacing: 0) {
            hostHeader
            scopePicker
            powerControl
            statistics
            actionRow
            if isShowingMore {
                expandedProtections
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            moreLessFooter
        }
        .background(HeliumTheme.window)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(HeliumTheme.border, lineWidth: 1)
        }
    }

    private var hostHeader: some View {
        Text(host)
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .padding(.horizontal, 12)
            .background(HeliumTheme.border)
            .accessibilityLabel("Shields for \(host)")
    }

    private var scopePicker: some View {
        Picker("Settings scope", selection: $scope) {
            ForEach(Scope.allCases) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .padding(10)
        .background(HeliumTheme.raised)
        .overlay(alignment: .bottom) { sectionDivider }
    }

    private var powerControl: some View {
        Button { toggleCurrentScope() } label: {
            VStack(spacing: 5) {
                Image(systemName: "power")
                    .font(.system(size: 66, weight: .medium))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(shieldsEnabled ? HeliumTheme.shieldAccent : HeliumTheme.tertiaryText)
                Text(shieldsEnabled ? "Shields are up" : "Shields are down")
                    .font(.system(size: 12, weight: .semibold))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(height: 118)
        .background(HeliumTheme.window)
        .accessibilityLabel(shieldsEnabled ? "Turn shields off" : "Turn shields on")
        .accessibilityValue(scope.rawValue)
        .overlay(alignment: .bottom) { sectionDivider }
    }

    private var statistics: some View {
        VStack(spacing: 9) {
            metric(title: "Estimated rule matches", value: "\(tab.privacyMetrics.estimatedRuleMatches)")
            metric(title: "Observed domains", value: "\(tab.privacyMetrics.observedDomains)")
            metric(title: "WebKit rules", value: tab.privacyMetrics.ruleState.title)
            Text("Best-effort estimates — public WKWebView does not report exact blocked requests.")
                .font(.system(size: 9))
                .foregroundStyle(HeliumTheme.tertiaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
        }
        .padding(.vertical, 11)
        .frame(minHeight: 142)
        .frame(maxWidth: .infinity)
        .background(HeliumTheme.window)
        .accessibilityElement(children: .combine)
        .overlay(alignment: .bottom) { sectionDivider }
    }

    private func metric(title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 8)
            Text(value).foregroundStyle(HeliumTheme.secondaryText)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 14)
    }

    private var actionRow: some View {
        HStack(spacing: 20) {
            Spacer(minLength: 0)
            Button {
                scope = .site
                showMore()
            } label: {
                Image(systemName: "list.bullet.rectangle").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Show this site's protection details")
            Button {
                scope = .global
                showMore()
            } label: {
                Image(systemName: "gearshape.2.fill").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Show global shield settings")
        }
        .font(.system(size: 20, weight: .medium))
        .buttonStyle(.plain)
        .padding(.horizontal, 9)
        .frame(height: 44)
        .background(HeliumTheme.border)
        .overlay(alignment: .bottom) { sectionDivider }
    }

    private var expandedProtections: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(scope == .site ? "Site protections" : "Default protections")
                        .font(.system(size: 12, weight: .semibold))
                    if scope == .site {
                        Text(siteStatusText)
                            .font(.system(size: 9))
                            .foregroundStyle(HeliumTheme.tertiaryText)
                    }
                }
                Spacer()
                if scope == .site, browser.hasSitePrivacyOverride(for: tab) {
                    Button("Reset") { browser.resetSitePrivacy(for: tab) }
                        .font(.system(size: 11, weight: .semibold))
                }
            }
            .padding(12)
            sectionDivider

            modePicker("Ads & cosmetic filtering", selection: settingBinding(\.adsBlocking, \.adsBlocking))
            modePicker("Trackers", selection: settingBinding(\.trackersBlocking, \.trackersBlocking))
            modePicker("Cookies", selection: settingBinding(\.cookieBlocking, \.cookieBlocking))
            modePicker("HTTPS upgrades", selection: settingBinding(\.httpsUpgrade, \.httpsUpgrade))

            protectionToggle("Fingerprinting protection", global: \.blockFingerprinting, site: \.blockFingerprinting)
            protectionToggle("Block cookie notices", global: \.blockCookieNotices, site: \.blockCookieNotices)
            protectionToggle("Block social widgets", global: \.blockSocialWidgets, site: \.blockSocialWidgets)
            protectionToggle("Block remote fonts", global: \.blockRemoteFonts, site: \.blockRemoteFonts)
            protectionToggle("Block media", global: \.blockMedia, site: \.blockMedia)
            protectionToggle("Block popups", global: \.blockPopups, site: \.blockPopups)
            protectionToggle("Block all scripts", global: \.blockScripts, site: \.blockScripts, tint: .orange)
            protectionToggle("Global Privacy Control", global: \.sendGlobalPrivacyControl, site: \.sendGlobalPrivacyControl)
            protectionToggle("Do Not Track", global: \.sendDoNotTrack, site: \.sendDoNotTrack, showsDivider: false)

            if let error = browser.privacyError {
                sectionDivider
                Text("Rule update failed; the last working rules remain active. \(error)")
                    .font(.system(size: 10))
                    .foregroundStyle(Color.orange.opacity(0.95))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            sectionDivider
        }
        .background(HeliumTheme.raised)
    }

    private func modePicker<Value: Hashable & CaseIterable & Identifiable>(
        _ title: String,
        selection: Binding<Value>
    ) -> some View where Value.AllCases: RandomAccessCollection, Value.ID == String {
        HStack {
            Text(title)
            Spacer(minLength: 8)
            Picker(title, selection: selection) {
                ForEach(Value.allCases) { value in
                    Text(String(describing: value).modeTitle).tag(value)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
        .font(.system(size: 11))
        .frame(minHeight: 38)
        .padding(.horizontal, 12)
        .overlay(alignment: .bottom) { sectionDivider.padding(.leading, 12) }
    }

    private func protectionToggle(
        _ title: String,
        global: WritableKeyPath<PrivacySettings, Bool>,
        site: WritableKeyPath<SitePrivacyOverride, Bool?>,
        tint: Color = HeliumTheme.shieldAccent,
        showsDivider: Bool = true
    ) -> some View {
        Toggle(title, isOn: settingBinding(global, site))
            .font(.system(size: 11))
            .tint(tint)
            .controlSize(.mini)
            .frame(minHeight: 36)
            .padding(.horizontal, 12)
            .overlay(alignment: .bottom) {
                if showsDivider { sectionDivider.padding(.leading, 12) }
            }
    }

    private var moreLessFooter: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.18)) { isShowingMore.toggle() }
        } label: {
            HStack {
                Text(isShowingMore ? "Less" : "More")
                Spacer()
                Image(systemName: isShowingMore ? "chevron.up" : "chevron.down")
                    .font(.system(size: 11, weight: .bold))
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
        }
        .font(.system(size: 15, weight: .semibold))
        .buttonStyle(.plain)
        .background(HeliumTheme.window)
    }

    private var sectionDivider: some View {
        Rectangle().fill(HeliumTheme.border.opacity(0.9)).frame(height: 1).accessibilityHidden(true)
    }

    private func showMore() {
        withAnimation(.easeInOut(duration: 0.18)) { isShowingMore = true }
    }

    private var host: String { tab.url?.host(percentEncoded: false) ?? "newtab.chrome-scheme" }

    private var shieldsEnabled: Bool {
        scope == .site
            ? browser.shieldsAreEnabled(for: tab)
            : browser.preferences.privacy.shieldLevel != .off
    }

    private var siteStatusText: String {
        if tab.isPrivate { return "Private override — kept in memory only" }
        return browser.hasSitePrivacyOverride(for: tab) ? "Customized for \(host)" : "Using global defaults"
    }

    private func toggleCurrentScope() {
        if scope == .site {
            browser.toggleShields(for: tab)
        } else {
            var preferences = browser.preferences
            preferences.privacy.shieldLevel = shieldsEnabled ? .off : .standard
            browser.preferences = preferences
        }
    }

    private func settingBinding<Value>(
        _ global: WritableKeyPath<PrivacySettings, Value>,
        _ site: WritableKeyPath<SitePrivacyOverride, Value?>
    ) -> Binding<Value> {
        Binding(
            get: {
                scope == .global
                    ? browser.preferences.privacy[keyPath: global]
                    : browser.effectivePrivacy(for: tab)[keyPath: global]
            },
            set: { value in
                if scope == .global {
                    var preferences = browser.preferences
                    preferences.privacy[keyPath: global] = value
                    browser.preferences = preferences
                } else {
                    browser.updateSitePrivacy(for: tab) { $0[keyPath: site] = value }
                }
            }
        )
    }
}

private extension PrivacyRuleState {
    var title: String {
        switch self {
        case .off: "Off"
        case .active: "Active"
        case .updating: "Updating"
        case .lastKnownGood: "Last working set"
        case .unavailable: "Unavailable"
        }
    }
}

private extension String {
    var modeTitle: String {
        switch self {
        case "thirdParty": "Third-party blocked"
        case "all": "All blocked"
        case "allow": "Allow"
        default: prefix(1).uppercased() + dropFirst()
        }
    }
}
