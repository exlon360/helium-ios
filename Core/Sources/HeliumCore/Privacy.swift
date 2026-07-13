import Foundation

public enum ShieldLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case off
    case standard
    case aggressive

    public var id: String { rawValue }
}

public enum AdsBlockingMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case off
    case standard
    case aggressive

    public var id: String { rawValue }
}

public enum TrackerBlockingMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case off
    case standard
    case aggressive

    public var id: String { rawValue }
}

public enum CookieBlockingMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case allow
    case thirdParty
    case all

    public var id: String { rawValue }
}

public enum HTTPSUpgradeMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case off
    case standard
    case strict

    public var id: String { rawValue }
}

/// Privacy controls modeled after Helium's desktop shield controls. WebKit
/// content rules implement the network-facing subset; navigation-time HTTPS
/// and JavaScript policy are applied by the app's WKNavigationDelegate.
public struct PrivacySettings: Codable, Equatable, Hashable, Sendable {
    public var shieldLevel: ShieldLevel
    public var adsBlocking: AdsBlockingMode
    public var trackersBlocking: TrackerBlockingMode
    public var cookieBlocking: CookieBlockingMode
    public var httpsUpgrade: HTTPSUpgradeMode
    public var blockFingerprinting: Bool
    public var blockScripts: Bool
    public var blockCookieNotices: Bool
    public var blockSocialWidgets: Bool
    public var blockRemoteFonts: Bool
    public var blockMedia: Bool
    public var blockPopups: Bool
    public var sendGlobalPrivacyControl: Bool
    public var sendDoNotTrack: Bool

    /// Legacy booleans remain writable so older UI and saved settings continue
    /// to work while preserving an already-selected aggressive mode.
    public var blockAds: Bool {
        get { adsBlocking != .off }
        set { adsBlocking = newValue ? (adsBlocking == .aggressive ? .aggressive : .standard) : .off }
    }

    public var blockTrackers: Bool {
        get { trackersBlocking != .off }
        set { trackersBlocking = newValue ? (trackersBlocking == .aggressive ? .aggressive : .standard) : .off }
    }

    public var blockThirdPartyCookies: Bool {
        get { cookieBlocking != .allow }
        set { cookieBlocking = newValue ? .thirdParty : .allow }
    }

    public var upgradeConnections: Bool {
        get { httpsUpgrade != .off }
        set { httpsUpgrade = newValue ? .standard : .off }
    }

    public init(
        shieldLevel: ShieldLevel = .standard,
        blockAds: Bool = true,
        blockTrackers: Bool = true,
        blockThirdPartyCookies: Bool = true,
        blockFingerprinting: Bool = true,
        blockScripts: Bool = false,
        upgradeConnections: Bool = true,
        sendGlobalPrivacyControl: Bool = true,
        sendDoNotTrack: Bool = true,
        adsBlocking: AdsBlockingMode? = nil,
        trackersBlocking: TrackerBlockingMode? = nil,
        cookieBlocking: CookieBlockingMode? = nil,
        httpsUpgrade: HTTPSUpgradeMode? = nil,
        blockCookieNotices: Bool = true,
        blockSocialWidgets: Bool = false,
        blockRemoteFonts: Bool = false,
        blockMedia: Bool = false,
        blockPopups: Bool = true
    ) {
        self.shieldLevel = shieldLevel
        self.adsBlocking = adsBlocking ?? (blockAds ? .standard : .off)
        self.trackersBlocking = trackersBlocking ?? (blockTrackers ? .standard : .off)
        self.cookieBlocking = cookieBlocking ?? (blockThirdPartyCookies ? .thirdParty : .allow)
        self.httpsUpgrade = httpsUpgrade ?? (upgradeConnections ? .standard : .off)
        self.blockFingerprinting = blockFingerprinting
        self.blockScripts = blockScripts
        self.blockCookieNotices = blockCookieNotices
        self.blockSocialWidgets = blockSocialWidgets
        self.blockRemoteFonts = blockRemoteFonts
        self.blockMedia = blockMedia
        self.blockPopups = blockPopups
        self.sendGlobalPrivacyControl = sendGlobalPrivacyControl
        self.sendDoNotTrack = sendDoNotTrack
    }

