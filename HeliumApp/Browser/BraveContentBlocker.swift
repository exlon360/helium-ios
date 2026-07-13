import Foundation
import HeliumCore

struct BraveEncodedRuleList: Sendable {
    let identifier: String
    let json: String
    let ruleCount: Int
    let convertedFilterCount: Int
    let wasTruncated: Bool
}

struct BraveEncodedPrivacyProfile: Sendable {
    let settings: PrivacySettings
    let ruleLists: [BraveEncodedRuleList]
}

enum BraveContentBlockerError: LocalizedError, Sendable {
    case missingFilterComponent(String)
    case conversionFailed(String)
    case compilationFailed(String)
    case invalidRuleJSON(String)
    case invalidEngineVersion

    var errorDescription: String? {
        switch self {
        case .missingFilterComponent(let name):
            "The bundled Brave filter component \(name) is missing."
        case .conversionFailed(let message):
            "Brave adblock-rust could not convert the rules: \(message)"
        case .compilationFailed(let name):
            "WebKit did not return a compiled Brave rule list for \(name)."
        case .invalidRuleJSON(let name):
            "Brave produced invalid Apple content rules for \(name)."
        case .invalidEngineVersion:
            "The Brave adblock-rust version could not be read."
        }
    }
}

/// Uses the same adblock-rust content-blocking conversion path as Brave iOS,
/// then gives the supported network and cosmetic rules to WKContentRuleList.
/// Unsupported uBO scriptlets and redirect resources remain outside public
/// WKWebView's capabilities.
enum BraveContentBlocker {
    static let snapshotRevision = "46634bc6513a6902e2199383328c939c0d83cc5b"
    static let maximumRuleCount = 150_000

    static var engineDescription: String {
        guard let pointer = helium_brave_adblock_version() else {
            return "Brave adblock-rust"
        }
        return String(cString: pointer)
    }

    static func makeProfile(
        settings: PrivacySettings,
        cache: inout [String: BraveEncodedRuleList]
    ) throws -> BraveEncodedPrivacyProfile {
        let settings = settings.effective
        guard settings.shieldLevel != .off else {
            return BraveEncodedPrivacyProfile(settings: settings, ruleLists: [])
        }

        var requests: [RuleRequest] = []
        let adsAggressive = settings.adsBlocking == .aggressive || settings.shieldLevel == .aggressive
        let trackersAggressive = settings.trackersBlocking == .aggressive || settings.shieldLevel == .aggressive

        if settings.adsBlocking != .off {
            requests += componentRequests(
                .defaultAdblock,
                networkMode: adsAggressive ? .aggressive : .standard
            )
            // Brave marks these default-enabled components as always
            // aggressive: their intentionally targeted first-party rules are
            // not disabled by Standard mode.
            requests += componentRequests(.firstParty, networkMode: .general)
            requests += componentRequests(.mobilePromos, networkMode: .general)
        }
        if settings.trackersBlocking != .off {
            requests += componentRequests(
                .defaultPrivacy,
                networkMode: trackersAggressive ? .aggressive : .standard
            )
        }
        if settings.adsBlocking != .off || settings.trackersBlocking != .off {
            requests += componentRequests(
                .iosSpecific,
                networkMode: adsAggressive || trackersAggressive ? .aggressive : .standard
            )
        }
        if settings.blockCookieNotices {
            requests += componentRequests(.cookieNotices, networkMode: .general)
        }

        var seen = Set<String>()
        let uniqueRequests = requests.filter { seen.insert($0.identifier).inserted }
        var encoded: [BraveEncodedRuleList] = []
        encoded.reserveCapacity(uniqueRequests.count + 1)
        for request in uniqueRequests {
            try Task.checkCancellation()
            if let cached = cache[request.identifier] {
                encoded.append(cached)
                continue
            }
            if let rules = try encode(request) {
                try Task.checkCancellation()
                cache[request.identifier] = rules
                encoded.append(rules)
            }
        }

        let supplementalJSON = try ContentBlockerRuleGenerator.makeSupplementalJSON(settings: settings)
        if supplementalJSON != "[]" {
            let identifier = "helium-native-\(try settingsFingerprint(settings))"
            let supplemental = BraveEncodedRuleList(
                identifier: identifier,
                json: supplementalJSON,
                ruleCount: try ruleCount(in: supplementalJSON, named: identifier),
                convertedFilterCount: 0,
                wasTruncated: false
            )
            cache[identifier] = supplemental
            encoded.append(supplemental)
        }

        return BraveEncodedPrivacyProfile(settings: settings, ruleLists: encoded)
    }

