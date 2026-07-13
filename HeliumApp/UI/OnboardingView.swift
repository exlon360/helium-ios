import SwiftUI
import UIKit
import HeliumCore

enum HeliumOnboardingKeys {
    static let completed = "helium.completedOnboarding"
    static let servicesEnabled = "helium.services.enabled"
    static let servicesConsent = "helium.services.userConsented"
    static let bangsUpdates = "helium.services.bangs"
    static let filterUpdates = "helium.services.filterUpdates"
    static let wantsDefaultBrowser = "helium.onboarding.wantsDefaultBrowser"
}

/// The native iPhone and iPad counterpart of Helium's official setup flow.
/// Desktop-only steps stay in the canonical order and are skipped when iOS has
/// no safe API that can perform them.
struct HeliumOnboardingView: View {
    @EnvironmentObject private var browser: BrowserStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL

    @AppStorage(HeliumOnboardingKeys.completed) private var completed = false
    @AppStorage(HeliumOnboardingKeys.servicesEnabled) private var servicesEnabled = true
    @AppStorage(HeliumOnboardingKeys.servicesConsent) private var servicesConsent = false
    @AppStorage(HeliumOnboardingKeys.bangsUpdates) private var bangsUpdates = true
    @AppStorage(HeliumOnboardingKeys.filterUpdates) private var filterUpdates = true
    @AppStorage(HeliumOnboardingKeys.wantsDefaultBrowser) private var wantsDefaultBrowser = true

    @State private var page: Page = .welcome
    @State private var selectedEngineID = "duckDuckGo"

    private let canonicalFlow: [Page] = [
        .welcome,
        .heliumServices,
        .searchEngine,
        .dataImport,
        .passwordManager,
        .defaultBrowser,
        .finish
    ]

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                OnboardingPalette.background
                    .ignoresSafeArea()