    /// The actual policy to apply. A shield-level Off is authoritative and
    /// disables every protection, including injected privacy signals.
    public var effective: PrivacySettings {
        guard shieldLevel != .off else {
            return PrivacySettings(
                shieldLevel: .off,
                blockAds: false,
                blockTrackers: false,
                blockThirdPartyCookies: false,
                blockFingerprinting: false,
                blockScripts: false,
                upgradeConnections: false,
                sendGlobalPrivacyControl: false,
                sendDoNotTrack: false,
                adsBlocking: .off,
                trackersBlocking: .off,
                cookieBlocking: .allow,
                httpsUpgrade: .off,
                blockCookieNotices: false,
                blockSocialWidgets: false,
                blockRemoteFonts: false,
                blockMedia: false,
                blockPopups: false
            )
        }
        return self
    }

    private enum CodingKeys: String, CodingKey {
        case shieldLevel
        case adsBlocking
        case trackersBlocking
        case cookieBlocking
        case httpsUpgrade
        case blockAds
        case blockTrackers
        case blockThirdPartyCookies
        case blockFingerprinting
        case blockScripts
        case upgradeConnections
        case blockCookieNotices
        case blockSocialWidgets
        case blockRemoteFonts
        case blockMedia
        case blockPopups
        case sendGlobalPrivacyControl
        case sendDoNotTrack
    }

    /// The old schema contained only booleans. Decode those as Standard modes;
    /// missing newer keys receive Helium's privacy-preserving defaults.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        shieldLevel = try values.decodeIfPresent(ShieldLevel.self, forKey: .shieldLevel) ?? .standard
        let legacyAds = try values.decodeIfPresent(Bool.self, forKey: .blockAds) ?? true
        let legacyTrackers = try values.decodeIfPresent(Bool.self, forKey: .blockTrackers) ?? true
        let legacyCookies = try values.decodeIfPresent(Bool.self, forKey: .blockThirdPartyCookies) ?? true
        let legacyHTTPS = try values.decodeIfPresent(Bool.self, forKey: .upgradeConnections) ?? true
        adsBlocking = try values.decodeIfPresent(AdsBlockingMode.self, forKey: .adsBlocking)
            ?? (legacyAds ? .standard : .off)
        trackersBlocking = try values.decodeIfPresent(TrackerBlockingMode.self, forKey: .trackersBlocking)
            ?? (legacyTrackers ? .standard : .off)
        cookieBlocking = try values.decodeIfPresent(CookieBlockingMode.self, forKey: .cookieBlocking)
            ?? (legacyCookies ? .thirdParty : .allow)
        httpsUpgrade = try values.decodeIfPresent(HTTPSUpgradeMode.self, forKey: .httpsUpgrade)
            ?? (legacyHTTPS ? .standard : .off)
        blockFingerprinting = try values.decodeIfPresent(Bool.self, forKey: .blockFingerprinting) ?? true
        blockScripts = try values.decodeIfPresent(Bool.self, forKey: .blockScripts) ?? false
        blockCookieNotices = try values.decodeIfPresent(Bool.self, forKey: .blockCookieNotices) ?? true
        blockSocialWidgets = try values.decodeIfPresent(Bool.self, forKey: .blockSocialWidgets) ?? false
        blockRemoteFonts = try values.decodeIfPresent(Bool.self, forKey: .blockRemoteFonts) ?? false
        blockMedia = try values.decodeIfPresent(Bool.self, forKey: .blockMedia) ?? false
        blockPopups = try values.decodeIfPresent(Bool.self, forKey: .blockPopups) ?? true
        sendGlobalPrivacyControl = try values.decodeIfPresent(Bool.self, forKey: .sendGlobalPrivacyControl) ?? true
        sendDoNotTrack = try values.decodeIfPresent(Bool.self, forKey: .sendDoNotTrack) ?? true
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(shieldLevel, forKey: .shieldLevel)
        try values.encode(adsBlocking, forKey: .adsBlocking)
        try values.encode(trackersBlocking, forKey: .trackersBlocking)
        try values.encode(cookieBlocking, forKey: .cookieBlocking)
        try values.encode(httpsUpgrade, forKey: .httpsUpgrade)
        // Also encode the original booleans so an older app can read the file.
        try values.encode(blockAds, forKey: .blockAds)
        try values.encode(blockTrackers, forKey: .blockTrackers)
        try values.encode(blockThirdPartyCookies, forKey: .blockThirdPartyCookies)
        try values.encode(blockFingerprinting, forKey: .blockFingerprinting)
        try values.encode(blockScripts, forKey: .blockScripts)
        try values.encode(upgradeConnections, forKey: .upgradeConnections)
        try values.encode(blockCookieNotices, forKey: .blockCookieNotices)
        try values.encode(blockSocialWidgets, forKey: .blockSocialWidgets)
        try values.encode(blockRemoteFonts, forKey: .blockRemoteFonts)
        try values.encode(blockMedia, forKey: .blockMedia)
        try values.encode(blockPopups, forKey: .blockPopups)
        try values.encode(sendGlobalPrivacyControl, forKey: .sendGlobalPrivacyControl)
        try values.encode(sendDoNotTrack, forKey: .sendDoNotTrack)
    }
}