    private enum Component: String, Sendable {
        case defaultAdblock = "brave-default-adblock"
        case defaultPrivacy = "brave-default-privacy"
        case iosSpecific = "brave-ios-specific"
        case firstParty = "brave-first-party"
        case cookieNotices = "brave-cookie-notices"
        case mobilePromos = "brave-mobile-promos"
    }

    private enum RuleKind: UInt32, Sendable {
        case network = 1
        case cosmetic = 2
    }

    private enum RuleMode: String, Sendable {
        case general
        case standard
        case aggressive
    }

    private struct RuleRequest: Sendable {
        let component: Component
        let kind: RuleKind
        let mode: RuleMode

        var identifier: String {
            "helium-brave-adblock125-\(component.rawValue)-\(kind)-\(mode.rawValue)-46634bc6"
        }
    }

    private static func componentRequests(
        _ component: Component,
        networkMode: RuleMode
    ) -> [RuleRequest] {
        [
            RuleRequest(component: component, kind: .network, mode: networkMode),
            RuleRequest(component: component, kind: .cosmetic, mode: .general)
        ]
    }

    private static func encode(_ request: RuleRequest) throws -> BraveEncodedRuleList? {
        guard let url = Bundle.main.url(
            forResource: request.component.rawValue,
            withExtension: "txt"
        ) else {
            throw BraveContentBlockerError.missingFilterComponent(request.component.rawValue)
        }
        let data = try Data(contentsOf: url, options: [.mappedIfSafe])
        var result = data.withUnsafeBytes { bytes in
            helium_brave_convert_filter_list(
                bytes.baseAddress?.assumingMemoryBound(to: UInt8.self),
                bytes.count,
                request.kind.rawValue
            )
        }
        defer { helium_brave_conversion_free(result) }

        if let errorPointer = result.error {
            throw BraveContentBlockerError.conversionFailed(String(cString: errorPointer))
        }
        guard let jsonPointer = result.json else {
            throw BraveContentBlockerError.conversionFailed("No rule JSON was returned")
        }

        var json = String(cString: jsonPointer)
        var generatedRuleCount = Int(result.rule_count)
        if request.mode == .standard, request.kind == .network {
            json = try standardRules(from: json, named: request.identifier)
            generatedRuleCount = try ruleCount(in: json, named: request.identifier)
        }
        guard generatedRuleCount > 0 else { return nil }
        return BraveEncodedRuleList(
            identifier: request.identifier,
            json: json,
            ruleCount: generatedRuleCount,
            convertedFilterCount: Int(result.converted_filter_count),
            wasTruncated: result.was_truncated != 0
        )
    }

    /// Brave's Standard mode exempts first-party subresources. Aggressive and
    /// general lists keep the converter output unchanged.
    private static func standardRules(from json: String, named name: String) throws -> String {
        guard var rules = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]] else {
            throw BraveContentBlockerError.invalidRuleJSON(name)
        }
        if rules.count >= maximumRuleCount {
            rules = Array(rules.prefix(maximumRuleCount - 1))
        }
        rules.append([
            "action": ["type": "ignore-previous-rules"],
            "trigger": ["url-filter": ".*", "load-type": ["first-party"]]
        ])
        guard JSONSerialization.isValidJSONObject(rules) else {
            throw BraveContentBlockerError.invalidRuleJSON(name)
        }
        let data = try JSONSerialization.data(withJSONObject: rules, options: [.sortedKeys])
        guard let result = String(data: data, encoding: .utf8) else {
            throw BraveContentBlockerError.invalidRuleJSON(name)
        }
        return result
    }

    private static func ruleCount(in json: String, named name: String) throws -> Int {
        guard let rules = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [Any] else {
            throw BraveContentBlockerError.invalidRuleJSON(name)
        }
        return rules.count
    }

    private static func settingsFingerprint(_ settings: PrivacySettings) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in try encoder.encode(settings) {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return String(hash, radix: 16)
    }
}