                LinearGradient(
                    colors: [OnboardingPalette.gradientStart, OnboardingPalette.gradientEnd],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                pageView(for: page, availableSize: proxy.size)
                    .id(page)
                    .transition(pageTransition)

                if page.showsPersistentNavigation {
                    VStack {
                        Spacer()
                        navigationButtons
                            .padding(.bottom, max(24, proxy.safeAreaInsets.bottom + 8))
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .foregroundStyle(OnboardingPalette.primary)
            .fontWeight(.medium)
        }
        .tint(OnboardingPalette.blue)
    }

    @ViewBuilder
    private func pageView(for page: Page, availableSize: CGSize) -> some View {
        switch page {
        case .welcome:
            welcomePage(availableSize: availableSize)
        case .heliumServices:
            servicesPage
        case .searchEngine:
            searchEnginePage
        case .dataImport:
            dataImportPage
        case .passwordManager:
            passwordManagerPage
        case .defaultBrowser:
            defaultBrowserPage(availableSize: availableSize)
        case .finish:
            finishPage(availableSize: availableSize)
        }
    }

    private func welcomePage(availableSize: CGSize) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                Spacer(minLength: 40)

                VStack(spacing: 32) {
                    VStack(spacing: 16) {
                        Image("HeliumGlyph")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 64, height: 64)
                            .accessibilityHidden(true)

                        VStack(spacing: 16) {
                            Text("Meet Helium")
                                .font(.onboarding(size: availableSize.width < 500 ? 42 : 48, weight: .medium))
                                .tracking(-1.2)
                                .foregroundStyle(OnboardingPalette.primary)

                            Text("Configure your browser just the way you want it, or use\nthe default preset with best privacy and comfort.")
                                .font(.onboarding(size: availableSize.width < 500 ? 18 : 20, weight: .medium))
                                .foregroundStyle(OnboardingPalette.secondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) {
                            useDefaultsButton
                            configureButton
                        }

                        VStack(spacing: 8) {
                            useDefaultsButton
                            configureButton
                        }
                    }
                }
                .frame(maxWidth: 700)
                .padding(.horizontal, 24)

                Spacer(minLength: 56)

                VStack(spacing: 7) {
                    Text(.init("By continuing, you agree to the [privacy policy](https://helium.computer/privacy) and [terms of use](https://helium.computer/terms)."))
                        .environment(\.openURL, OpenURLAction { url in
                            openURL(url)
                            return .handled
                        })

                    Text("You can skip setup and come back later, but Helium services won't work without it.")
                }
                .font(.onboarding(size: 12, weight: .medium))
                .foregroundStyle(OnboardingPalette.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .padding(.bottom, 30)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: max(availableSize.height, 610))
        }
        .scrollIndicators(.hidden)
    }

    private var useDefaultsButton: some View {
        OnboardingActionButton(
            title: "Use defaults",
            systemImage: "checkmark",
            isPrimary: false,
            action: useDefaults
        )
    }

    private var configureButton: some View {
        OnboardingActionButton(
            title: "Configure",
            systemImage: "arrow.right",
            isPrimary: true,
            action: { move(1) }
        )
    }

    private var servicesPage: some View {
        setupScrollPage {
            OnboardingPageHeader(
                title: "Helium services",
                subtitle: "Services are not active until you consent to using them.\nChanges will be applied after you go to the next page.",
                systemImage: nil,
                usesHeliumLogo: true
            )

            VStack(spacing: 12) {
                OnboardingToggleCard(
                    title: "Allow connecting to Helium services",
                    description: "Helium services provide extension downloads, native !bangs, filter-list updates, and browser updates on desktop. This iOS build currently keeps its supported equivalents on-device and does not contact that service.",
                    isOn: $servicesEnabled
                )

                Rectangle()
                    .fill(OnboardingPalette.elevated.opacity(0.15))
                    .frame(height: 1)
                    .padding(.horizontal, 20)

                OnboardingToggleCard(
                    title: "Allow downloading the !bangs list",
                    description: "Saved for Helium compatibility. This iOS build uses its bundled on-device !bang shortcuts and does not download the desktop list.",
                    isOn: $bangsUpdates,
                    isEnabled: servicesEnabled
                )

                OnboardingToggleCard(
                    title: "Allow downloading filter lists for Shields",
                    description: "Saved for Helium compatibility. Shields uses a pinned Brave filter snapshot compiled on-device into WebKit rules; remote list updates are not available in this build.",
                    isOn: $filterUpdates,
                    isEnabled: servicesEnabled
                )
            }
            .padding(.top, 24)
        }
    }

    private var searchEnginePage: some View {
        setupScrollPage {
            OnboardingPageHeader(
                title: "Default search engine",
                subtitle: "You can change your choice later in Settings.\nEngines are ordered by privacy.",
                systemImage: "magnifyingglass"
            )

            VStack(spacing: 12) {
                ForEach(SearchChoice.officialOrder) { engine in
                    OnboardingSearchCard(
                        engine: engine,
                        isSelected: selectedEngineID == engine.id,
                        action: { select(engine) }
                    )
                }
            }
            .padding(.top, 24)
        }
    }

    /// Kept in the upstream page order. iOS does not expose another browser's
    /// bookmarks, history, or extension profile, so this page is skipped.
    private var dataImportPage: some View {
        setupScrollPage {
            OnboardingPageHeader(
                title: "Take your stuff with you",
                subtitle: "Transfer your most important bookmarks, history,\nand extensions from other browsers.",
                systemImage: "square.and.arrow.down"
            )

            OnboardingNoticeCard(
                systemImage: "iphone",
                title: "No import source is available",
                description: "iOS does not allow Helium to inspect another browser's bookmarks, history, or extensions. This step is skipped automatically."
            )
            .padding(.top, 24)
        }
    }

    /// Password-manager suggestions are disabled upstream and therefore remain
    /// skipped here as well.
    private var passwordManagerPage: some View {
        setupScrollPage {
            OnboardingPageHeader(
                title: "Password manager",
                subtitle: "Helium doesn't have a built-in password manager, by design.\nWould you like to install a browser-agnostic one?",
                systemImage: "lock.shield"
            )

            OnboardingNoticeCard(
                systemImage: "key.icloud",
                title: "Use your iOS password provider",
                description: "Password AutoFill is managed in the Settings app. Helium does not install desktop browser extensions on iPhone or iPad."
            )
            .padding(.top, 24)
        }
    }

    private func defaultBrowserPage(availableSize: CGSize) -> some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer()

                OnboardingPageHeader(
                    title: "Ready to switch to Helium?",
                    subtitle: "Better privacy, speed, and comfort. All in one click.\nLet's make links open in Helium by default.",
                    systemImage: "heart.circle",
                    verticalTitle: true
                )

                VStack(spacing: 12) {
                    OnboardingChoiceCard(
                        title: "Yes",
                        description: "Make Helium my default browser.",
                        systemImage: "checkmark",
                        isSelected: wantsDefaultBrowser,
                        action: { wantsDefaultBrowser = true }
                    )

                    OnboardingChoiceCard(
                        title: "No",
                        description: "Just trying Helium for now.",
                        systemImage: "xmark",
                        isSelected: !wantsDefaultBrowser,
                        action: { wantsDefaultBrowser = false }
                    )
                }

                Text("iOS requires this choice in Settings. The Default Browser App option only appears when the installed build is eligible; sideloaded signing may not provide it.")
                    .font(.onboarding(size: 13, weight: .medium))
                    .foregroundStyle(OnboardingPalette.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)

                Spacer(minLength: 116)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .frame(minHeight: max(availableSize.height, 560))
        }
        .scrollIndicators(.hidden)
    }

    private func finishPage(availableSize: CGSize) -> some View {
        ScrollView {
            VStack(spacing: 32) {
                Spacer(minLength: 64)

                Image("HeliumGlyph")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 64, height: 64)
                    .accessibilityHidden(true)

                VStack(spacing: 16) {
                    Text("Ready to browse?")
                        .font(.onboarding(size: availableSize.width < 500 ? 42 : 48, weight: .medium))
                        .tracking(-1.2)

                    Text("The setup is complete, thank you for choosing Helium.\nTime to enjoy the Internet again.")
                        .font(.onboarding(size: availableSize.width < 500 ? 18 : 20, weight: .medium))
                        .foregroundStyle(OnboardingPalette.secondary)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 8) {
                    OnboardingActionButton(
                        title: "Back",
                        systemImage: "arrow.left",
                        isPrimary: false,
                        action: { move(-1) }
                    )

                    OnboardingActionButton(
                        title: "Let's go!",
                        systemImage: "checkmark",
                        isPrimary: true,
                        action: finish
                    )
                }

                Spacer(minLength: 64)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
            .frame(minHeight: max(availableSize.height, 560))
        }
        .scrollIndicators(.hidden)
    }

    private func setupScrollPage<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                content()
            }
            .frame(maxWidth: 600)
            .padding(.horizontal, 18)
            .padding(.top, 48)
            .padding(.bottom, 112)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    private var navigationButtons: some View {
        HStack(spacing: 8) {
            OnboardingActionButton(
                title: "Back",
                systemImage: "arrow.left",
                isPrimary: false,
                action: { move(-1) }
            )
            .background(.ultraThinMaterial, in: Capsule())

            OnboardingActionButton(
                title: "Next",
                systemImage: "arrow.right",
                isPrimary: true,
                action: next
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
    }

    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .offset(y: 30).combined(with: .opacity),
            removal: .offset(y: -30).combined(with: .opacity)
        )
    }

    private func shouldSkip(_ candidate: Page) -> Bool {
        switch candidate {
        case .dataImport:
            // Unlike desktop Chromium, iOS supplies no importable browser profiles.
            true
        case .passwordManager:
            // This recommendation page is currently disabled in upstream Helium too.
            true
        case .defaultBrowser:
            // This KSign/sideload target intentionally has no Apple-approved
            // default-browser entitlement. Upstream skips this page when the
            // platform reports that becoming default is unavailable.
            true
        default:
            false
        }
    }

    private func move(_ direction: Int) {
        guard let current = canonicalFlow.firstIndex(of: page) else { return }
        var candidate = current + direction
        while canonicalFlow.indices.contains(candidate), shouldSkip(canonicalFlow[candidate]) {
            candidate += direction
        }
        guard canonicalFlow.indices.contains(candidate) else { return }

        let change = { page = canonicalFlow[candidate] }
        if reduceMotion {
            change()
        } else {
            withAnimation(.easeOut(duration: 0.28), change)
        }
    }

    private func next() {
        if page == .heliumServices {
            servicesConsent = true
        }

        if page == .searchEngine {
            applyConfiguredSearchEngine()
        }

        if page == .defaultBrowser, wantsDefaultBrowser {
            move(1)
            if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                openURL(settingsURL)
            }
            return
        }

        move(1)
    }

    private func select(_ choice: SearchChoice) {
        selectedEngineID = choice.id
        if let engine = SearchEngine(rawValue: choice.id) {
            var preferences = browser.preferences
            preferences.searchEngine = engine
            browser.preferences = preferences
        }
    }

    private func applyConfiguredSearchEngine() {
        guard let engine = SearchEngine(rawValue: selectedEngineID) else { return }
        var preferences = browser.preferences
        preferences.searchEngine = engine
        browser.preferences = preferences
    }

    private func useDefaults() {
        // These are Helium's actual fresh-profile browser defaults: DuckDuckGo and
        // standard Shields with all baseline protections enabled except script blocking.
        browser.preferences = BrowserPreferences(
            searchEngine: .duckDuckGo,
            privacy: PrivacySettings()
        )
        selectedEngineID = "duckDuckGo"
        servicesEnabled = true
        bangsUpdates = true
        filterUpdates = true
        servicesConsent = true
        resetFreshShellDefaults()
        completed = true
    }

    private func resetFreshShellDefaults() {
        let defaults = UserDefaults.standard
        defaults.set("System", forKey: "helium.theme")
        defaults.set("Classic", forKey: "helium.browser.layout")
        defaults.set(false, forKey: "helium.browser.verticalTabsRight")
        defaults.set(false, forKey: "helium.browser.centerAddressBar")
        defaults.set(false, forKey: "helium.browser.minimalAddressBar")
        defaults.set(false, forKey: "helium.browser.framelessMode")
        defaults.set(false, forKey: "helium.browser.frameless")
        defaults.set(true, forKey: "helium.browser.roundedContent")
        defaults.set(false, forKey: "helium.browser.showHomeButton")
        defaults.set("Only show on New Tab page", forKey: "helium.browser.bookmarksBar")
        defaults.set(true, forKey: "helium.browser.tabGroupsInBookmarks")
        defaults.set("Right", forKey: "helium.browser.sidePanels")
        defaults.set(true, forKey: "helium.browser.tabPreviews")
        defaults.set("Open the New Tab page", forKey: "helium.startup.behavior")
        defaults.set(true, forKey: "helium.verticalTabs.collapsed")
        defaults.set(200.0, forKey: "helium.verticalTabs.width")
        browser.resetToFreshNewTab()
    }

    private func finish() {
        applyConfiguredSearchEngine()
        servicesConsent = true
        completed = true
    }
}