/// Optional values inherit from the global policy. Removing an override resets
/// a site without copying today's global values into long-lived storage.
public struct SitePrivacyOverride: Codable, Equatable, Hashable, Sendable {
    public var shieldLevel: ShieldLevel?
    public var adsBlocking: AdsBlockingMode?
    public var trackersBlocking: TrackerBlockingMode?
    public var cookieBlocking: CookieBlockingMode?
    public var httpsUpgrade: HTTPSUpgradeMode?
    public var blockFingerprinting: Bool?
    public var blockScripts: Bool?
    public var blockCookieNotices: Bool?
    public var blockSocialWidgets: Bool?
    public var blockRemoteFonts: Bool?
    public var blockMedia: Bool?
    public var blockPopups: Bool?
    public var sendGlobalPrivacyControl: Bool?
    public var sendDoNotTrack: Bool?

    public init(
        shieldLevel: ShieldLevel? = nil,
        adsBlocking: AdsBlockingMode? = nil,
        trackersBlocking: TrackerBlockingMode? = nil,
        cookieBlocking: CookieBlockingMode? = nil,
        httpsUpgrade: HTTPSUpgradeMode? = nil,
        blockFingerprinting: Bool? = nil,
        blockScripts: Bool? = nil,
        blockCookieNotices: Bool? = nil,
        blockSocialWidgets: Bool? = nil,
        blockRemoteFonts: Bool? = nil,
        blockMedia: Bool? = nil,
        blockPopups: Bool? = nil,
        sendGlobalPrivacyControl: Bool? = nil,
        sendDoNotTrack: Bool? = nil
    ) {
        self.shieldLevel = shieldLevel
        self.adsBlocking = adsBlocking
        self.trackersBlocking = trackersBlocking
        self.cookieBlocking = cookieBlocking
        self.httpsUpgrade = httpsUpgrade
        self.blockFingerprinting = blockFingerprinting
        self.blockScripts = blockScripts
        self.blockCookieNotices = blockCookieNotices
        self.blockSocialWidgets = blockSocialWidgets
        self.blockRemoteFonts = blockRemoteFonts
        self.blockMedia = blockMedia
        self.blockPopups = blockPopups
        self.sendGlobalPrivacyControl = sendGlobalPrivacyControl
        self.sendDoNotTrack = sendDoNotTrack
    }

    public var isEmpty: Bool {
        shieldLevel == nil && adsBlocking == nil && trackersBlocking == nil
            && cookieBlocking == nil && httpsUpgrade == nil
            && blockFingerprinting == nil && blockScripts == nil
            && blockCookieNotices == nil && blockSocialWidgets == nil
            && blockRemoteFonts == nil && blockMedia == nil && blockPopups == nil
            && sendGlobalPrivacyControl == nil && sendDoNotTrack == nil
    }

    public func applying(to global: PrivacySettings) -> PrivacySettings {
        var result = global
        if let shieldLevel { result.shieldLevel = shieldLevel }
        if let adsBlocking { result.adsBlocking = adsBlocking }
        if let trackersBlocking { result.trackersBlocking = trackersBlocking }
        if let cookieBlocking { result.cookieBlocking = cookieBlocking }
        if let httpsUpgrade { result.httpsUpgrade = httpsUpgrade }
        if let blockFingerprinting { result.blockFingerprinting = blockFingerprinting }
        if let blockScripts { result.blockScripts = blockScripts }
        if let blockCookieNotices { result.blockCookieNotices = blockCookieNotices }
        if let blockSocialWidgets { result.blockSocialWidgets = blockSocialWidgets }
        if let blockRemoteFonts { result.blockRemoteFonts = blockRemoteFonts }
        if let blockMedia { result.blockMedia = blockMedia }
        if let blockPopups { result.blockPopups = blockPopups }
        if let sendGlobalPrivacyControl { result.sendGlobalPrivacyControl = sendGlobalPrivacyControl }
        if let sendDoNotTrack { result.sendDoNotTrack = sendDoNotTrack }
        return result
    }
}

