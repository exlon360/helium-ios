import Foundation
import Testing
@testable import HeliumCore
#if canImport(WebKit)
@preconcurrency import WebKit
#endif

@Suite("Privacy settings and content blocker rules")
struct PrivacyTests {
    @Test func privacySettingsRoundTripPreservesRicherModes() throws {
        let original = PrivacySettings(
            shieldLevel: .aggressive,
            blockFingerprinting: true,
            blockScripts: true,
            sendGlobalPrivacyControl: false,
            sendDoNotTrack: true,
            adsBlocking: .aggressive,
            trackersBlocking: .off,
            cookieBlocking: .all,
            httpsUpgrade: .strict,
            blockCookieNotices: false,
            blockSocialWidgets: true,
            blockRemoteFonts: true,
            blockMedia: true,
            blockPopups: false
        )
        let decoded = try JSONDecoder().decode(PrivacySettings.self, from: JSONEncoder().encode(original))
        #expect(decoded == original)
    }

    @Test func legacyBooleanSchemaMigratesToStandardModes() throws {
        let data = Data(#"{"blockAds":true,"blockTrackers":false,"blockThirdPartyCookies":true,"upgradeConnections":false}"#.utf8)
        let settings = try JSONDecoder().decode(PrivacySettings.self, from: data)
        #expect(settings.adsBlocking == .standard)
        #expect(settings.trackersBlocking == .off)
        #expect(settings.cookieBlocking == .thirdParty)
        #expect(settings.httpsUpgrade == .off)
    }

    @Test func legacyWritablePropertiesRemainCompatible() {
        var settings = PrivacySettings(adsBlocking: .aggressive, trackersBlocking: .aggressive)
        settings.blockAds = true
        #expect(settings.adsBlocking == .aggressive)
        settings.blockTrackers = false
        #expect(settings.trackersBlocking == .off)
        settings.blockThirdPartyCookies = false
        #expect(settings.cookieBlocking == .allow)
    }

    @Test func missingSettingsUsePrivacyPreservingDefaults() throws {
        let settings = try JSONDecoder().decode(PrivacySettings.self, from: Data("{}".utf8))
        #expect(settings == PrivacySettings())
    }

    @Test func siteOverridesInheritAndCanBeReset() {
        let global = PrivacySettings(adsBlocking: .aggressive, httpsUpgrade: .strict)
        var override = SitePrivacyOverride(cookieBlocking: .all, blockScripts: true)
        var resolved = override.applying(to: global)
        #expect(resolved.adsBlocking == .aggressive)
        #expect(resolved.httpsUpgrade == .strict)
        #expect(resolved.cookieBlocking == .all)
        #expect(resolved.blockScripts)
        override.cookieBlocking = nil
        override.blockScripts = nil
        resolved = override.applying(to: global)
        #expect(resolved.cookieBlocking == global.cookieBlocking)
        #expect(override.isEmpty)
    }

    @Test func shieldOffDisablesEveryApplicableProtection() throws {
        let settings = PrivacySettings(
            shieldLevel: .off,
            blockScripts: true,
            adsBlocking: .aggressive,
            trackersBlocking: .aggressive,
            cookieBlocking: .all,
            httpsUpgrade: .strict,
            blockSocialWidgets: true,
            blockRemoteFonts: true,
            blockMedia: true
        )
        #expect(settings.effective.adsBlocking == .off)
        #expect(settings.effective.cookieBlocking == .allow)
        #expect(settings.effective.httpsUpgrade == .off)
        #expect(!settings.effective.blockScripts)
        #expect(try decodedRules(settings: settings).isEmpty)
    }

    @Test func bundledCoverageIsSubstantial() throws {
        let rules = try decodedRules(settings: PrivacySettings(shieldLevel: .aggressive))
        #expect(rules.count > 7_500)
        #expect(ContentBlockerRuleGenerator.estimatedBlockingDomains(settings: PrivacySettings()).count > 7_500)
    }

    @Test func aggressiveNetworkModesBroadenBeyondThirdParty() throws {
        let standard = try decodedRules(settings: minimal(ads: .standard, trackers: .standard))
        let aggressive = try decodedRules(settings: minimal(ads: .aggressive, trackers: .aggressive))
        #expect(standard.contains { trigger($0)["load-type"] as? [String] == ["third-party"] })
        #expect(aggressive.filter { action($0) == "block" }.contains { trigger($0)["load-type"] == nil })
    }

    @Test func cookieModesProduceDistinctPolicies() throws {
        let allowed = try decodedRules(settings: minimal(cookies: .allow))
        let thirdParty = try decodedRules(settings: minimal(cookies: .thirdParty))
        let all = try decodedRules(settings: minimal(cookies: .all))
        #expect(!allowed.contains { action($0) == "block-cookies" })
        #expect(thirdParty.contains { action($0) == "block-cookies" && trigger($0)["load-type"] as? [String] == ["third-party"] })
        #expect(all.contains { action($0) == "block-cookies" && trigger($0)["load-type"] == nil })
    }

    @Test func braveSupplementContainsOnlyNativeControls() throws {
        let settings = PrivacySettings(
            blockScripts: true,
            adsBlocking: .aggressive,
            trackersBlocking: .aggressive,
            cookieBlocking: .thirdParty,
            blockCookieNotices: true,
            blockSocialWidgets: false,
            blockRemoteFonts: true,
            blockMedia: true,
            blockPopups: true
        )
        let json = try ContentBlockerRuleGenerator.makeSupplementalJSON(settings: settings)
        let rules = try #require(
            JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]]
        )
        #expect(rules.count < 100)
        #expect(rules.contains { action($0) == "block-cookies" })
        let resourceTypes = rules.compactMap { trigger($0)["resource-type"] as? [String] }.flatMap { $0 }
        #expect(resourceTypes.contains("font"))
        #expect(resourceTypes.contains("media"))
        #expect(resourceTypes.contains("popup"))
        #expect(resourceTypes.contains("script"))
        #expect(!json.contains("doubleclick"))
    }

    @Test func separateResourceAndAnnoyanceOptionsAreIndependent() throws {
        var settings = minimal()
        let securityBaseline = try decodedRules(settings: settings)
        #expect(!securityBaseline.contains { action($0) == "css-display-none" })
        settings.blockCookieNotices = true
        let notices = try decodedRules(settings: settings)
        #expect(notices.count == securityBaseline.count + 1)
        #expect(notices.contains { action($0) == "css-display-none" })
        settings.blockCookieNotices = false
        settings.blockRemoteFonts = true
        settings.blockMedia = true
        settings.blockPopups = true
        settings.blockScripts = true
        let rules = try decodedRules(settings: settings)
        let resourceTypes = rules.compactMap { trigger($0)["resource-type"] as? [String] }.flatMap { $0 }
        #expect(resourceTypes.contains("font"))
        #expect(resourceTypes.contains("media"))
        #expect(resourceTypes.contains("popup"))
        #expect(resourceTypes.contains("script"))
    }

    @Test func exceptionsAreNormalizedDeduplicatedAndPlacedLast() throws {
        let rules = try decodedRules(
            settings: PrivacySettings(),
            exceptions: ["Example.com", "https://www.example.com/a", " bad value ", ""]
        )
        let last = try #require(rules.last)
        #expect(action(last) == "ignore-previous-rules")
        #expect(trigger(last)["if-domain"] as? [String] == ["example.com", "*.example.com"])
    }

    @Test func factoryAndGeneratorAgree() throws {
        let preferences = BrowserPreferences(privacy: PrivacySettings(blockScripts: true))
        #expect(try ContentBlockerRuleFactory.makeJSON(preferences: preferences)
            == ContentBlockerRuleGenerator.makeJSON(preferences: preferences))
    }