private extension HeliumOnboardingView {
    enum Page: String, Hashable {
        case welcome
        case heliumServices
        case searchEngine
        case dataImport
        case passwordManager
        case defaultBrowser
        case finish

        var showsPersistentNavigation: Bool {
            self != .welcome && self != .finish
        }
    }
}

private struct SearchChoice: Identifiable {
    enum PrivacyCategory {
        case privateFirst
        case small
        case mainstream

        var systemImage: String {
            switch self {
            case .privateFirst: "checkmark.shield"
            case .small: "exclamationmark.shield"
            case .mainstream: "xmark.shield"
            }
        }
    }

    let id: String
    let name: String
    let description: String
    let category: PrivacyCategory
    let monogram: String
    let tint: Color

    static let officialOrder: [SearchChoice] = [
        SearchChoice(
            id: "duckDuckGo",
            name: "DuckDuckGo",
            description: "Privacy-focused. Relies on Bing results but promises to never track or profile you.",
            category: .privateFirst,
            monogram: "D",
            tint: Color(red: 0.87, green: 0.27, blue: 0.13)
        ),
        SearchChoice(
            id: "kagi",
            name: "Kagi",
            description: "Privacy-focused. Customizable results without ads or tracking. Requires a paid account.",
            category: .privateFirst,
            monogram: "K",
            tint: Color(red: 0.40, green: 0.28, blue: 0.83)
        ),
        SearchChoice(
            id: "ecosia",
            name: "Ecosia",
            description: "May plant trees for clicking ads. Relies on Bing and Google. Sends tracking data to Microsoft and Google.",
            category: .small,
            monogram: "E",
            tint: Color(red: 0.13, green: 0.57, blue: 0.30)
        ),
        SearchChoice(
            id: "qwant",
            name: "Qwant",
            description: "Based in Europe. Uses Bing results. Sends tracking data to Microsoft.",
            category: .small,
            monogram: "Q",
            tint: Color(red: 0.35, green: 0.23, blue: 0.75)
        ),
        SearchChoice(
            id: "google",
            name: "Google",
            description: "It's Google. It dominates the search market, collects extensive personal data, and profiles you.",
            category: .mainstream,
            monogram: "G",
            tint: Color(red: 0.23, green: 0.51, blue: 0.96)
        ),
        SearchChoice(
            id: "bing",
            name: "Bing",
            description: "Collects extensive personal data. Privacy controls are buried and limited. Subjectively overwhelming UI.",
            category: .mainstream,
            monogram: "B",
            tint: Color(red: 0.00, green: 0.62, blue: 0.60)
        )
    ]
}