public struct BrowserPreferences: Codable, Equatable, Sendable {
    public var searchEngine: SearchEngine
    public var privacy: PrivacySettings

    public init(searchEngine: SearchEngine = .duckDuckGo, privacy: PrivacySettings = PrivacySettings()) {
        self.searchEngine = searchEngine
        self.privacy = privacy
    }

    private enum CodingKeys: String, CodingKey { case searchEngine, privacy }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        searchEngine = try values.decodeIfPresent(SearchEngine.self, forKey: .searchEngine) ?? .duckDuckGo
        privacy = try values.decodeIfPresent(PrivacySettings.self, forKey: .privacy) ?? PrivacySettings()
    }
}

public enum ContentBlockerRuleError: Error, Equatable, Sendable {
    case invalidJSONObject
    case invalidUTF8
}

/// Generates deterministic WKContentRuleList rules from a curated baseline and
/// a GPL-compatible snapshot of simple host filters from uBlock Origin uAssets.
/// WebKit cannot execute uBO scriptlets or procedural cosmetic filters, so this
/// remains an iOS-native approximation rather than a claim of engine parity.
public enum ContentBlockerRuleGenerator {
    private static let curatedAdDomains = [
        "2mdn.net", "adform.net", "adition.com", "adnxs.com", "adroll.com",
        "adsafeprotected.com", "adsrvr.org", "adtechus.com", "advertising.com",
        "amazon-adsystem.com", "bidswitch.net", "casalemedia.com", "contextweb.com",
        "criteo.com", "criteo.net", "doubleclick.net", "everesttech.net", "exoclick.com",
        "googleadservices.com", "googlesyndication.com", "gumgum.com", "indexww.com",
        "lijit.com", "media.net", "moatads.com", "openx.net", "outbrain.com",
        "pubmatic.com", "revcontent.com", "rubiconproject.com", "sharethrough.com",
        "smartadserver.com", "spotxchange.com", "taboola.com", "teads.tv",
        "triplelift.com", "yieldmo.com", "zedo.com"
    ]

    private static let curatedTrackerDomains = [
        "adjust.com", "amplitude.com", "app-measurement.com", "appsflyer.com", "branch.io",
        "chartbeat.com", "clarity.ms", "comscore.com", "contentsquare.net", "demdex.net",
        "dynatrace.com", "google-analytics.com", "googletagmanager.com", "heap.io",
        "hotjar.com", "kissmetrics.io", "mathtag.com", "mixpanel.com", "mparticle.com",
        "newrelic.com", "omtrdc.net", "optimizely.com", "quantserve.com",
        "scorecardresearch.com", "segment.com", "segment.io", "sentry.io", "snowplow.io",
        "tealiumiq.com", "visualwebsiteoptimizer.com", "webtrends.com", "fullstory.com"
    ]

    private static let adDomains = Array(
        Set(curatedAdDomains + BundledFilterDomains.ads)
    ).sorted()

    private static let trackerDomains = Array(
        Set(curatedTrackerDomains + BundledFilterDomains.trackers)
    ).sorted()

    private static let fingerprintDomains = [
        "51degrees.com", "bluecava.com", "deviceatlas.com", "fingerprint.com",
        "fingerprintjs.com", "fpjs.io", "iovation.com", "perimeterx.net", "threatmetrix.com"
    ]

    private static let socialDomains = [
        "connect.facebook.net", "platform.twitter.com", "platform.x.com", "platform.linkedin.com",
        "widgets.pinterest.com", "disqus.com", "instagram.com", "snap.licdn.com",
        "tiktok.com", "addthis.com", "addthisedge.com", "sharethis.com"
    ]

    private static let securityDomains = [
        "coinhive.com", "coin-hive.com", "cryptoloot.pro", "authedmine.com",
        "browsermine.com", "webmine.cz", "webminepool.com", "minero.cc",
        "jsccnn.com", "jsecoin.com", "cryptonoter.com"
    ]