#if canImport(WebKit)
    @Test @MainActor func generatedRulesCompileInWebKit() async throws {
        let identifier = "helium-core-tests-\(UUID().uuidString)"
        let json = try ContentBlockerRuleGenerator.makeJSON(
            settings: PrivacySettings(
                shieldLevel: .aggressive,
                blockScripts: true,
                adsBlocking: .aggressive,
                trackersBlocking: .aggressive,
                cookieBlocking: .all,
                blockSocialWidgets: true,
                blockRemoteFonts: true,
                blockMedia: true
            ),
            exceptions: ["example.com"]
        )
        try await withCheckedThrowingContinuation { continuation in
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: identifier,
                encodedContentRuleList: json
            ) { _, error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume() }
            }
        } as Void
        try await withCheckedThrowingContinuation { continuation in
            WKContentRuleListStore.default().removeContentRuleList(forIdentifier: identifier) { error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume() }
            }
        } as Void
    }
#endif

    private func minimal(
        ads: AdsBlockingMode = .off,
        trackers: TrackerBlockingMode = .off,
        cookies: CookieBlockingMode = .allow
    ) -> PrivacySettings {
        PrivacySettings(
            blockFingerprinting: false,
            blockScripts: false,
            sendGlobalPrivacyControl: false,
            sendDoNotTrack: false,
            adsBlocking: ads,
            trackersBlocking: trackers,
            cookieBlocking: cookies,
            httpsUpgrade: .off,
            blockCookieNotices: false,
            blockSocialWidgets: false,
            blockRemoteFonts: false,
            blockMedia: false,
            blockPopups: false
        )
    }

    private func decodedRules(
        settings: PrivacySettings,
        exceptions: [String] = []
    ) throws -> [[String: Any]] {
        let json = try ContentBlockerRuleGenerator.makeJSON(settings: settings, exceptions: exceptions)
        return try #require(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]])
    }

    private func action(_ rule: [String: Any]) -> String? {
        (rule["action"] as? [String: Any])?["type"] as? String
    }

    private func trigger(_ rule: [String: Any]) -> [String: Any] {
        rule["trigger"] as? [String: Any] ?? [:]
    }
}