private enum OnboardingPalette {
    static let primary = adaptive(
        light: UIColor(red: 0.051, green: 0.110, blue: 0.392, alpha: 1),
        dark: UIColor(red: 0.890, green: 0.902, blue: 0.949, alpha: 1)
    )
    static let secondary = adaptive(
        light: UIColor(red: 0.278, green: 0.353, blue: 0.498, alpha: 1),
        dark: UIColor(red: 0.561, green: 0.608, blue: 0.796, alpha: 1)
    )
    static let background = adaptive(
        light: UIColor(red: 0.984, green: 0.988, blue: 1.000, alpha: 1),
        dark: UIColor(red: 0.055, green: 0.067, blue: 0.137, alpha: 1)
    )
    static let gradientStart = adaptive(
        light: UIColor(red: 0.890, green: 0.910, blue: 1.000, alpha: 1),
        dark: UIColor(red: 0.082, green: 0.098, blue: 0.196, alpha: 1)
    )
    static let gradientEnd = adaptive(
        light: UIColor(red: 0.957, green: 0.969, blue: 1.000, alpha: 1),
        dark: UIColor(red: 0.176, green: 0.235, blue: 0.498, alpha: 1)
    )
    static let blue = Color(red: 0.204, green: 0.314, blue: 0.820)
    static let elevated = adaptive(
        light: UIColor(red: 0.204, green: 0.314, blue: 0.820, alpha: 1),
        dark: UIColor(red: 0.702, green: 0.745, blue: 0.925, alpha: 1)
    )
    static let buttonText = adaptive(
        light: .white,
        dark: UIColor(red: 0.890, green: 0.902, blue: 0.949, alpha: 1)
    )

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

private struct OnboardingActionButton: View {
    let title: String
    let systemImage: String
    let isPrimary: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.onboarding(size: 16, weight: .medium))
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
                .foregroundStyle(isPrimary ? OnboardingPalette.buttonText : OnboardingPalette.primary)
                .background(
                    isPrimary ? OnboardingPalette.blue : OnboardingPalette.elevated.opacity(0.07),
                    in: Capsule()
                )
                .overlay {
                    if !isPrimary {
                        Capsule()
                            .strokeBorder(OnboardingPalette.elevated.opacity(0.08), lineWidth: 1.5)
                    }
                }
        }
        .buttonStyle(OnboardingPressStyle())
        .accessibilityLabel(title)
    }
}