    // Aggressive mode supplements the curated host baseline with conservative
    // third-party URL-path heuristics. Keeping these out of Standard avoids the
    // higher breakage risk while giving users a materially stronger option.
    private static let aggressiveAdPathFilters = [
        #"/ads?[0-9]*[./?&=_-]"#,
        #"/adserver[0-9]*[./?&=_-]"#,
        #"/advert[^/]*[./?&=_-]"#,
        #"/banner[^/]*[./?&=_-]"#,
        #"/promoted[^/]*[./?&=_-]"#,
        #"/sponsor[^/]*[./?&=_-]"#
    ]

    private static let aggressiveTrackerPathFilters = [
        #"/analytics?[./?&=_-]"#,
        #"/beacon[./?&=_-]"#,
        #"/collect[./?&=_-]"#,
        #"/event[./?&=_-]"#,
        #"/pixel[./?&=_-]"#,
        #"/telemetry[./?&=_-]"#,
        #"/tracker[./?&=_-]"#,
        #"/tracking[./?&=_-]"#
    ]

    public static func makeJSON(settings: PrivacySettings, exceptions: [String] = []) throws -> String {
        let object = rules(settings: settings, exceptions: exceptions)
        guard JSONSerialization.isValidJSONObject(object) else { throw ContentBlockerRuleError.invalidJSONObject }
        let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        guard let json = String(data: data, encoding: .utf8) else { throw ContentBlockerRuleError.invalidUTF8 }
        return json
    }

    public static func makeData(settings: PrivacySettings, exceptions: [String] = []) throws -> Data {
        Data(try makeJSON(settings: settings, exceptions: exceptions).utf8)
    }

    /// Generates only the WebKit-native controls that are not supplied by the
    /// Brave filter components. The app uses this beside adblock-rust output;
    /// the full generator remains available as a no-Rust fallback and for the
    /// platform-independent package tests.
    public static func makeSupplementalJSON(
        settings: PrivacySettings,
        exceptions: [String] = []
    ) throws -> String {
        let object = rules(
            settings: settings,
            exceptions: exceptions,
            includeBundledNetworkBaseline: false
        )
        guard JSONSerialization.isValidJSONObject(object) else {
            throw ContentBlockerRuleError.invalidJSONObject
        }
        let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        guard let json = String(data: data, encoding: .utf8) else {
            throw ContentBlockerRuleError.invalidUTF8
        }
        return json
    }

    public static func makeJSON(preferences: BrowserPreferences, exceptions: [String] = []) throws -> String {
        try makeJSON(settings: preferences.privacy, exceptions: exceptions)
    }

    /// Domain matches are exposed only for the panel's explicitly labeled
    /// best-effort page estimate. WKWebView does not expose rule-hit counts.
    public static func estimatedBlockingDomains(settings: PrivacySettings) -> [String] {
        let settings = settings.effective
        guard settings.shieldLevel != .off else { return [] }
        var domains = securityDomains
        if settings.adsBlocking != .off { domains += adDomains }
        if settings.trackersBlocking != .off { domains += trackerDomains }
        if settings.blockFingerprinting { domains += fingerprintDomains }
        if settings.blockSocialWidgets || settings.shieldLevel == .aggressive { domains += socialDomains }
        return Array(Set(domains)).sorted()
    }