private struct OnboardingPageHeader: View {
    let title: String
    let subtitle: String
    let systemImage: String?
    var usesHeliumLogo = false
    var verticalTitle = false

    var body: some View {
        VStack(spacing: 8) {
            Group {
                if verticalTitle {
                    VStack(spacing: 10) { icon; heading }
                } else {
                    HStack(spacing: 10) { icon; heading }
                }
            }

            Text(subtitle)
                .font(.onboarding(size: 18, weight: .medium))
                .foregroundStyle(OnboardingPalette.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private var heading: some View {
        Text(title)
            .font(.onboarding(size: 32, weight: .medium))
            .tracking(-0.8)
            .multilineTextAlignment(.center)
    }

    @ViewBuilder
    private var icon: some View {
        if usesHeliumLogo {
            Image("HeliumGlyph")
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 32)
                .accessibilityHidden(true)
        } else if let systemImage {
            Image(systemName: systemImage)
                .font(.onboarding(size: verticalTitle ? 43 : 28, weight: .regular))
                .frame(width: verticalTitle ? 48 : 32, height: verticalTitle ? 48 : 32)
                .accessibilityHidden(true)
        }
    }
}

private struct OnboardingToggleCard: View {
    let title: String
    let description: String
    @Binding var isOn: Bool
    var isEnabled = true

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.onboarding(size: 18, weight: .medium))
                        .foregroundStyle(OnboardingPalette.primary)
                    Text(description)
                        .font(.onboarding(size: 15, weight: .medium))
                        .foregroundStyle(OnboardingPalette.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                OnboardingToggle(isOn: isOn)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 21)
            .padding(.vertical, 16)
            .background(OnboardingPalette.elevated.opacity(0.07), in: RoundedRectangle(cornerRadius: 24))
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(OnboardingPalette.elevated.opacity(0.05), lineWidth: 1.5)
            }
            .opacity(isEnabled ? 1 : 0.5)
        }
        .buttonStyle(OnboardingPressStyle())
        .disabled(!isEnabled)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

private struct OnboardingToggle: View {
    let isOn: Bool

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(isOn ? OnboardingPalette.blue : OnboardingPalette.elevated.opacity(0.30))
            Circle()
                .fill(OnboardingPalette.buttonText)
                .padding(3)
        }
        .frame(width: 48, height: 28)
        .animation(.easeOut(duration: 0.15), value: isOn)
        .accessibilityHidden(true)
    }
}

private struct OnboardingSearchCard: View {
    let engine: SearchChoice
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 18) {
                Text(engine.monogram)
                    .font(.onboarding(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(engine.tint, in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Image(systemName: engine.category.systemImage)
                            .font(.onboarding(size: 16, weight: .medium))
                        Text(engine.name)
                            .font(.onboarding(size: 18, weight: .medium))
                    }
                    .foregroundStyle(OnboardingPalette.primary)

                    Text(engine.description)
                        .font(.onboarding(size: 15, weight: .medium))
                        .foregroundStyle(OnboardingPalette.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 21)
            .padding(.vertical, 16)
            .background(OnboardingPalette.elevated.opacity(0.07), in: RoundedRectangle(cornerRadius: 24))
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(
                        isSelected ? OnboardingPalette.primary : OnboardingPalette.elevated.opacity(0.05),
                        lineWidth: isSelected ? 2 : 1.5
                    )
            }
        }
        .buttonStyle(OnboardingPressStyle())
        .accessibilityLabel("\(engine.name). \(engine.description)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct OnboardingChoiceCard: View {
    let title: String
    let description: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 18) {
                Image(systemName: systemImage)
                    .font(.onboarding(size: 27, weight: .regular))
                    .frame(width: 32, height: 32)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.onboarding(size: 18, weight: .medium))
                    Text(description)
                        .font(.onboarding(size: 16, weight: .medium))
                        .foregroundStyle(OnboardingPalette.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(OnboardingPalette.primary)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 21)
            .padding(.vertical, 16)
            .background(OnboardingPalette.elevated.opacity(0.07), in: RoundedRectangle(cornerRadius: 24))
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(
                        isSelected ? OnboardingPalette.primary : OnboardingPalette.elevated.opacity(0.05),
                        lineWidth: isSelected ? 2 : 1.5
                    )
            }
        }
        .buttonStyle(OnboardingPressStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct OnboardingNoticeCard: View {
    let systemImage: String
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 18) {
            Image(systemName: systemImage)
                .font(.onboarding(size: 27, weight: .regular))
                .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.onboarding(size: 18, weight: .medium))
                Text(description)
                    .font(.onboarding(size: 16, weight: .medium))
                    .foregroundStyle(OnboardingPalette.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 21)
        .padding(.vertical, 16)
        .background(OnboardingPalette.elevated.opacity(0.07), in: RoundedRectangle(cornerRadius: 24))
    }
}

private struct OnboardingPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

private extension Font {
    static func onboarding(size: CGFloat, weight: Font.Weight) -> Font {
        .custom("InstrumentSans-Regular", fixedSize: size).weight(weight)
    }
}

#Preview("iPad") {
    HeliumOnboardingView()
        .environmentObject(BrowserStore())
        .frame(width: 1024, height: 768)
}

#Preview("iPhone") {
    HeliumOnboardingView()
        .environmentObject(BrowserStore())
        .frame(width: 393, height: 852)
}