    private static func rules(
        settings: PrivacySettings,
        exceptions: [String],
        includeBundledNetworkBaseline: Bool = true
    ) -> [[String: Any]] {
        let settings = settings.effective
        guard settings.shieldLevel != .off else { return [] }
        var result: [[String: Any]] = []
        let commonTypes = ["image", "style-sheet", "script", "font", "media", "raw", "popup", "svg-document"]

        if includeBundledNetworkBaseline {
            result += blockingRules(domains: securityDomains, resourceTypes: ["script", "raw"])
        }

        if includeBundledNetworkBaseline, settings.adsBlocking != .off {
            result += blockingRules(
                domains: adDomains,
                resourceTypes: commonTypes,
                loadTypes: settings.adsBlocking == .standard ? ["third-party"] : nil
            )
            if settings.adsBlocking == .aggressive {
                result += pathBlockingRules(
                    filters: aggressiveAdPathFilters,
                    resourceTypes: commonTypes
                )
            }
        }

        if includeBundledNetworkBaseline, settings.trackersBlocking != .off {
            result += blockingRules(
                domains: trackerDomains,
                resourceTypes: ["image", "script", "raw"],
                loadTypes: settings.trackersBlocking == .standard ? ["third-party"] : nil
            )
            if settings.trackersBlocking == .aggressive {
                result += pathBlockingRules(
                    filters: aggressiveTrackerPathFilters,
                    resourceTypes: ["image", "script", "raw"]
                )
            }
        }

        if settings.blockFingerprinting {
            result += blockingRules(domains: fingerprintDomains, resourceTypes: ["script", "raw"])
        }

        if settings.blockSocialWidgets || settings.shieldLevel == .aggressive {
            result += blockingRules(domains: socialDomains, resourceTypes: commonTypes)
        }

        if settings.blockCookieNotices {
            result.append(cssHidingRule(selector: "#onetrust-banner-sdk, #onetrust-consent-sdk, .qc-cmp2-container, .fc-consent-root, .didomi-popup-container, .truste_overlay, .truste_box_overlay, .cookie-consent-banner, .cookie-banner, [id*='cookie-banner'], [class*='cookie-consent']"))
        }

        switch settings.cookieBlocking {
        case .allow:
            break
        case .thirdParty:
            result.append(rule(urlFilter: ".*", action: "block-cookies", loadTypes: ["third-party"]))
        case .all:
            result.append(rule(urlFilter: ".*", action: "block-cookies"))
        }

        if settings.blockScripts {
            result.append(rule(urlFilter: ".*", action: "block", resourceTypes: ["script"]))
        }
        if settings.blockRemoteFonts {
            result.append(rule(urlFilter: ".*", action: "block", resourceTypes: ["font"], loadTypes: ["third-party"]))
        }
        if settings.blockMedia {
            result.append(rule(urlFilter: ".*", action: "block", resourceTypes: ["media"]))
        }
        if settings.blockPopups {
            result.append(rule(urlFilter: ".*", action: "block", resourceTypes: ["popup"]))
        }

        let domains = normalizedExceptionDomains(exceptions)
        if !domains.isEmpty {
            result.append([
                "trigger": ["url-filter": ".*", "if-domain": domains.flatMap { [$0, "*.\($0)"] }],
                "action": ["type": "ignore-previous-rules"]
            ])
        }
        return result
    }

    private static func rule(
        urlFilter: String,
        action: String,
        resourceTypes: [String]? = nil,
        loadTypes: [String]? = nil
    ) -> [String: Any] {
        var trigger: [String: Any] = ["url-filter": urlFilter]
        if let resourceTypes { trigger["resource-type"] = resourceTypes }
        if let loadTypes { trigger["load-type"] = loadTypes }
        return ["trigger": trigger, "action": ["type": action]]
    }

    private static func cssHidingRule(selector: String) -> [String: Any] {
        ["trigger": ["url-filter": ".*"], "action": ["type": "css-display-none", "selector": selector]]
    }

    /// WebKit's content-blocker regex dialect intentionally does not support
    /// alternation, so domain groups are emitted as separate rules.
    private static func blockingRules(
        domains: [String],
        resourceTypes: [String],
        loadTypes: [String]? = nil
    ) -> [[String: Any]] {
        domains.map { domain in
            let escapedDomain = domain.replacingOccurrences(of: ".", with: #"\."#)
            return rule(
                urlFilter: #"^https?://([^/]+\.)?"# + escapedDomain + "/",
                action: "block",
                resourceTypes: resourceTypes,
                loadTypes: loadTypes
            )
        }
    }

    private static func pathBlockingRules(
        filters: [String],
        resourceTypes: [String]
    ) -> [[String: Any]] {
        filters.map {
            rule(
                urlFilter: $0,
                action: "block",
                resourceTypes: resourceTypes,
                loadTypes: ["third-party"]
            )
        }
    }

    private static func normalizedExceptionDomains(_ domains: [String]) -> [String] {
        var seen = Set<String>()
        return domains.compactMap { rawDomain in
            let candidate = rawDomain.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !candidate.isEmpty else { return nil }
            let withScheme = candidate.contains("://") ? candidate : "https://\(candidate)"
            guard let host = URLComponents(string: withScheme)?.host,
                  host.contains(".") || host == "localhost" else { return nil }
            let domain = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
            guard seen.insert(domain).inserted else { return nil }
            return domain
        }.sorted()
    }
}

/// App-friendly spelling retained alongside the focused generator name.
public enum ContentBlockerRuleFactory {
    public static func makeJSON(preferences: BrowserPreferences, exceptions: [String] = []) throws -> String {
        try ContentBlockerRuleGenerator.makeJSON(settings: preferences.privacy, exceptions: exceptions)
    }
}
