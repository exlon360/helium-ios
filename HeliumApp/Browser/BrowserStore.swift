import Combine
import Foundation
import HeliumCore
import UIKit
import WebKit

struct BrowserDownloadRecord: Codable, Identifiable, Equatable {
    let id: UUID
    let filename: String
    let sourceURL: URL?
    let completedAt: Date
    let byteCount: Int64?
}

struct BrowserDownloadResult {
    let fileURL: URL
    let sourceURL: URL?
    let completedAt: Date
    let isPrivate: Bool
    let isManaged: Bool
    let sceneSessionIdentifier: String?
    let securityScopedDirectory: URL?
}

@MainActor
enum BrowserDownloadStorage {
    private static var reservedPaths: Set<String> = []

    static var downloadsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Downloads", isDirectory: true)
    }

    static func reserveDestination(suggestedFilename: String) throws -> URL {
        try reserveDestination(in: downloadsDirectory, suggestedFilename: suggestedFilename)
    }

    static func reserveDestination(in directory: URL, suggestedFilename: String) throws -> URL {
        if directory.standardizedFileURL == downloadsDirectory.standardizedFileURL {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
            )
        } else {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                throw CocoaError(.fileNoSuchFile)
            }
        }

        let safeFilename = sanitizedFilename(suggestedFilename)
        let pathExtension = (safeFilename as NSString).pathExtension
        let stem = (safeFilename as NSString).deletingPathExtension
        var candidate = directory.appendingPathComponent(safeFilename, isDirectory: false)
        var suffix = 1
        while isUnavailable(candidate) {
            let numberedName = pathExtension.isEmpty
                ? "\(stem) (\(suffix))"
                : "\(stem) (\(suffix)).\(pathExtension)"
            candidate = directory.appendingPathComponent(numberedName, isDirectory: false)
            suffix += 1
        }
        reservedPaths.insert(reservationKey(for: candidate))
        return candidate
    }

    static func releaseReservation(for url: URL) {
        reservedPaths.remove(reservationKey(for: url))
    }

    static func fileURL(forFilename filename: String) -> URL? {
        guard isSafeStoredFilename(filename) else { return nil }
        return downloadsDirectory.appendingPathComponent(filename, isDirectory: false)
    }

    static func isManagedDestination(_ url: URL) -> Bool {
        url.deletingLastPathComponent().standardizedFileURL
            == downloadsDirectory.standardizedFileURL
    }

    static func isSafeStoredFilename(_ filename: String) -> Bool {
        guard !filename.isEmpty,
              filename != ".",
              filename != "..",
              (filename as NSString).lastPathComponent == filename else { return false }
        return !filename.unicodeScalars.contains { scalar in
            CharacterSet.controlCharacters.contains(scalar) || scalar == "/" || scalar == "\\"
        }
    }

    private static func sanitizedFilename(_ suggestedFilename: String) -> String {
        let leaf = (suggestedFilename as NSString).lastPathComponent
        let replacedScalars = leaf.unicodeScalars.map { scalar -> Character in
            if CharacterSet.controlCharacters.contains(scalar)
                || scalar == "/"
                || scalar == "\\"
                || scalar == ":" {
                return "_"
            }
            return Character(String(scalar))
        }
        var sanitized = String(replacedScalars)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
        if sanitized.isEmpty { sanitized = "download" }

        let pathExtension = (sanitized as NSString).pathExtension
        var stem = (sanitized as NSString).deletingPathExtension
        if stem.isEmpty { stem = "download" }
        stem = utf8Prefix(stem, maxBytes: 180)
        let safeExtension = utf8Prefix(pathExtension, maxBytes: 40)
        return safeExtension.isEmpty ? stem : "\(stem).\(safeExtension)"
    }

    private static func utf8Prefix(_ string: String, maxBytes: Int) -> String {
        var result = ""
        var byteCount = 0
        for character in string {
            let characterBytes = String(character).utf8.count
            guard byteCount + characterBytes <= maxBytes else { break }
            result.append(character)
            byteCount += characterBytes
        }
        return result
    }

    private static func isUnavailable(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
            || reservedPaths.contains(reservationKey(for: url))
    }

    private static func reservationKey(for url: URL) -> String {
        url.standardizedFileURL.path.lowercased()
    }
}

struct BrowserTabGroup: Codable, Identifiable, Equatable {
    struct Item: Codable, Equatable {
        let title: String
        let url: URL?
    }

    let id: UUID
    var title: String
    let tabs: [Item]
}

/// Shared, app-lifetime browser data. Every iPad window keeps its own tabs and
/// session, while preferences and library collections mutate one canonical
/// main-actor value so separate scenes cannot overwrite each other's changes.
@MainActor
final class BrowserSharedData: ObservableObject {
    enum Change {
        case preferences(old: BrowserPreferences, new: BrowserPreferences)
        case sitePrivacyOverrides
        case library
    }

    let changes = PassthroughSubject<Change, Never>()

    @Published var preferences: BrowserPreferences {
        didSet {
            guard oldValue != preferences else { return }
            persist(preferences, key: Keys.preferences)
            changes.send(.preferences(old: oldValue, new: preferences))
        }
    }

    @Published var bookmarks: [Bookmark] {
        didSet {
            guard oldValue != bookmarks else { return }
            persist(bookmarks, key: Keys.bookmarks)
            changes.send(.library)
        }
    }

    @Published var history: [HistoryEntry] {
        didSet {
            guard oldValue != history else { return }
            persist(history, key: Keys.history)
            changes.send(.library)
        }
    }

    @Published var tabGroups: [BrowserTabGroup] {
        didSet {
            guard oldValue != tabGroups else { return }
            persist(tabGroups, key: Keys.tabGroups)
            changes.send(.library)
        }
    }

    @Published var downloads: [BrowserDownloadRecord] {
        didSet {
            guard oldValue != downloads else { return }
            persist(downloads, key: Keys.downloads)
            changes.send(.library)
        }
    }

    @Published var sitePrivacyOverrides: [String: SitePrivacyOverride] {
        didSet {
            guard oldValue != sitePrivacyOverrides else { return }
            persist(sitePrivacyOverrides, key: Keys.sitePrivacyOverrides)
            let disabledHosts = sitePrivacyOverrides.compactMap {
                $0.value.shieldLevel == .off ? $0.key : nil
            }
            persist(disabledHosts.sorted(), key: Keys.shieldExceptions)
            changes.send(.sitePrivacyOverrides)
        }
    }

    /// WKDownload's delegate is weak. Retain a closed tab at app scope until
    /// its last download completes so closing a scene or tab cannot orphan it.
    private var activeDownloadOwners: [UUID: BrowserTab] = [:]

    init() {
        preferences = Self.read(BrowserPreferences.self, key: Keys.preferences) ?? BrowserPreferences()
        bookmarks = Self.read([Bookmark].self, key: Keys.bookmarks) ?? []
        history = Self.read([HistoryEntry].self, key: Keys.history) ?? []
        tabGroups = Self.read([BrowserTabGroup].self, key: Keys.tabGroups) ?? []
        downloads = Self.read([BrowserDownloadRecord].self, key: Keys.downloads) ?? []

        let legacyExceptions = Set(Self.read([String].self, key: Keys.shieldExceptions) ?? [])
        var overrides = Self.read([String: SitePrivacyOverride].self, key: Keys.sitePrivacyOverrides) ?? [:]
        for host in legacyExceptions where overrides[host] == nil {
            overrides[host] = SitePrivacyOverride(shieldLevel: .off)
        }
        sitePrivacyOverrides = overrides
    }

    func retain(_ tab: BrowserTab, whileDownloading isActive: Bool) {
        if isActive {
            activeDownloadOwners[tab.id] = tab
        } else {
            activeDownloadOwners.removeValue(forKey: tab.id)
        }
    }

    @discardableResult
    func recordCompletedDownload(_ result: BrowserDownloadResult) -> Bool {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: result.fileURL.path) else { return false }
        try? fileManager.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: result.fileURL.path
        )

        if !result.isPrivate, result.isManaged {
            let attributes = try? fileManager.attributesOfItem(atPath: result.fileURL.path)
            let byteCount = (attributes?[.size] as? NSNumber)?.int64Value
            let record = BrowserDownloadRecord(
                id: UUID(),
                filename: result.fileURL.lastPathComponent,
                sourceURL: result.sourceURL,
                completedAt: result.completedAt,
                byteCount: byteCount
            )
            downloads.removeAll { $0.filename.caseInsensitiveCompare(record.filename) == .orderedSame }
            downloads.insert(record, at: 0)
        }
        return true
    }

    private func persist<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    private static func read<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private enum Keys {
        static let preferences = "browser.preferences.v1"
        static let bookmarks = "browser.bookmarks.v1"
        static let history = "browser.history.v1"
        static let tabGroups = "browser.tabGroups.v1"
        static let downloads = "browser.downloads.v1"
        static let shieldExceptions = "browser.shieldExceptions.v1"
        static let sitePrivacyOverrides = "browser.sitePrivacyOverrides.v2"
    }
}

@MainActor
final class BrowserStore: ObservableObject {
    @Published private(set) var tabs: [BrowserTab] = []
    @Published var selectedTabID: UUID?
    @Published var splitTabID: UUID?
    var preferences: BrowserPreferences {
        get { sharedData.preferences }
        set { sharedData.preferences = newValue }
    }
    private(set) var bookmarks: [Bookmark] {
        get { sharedData.bookmarks }
        set { sharedData.bookmarks = newValue }
    }
    private(set) var history: [HistoryEntry] {
        get { sharedData.history }
        set { sharedData.history = newValue }
    }
    private(set) var tabGroups: [BrowserTabGroup] {
        get { sharedData.tabGroups }
        set { sharedData.tabGroups = newValue }
    }
    private(set) var downloads: [BrowserDownloadRecord] {
        get { sharedData.downloads }
        set { sharedData.downloads = newValue }
    }
    private(set) var sitePrivacyOverrides: [String: SitePrivacyOverride] {
        get { sharedData.sitePrivacyOverrides }
        set { sharedData.sitePrivacyOverrides = newValue }
    }
    @Published private(set) var privacyError: String?

    private let sharedData: BrowserSharedData
    private var sharedDataSubscriptions: Set<AnyCancellable> = []
    private var privacyUpdateTask: Task<Void, Never>?
    private var currentRuleLists: [WKContentRuleList] = []
    private var compiledRuleLists: [PrivacySettings: [WKContentRuleList]] = [:]
    /// BrowserStore is main-actor isolated, so this cache is safely shared by
    /// every iPad scene instead of recompiling the same identifiers per window.
    private static var sharedCompiledBraveRuleLists: [String: WKContentRuleList] = [:]
    private var privateSitePrivacyOverrides: [String: SitePrivacyOverride] = [:]
    private var isCompilingPrivacy = true
    private let sessionKey: String
    private let defaultsToPrivateTabs: Bool
    private let downloadPresenter = DownloadCompletionPresenter()

    var selectedTab: BrowserTab? {
        guard let selectedTabID else { return tabs.first }
        return tabs.first { $0.id == selectedTabID } ?? tabs.first
    }

    var splitTab: BrowserTab? {
        guard let splitTabID else { return nil }
        return tabs.first { $0.id == splitTabID }
    }

    init(
        sharedData: BrowserSharedData = BrowserSharedData(),
        sessionID: String = "primary",
        startsPrivate: Bool = false
    ) {
        self.sharedData = sharedData
        sessionKey = "\(Keys.session).\(sessionID)"
        defaultsToPrivateTabs = startsPrivate

        let shouldRestoreSession = !startsPrivate && UserDefaults.standard.string(forKey: "helium.startup.behavior") == "Continue where you left off"
        let session = shouldRestoreSession ? (Self.read([SavedTab].self, key: sessionKey) ?? []) : []
        let restored = session.prefix(20).map {
            makeTab(url: $0.url, title: $0.title, isPrivate: false)
        }
        tabs = startsPrivate ? [makeTab(isPrivate: true)] : (restored.isEmpty ? [makeTab()] : restored)
        selectedTabID = tabs.first?.id

        sharedData.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &sharedDataSubscriptions)
        sharedData.changes
            .sink { [weak self] change in
                guard let self else { return }
                switch change {
                case .preferences(let old, let new):
                    if old.privacy != new.privacy {
                        self.schedulePrivacyUpdate(reload: self.tabs)
                    }
                case .sitePrivacyOverrides:
                    self.schedulePrivacyUpdate(reload: self.tabs)
                case .library:
                    break
                }
            }
            .store(in: &sharedDataSubscriptions)

        refreshDownloads()
        schedulePrivacyUpdate()
    }

    deinit {
        privacyUpdateTask?.cancel()
    }

    @discardableResult
    func newTab(isPrivate: Bool? = nil, select: Bool = true, url: URL? = nil) -> BrowserTab {
        let tab = makeTab(url: url, isPrivate: isPrivate ?? defaultsToPrivateTabs)
        let opensNextToActive = UserDefaults.standard.object(forKey: "helium.browser.openTabsNextToActive") as? Bool ?? false
        if opensNextToActive,
           let selectedTabID,
           let selectedIndex = tabs.firstIndex(where: { $0.id == selectedTabID }) {
            tabs.insert(tab, at: min(selectedIndex + 1, tabs.endIndex))
        } else {
            tabs.append(tab)
        }
        if select { selectedTabID = tab.id }
        persistSession()
        if currentRuleLists.isEmpty { schedulePrivacyUpdate() }
        return tab
    }

    /// Replaces the active session with Helium's fresh-start state. This is
    /// intentionally stronger than `newTab()`: onboarding's default preset
    /// must not reveal tabs restored before the user selected that preset.
    func resetToFreshNewTab() {
        let tab = makeTab(isPrivate: defaultsToPrivateTabs)
        tabs = [tab]
        selectedTabID = tab.id
        splitTabID = nil
        persistSession()
    }

    func select(_ tab: BrowserTab) {
        guard tabs.contains(where: { $0.id == tab.id }) else { return }
        if splitTabID == tab.id {
            let previousPrimaryID = selectedTabID
            selectedTabID = tab.id
            splitTabID = previousPrimaryID.flatMap { previousID in
                tabs.contains(where: { $0.id == previousID }) && previousID != tab.id
                    ? previousID
                    : nil
            }
            return
        }
        selectedTabID = tab.id
        normalizeSplitState()
    }

    func close(_ tab: BrowserTab) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        let wasSelected = selectedTabID == tab.id
        let wasSplit = splitTabID == tab.id
        let previousSplitID = splitTabID
        tabs.remove(at: index)

        if tabs.isEmpty {
            let replacement = makeTab(isPrivate: defaultsToPrivateTabs)
            tabs = [replacement]
            selectedTabID = replacement.id
            splitTabID = nil
        } else if wasSelected {
            if let previousSplitID,
               let promoted = tabs.first(where: { $0.id == previousSplitID }) {
                selectedTabID = promoted.id
                splitTabID = nil
            } else {
                selectedTabID = tabs[min(index, tabs.count - 1)].id
            }
        } else if wasSplit {
            splitTabID = nil
        }
        normalizeSplitState()
        persistSession()
    }

    func navigate(_ input: String, in tab: BrowserTab) {
        let resolver = BrowserAddressResolver(searchEngine: preferences.searchEngine)
        guard let url = resolver.resolve(input) else { return }
        tab.load(url)
    }

    func toggleSplitView() {
        if splitTabID != nil {
            splitTabID = nil
            return
        }
        if let alternative = tabs.first(where: { $0.id != selectedTabID }) {
            splitTabID = alternative.id
        } else {
            splitTabID = newTab(select: false).id
        }
    }

    func openInSplitView(_ tab: BrowserTab) {
        if tab.id == selectedTabID {
            splitTabID = newTab(select: false).id
        } else {
            splitTabID = tab.id
        }
        normalizeSplitState()
    }

    func shieldsAreEnabled(for url: URL?) -> Bool {
        effectivePrivacy(for: url, isPrivate: false).shieldLevel != .off
    }

    func shieldsAreEnabled(for tab: BrowserTab) -> Bool {
        effectivePrivacy(for: tab.url, isPrivate: tab.isPrivate).shieldLevel != .off
    }

    func toggleShields(for tab: BrowserTab) {
        let enabled = shieldsAreEnabled(for: tab)
        updateSitePrivacy(for: tab) { override in
            if enabled {
                override.shieldLevel = .off
            } else {
                let globalLevel = preferences.privacy.shieldLevel
                override.shieldLevel = globalLevel == .off ? .standard : globalLevel
            }
        }
    }

    func sitePrivacyOverride(for tab: BrowserTab) -> SitePrivacyOverride? {
        guard let host = normalizedHost(tab.url?.host) else { return nil }
        let source = tab.isPrivate ? privateSitePrivacyOverrides : sitePrivacyOverrides
        return source[host]
    }

    func hasSitePrivacyOverride(for tab: BrowserTab) -> Bool {
        sitePrivacyOverride(for: tab) != nil
    }

    func effectivePrivacy(for tab: BrowserTab) -> PrivacySettings {
        effectivePrivacy(for: tab.url, isPrivate: tab.isPrivate)
    }

    func updateSitePrivacy(
        for tab: BrowserTab,
        _ update: (inout SitePrivacyOverride) -> Void
    ) {
        guard let host = normalizedHost(tab.url?.host) else { return }
        let source = tab.isPrivate ? privateSitePrivacyOverrides : sitePrivacyOverrides
        var override = source[host] ?? SitePrivacyOverride()
        update(&override)
        if tab.isPrivate {
            if override.isEmpty { privateSitePrivacyOverrides.removeValue(forKey: host) }
            else { privateSitePrivacyOverrides[host] = override }
            objectWillChange.send()
            tab.webView.stopLoading()
            schedulePrivacyUpdate(reload: [tab])
        } else {
            if override.isEmpty { sitePrivacyOverrides.removeValue(forKey: host) }
            else { sitePrivacyOverrides[host] = override }
        }
    }

    func resetSitePrivacy(for tab: BrowserTab) {
        guard let host = normalizedHost(tab.url?.host) else { return }
        if tab.isPrivate {
            privateSitePrivacyOverrides.removeValue(forKey: host)
            objectWillChange.send()
            schedulePrivacyUpdate(reload: [tab])
        } else {
            sitePrivacyOverrides.removeValue(forKey: host)
        }
    }

    func refreshPrivacy() {
        schedulePrivacyUpdate(reload: [selectedTab].compactMap { $0 })
    }

    func isBookmarked(_ url: URL) -> Bool {
        bookmarks.contains { normalizedURL($0.url) == normalizedURL(url) }
    }

    func toggleBookmark(for tab: BrowserTab) {
        guard let url = tab.url else { return }
        if let index = bookmarks.firstIndex(where: { normalizedURL($0.url) == normalizedURL(url) }) {
            bookmarks.remove(at: index)
        } else {
            bookmarks.insert(Bookmark(title: tab.title, url: url), at: 0)
        }
    }

    func deleteBookmarks(at offsets: IndexSet) {
        for offset in offsets.sorted(by: >) where bookmarks.indices.contains(offset) {
            bookmarks.remove(at: offset)
        }
    }

    func deleteHistory(at offsets: IndexSet) {
        for offset in offsets.sorted(by: >) where history.indices.contains(offset) {
            history.remove(at: offset)
        }
    }

    func downloadURL(for record: BrowserDownloadRecord) -> URL? {
        guard let url = BrowserDownloadStorage.fileURL(forFilename: record.filename),
              FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    func deleteDownload(_ record: BrowserDownloadRecord) {
        if let url = BrowserDownloadStorage.fileURL(forFilename: record.filename) {
            try? FileManager.default.removeItem(at: url)
        }
        downloads.removeAll { $0.id == record.id }
    }

    func refreshDownloads() {
        let available = downloads
            .filter { record in
                guard let url = BrowserDownloadStorage.fileURL(forFilename: record.filename) else { return false }
                return FileManager.default.fileExists(atPath: url.path)
            }
            .sorted { $0.completedAt > $1.completedAt }
        if available != downloads {
            downloads = available
        }
    }

    func saveCurrentTabsAsGroup() {
        let items = tabs
            .filter { !$0.isPrivate }
            .map { BrowserTabGroup.Item(title: $0.title, url: $0.url) }
        guard !items.isEmpty else { return }
        let title = tabGroups.isEmpty ? "Tab group" : "Tab group \(tabGroups.count + 1)"
        tabGroups.append(BrowserTabGroup(id: UUID(), title: title, tabs: items))
    }

    func openTabGroup(_ group: BrowserTabGroup) {
        guard !group.tabs.isEmpty else { return }
        let opened = group.tabs.map {
            makeTab(url: $0.url, title: $0.title, isPrivate: defaultsToPrivateTabs)
        }
        tabs.append(contentsOf: opened)
        selectedTabID = opened.first?.id
        persistSession()
    }

    func clearHistory() {
        history.removeAll()
    }

    func clearWebsiteData() async {
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        await withCheckedContinuation { continuation in
            store.removeData(ofTypes: types, modifiedSince: .distantPast) {
                continuation.resume()
            }
        }
    }

    private func makeTab(
        url: URL? = nil,
        title: String = "New Tab",
        isPrivate: Bool = false
    ) -> BrowserTab {
        let tab = BrowserTab(url: url, title: title, isPrivate: isPrivate)
        tab.onNavigation = { [weak self] tab, url, title in
            self?.recordNavigation(tab: tab, url: url, title: title)
        }
        tab.onOpenWindow = { [weak self, weak tab] url in
            self?.newTab(isPrivate: tab?.isPrivate, url: url)
        }
        tab.onDownloadFinished = { [weak self, weak sharedData] result in
            guard sharedData?.recordCompletedDownload(result) == true else {
                result.securityScopedDirectory?.stopAccessingSecurityScopedResource()
                return
            }
            guard let self else {
                result.securityScopedDirectory?.stopAccessingSecurityScopedResource()
                return
            }
            self.presentFinishedDownload(result)
        }
        tab.onDownloadActivityChanged = { [weak sharedData] tab, isActive in
            sharedData?.retain(tab, whileDownloading: isActive)
        }
        configure(tab)
        return tab
    }

    private func presentFinishedDownload(_ result: BrowserDownloadResult) {
        let showsWhenFinished = UserDefaults.standard.object(forKey: "helium.downloads.showWhenFinished") as? Bool ?? true
        if showsWhenFinished {
            downloadPresenter.presentCompletion(
                for: result.fileURL,
                sceneSessionIdentifier: result.sceneSessionIdentifier,
                securityScopedDirectory: result.securityScopedDirectory
            )
        } else {
            result.securityScopedDirectory?.stopAccessingSecurityScopedResource()
        }
    }

    private func recordNavigation(tab: BrowserTab, url: URL, title: String) {
        persistSession()
        guard !tab.isPrivate, ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return }

        if let index = history.firstIndex(where: { normalizedURL($0.url) == normalizedURL(url) }) {
            history[index].recordVisit(title: title)
            let entry = history.remove(at: index)
            history.insert(entry, at: 0)
        } else {
            history.insert(HistoryEntry(title: title, url: url), at: 0)
            if history.count > 1_000 { history.removeLast(history.count - 1_000) }
        }
    }

    private func schedulePrivacyUpdate(reload tabsToReload: [BrowserTab] = []) {
        let reloadIDs = Set(tabsToReload.map(\.id))
        privacyUpdateTask?.cancel()
        isCompilingPrivacy = true
        for tab in tabs { configure(tab) }
        let globalDefaults = preferences.privacy
        let global = globalDefaults.effective
        var profiles = Set<PrivacySettings>()
        if global.shieldLevel != .off {
            profiles.insert(global)
        }
        profiles.formUnion(sitePrivacyOverrides.keys.map {
            effectivePrivacy(forHost: $0, isPrivate: false)
        }.filter { $0.shieldLevel != .off })
        profiles.formUnion(privateSitePrivacyOverrides.keys.map {
            effectivePrivacy(forHost: $0, isPrivate: true)
        }.filter { $0.shieldLevel != .off })
        let profileSnapshot = Array(profiles)
        let compiledSnapshot = Self.sharedCompiledBraveRuleLists
        privacyUpdateTask = Task { [weak self] in
            do {
                let generationTask = Task.detached(priority: .userInitiated) {
                    var encodedCache: [String: BraveEncodedRuleList] = [:]
                    return try profileSnapshot.map { profile in
                        try Task.checkCancellation()
                        return try BraveContentBlocker.makeProfile(
                            settings: profile,
                            cache: &encodedCache
                        )
                    }
                }
                let encodedProfiles = try await withTaskCancellationHandler {
                    try await generationTask.value
                } onCancel: {
                    generationTask.cancel()
                }
                var newlyCompiledRuleLists: [String: WKContentRuleList] = [:]
                var newlyCompiledProfiles: [PrivacySettings: [WKContentRuleList]] = [:]
                for encodedProfile in encodedProfiles {
                    try Task.checkCancellation()
                    var profileLists: [WKContentRuleList] = []
                    for encodedRuleList in encodedProfile.ruleLists {
                        try Task.checkCancellation()
                        if let existing = newlyCompiledRuleLists[encodedRuleList.identifier]
                            ?? compiledSnapshot[encodedRuleList.identifier] {
                            profileLists.append(existing)
                            continue
                        }
                        if let persisted = try await WKContentRuleListStore.default()
                            .contentRuleList(forIdentifier: encodedRuleList.identifier) {
                            newlyCompiledRuleLists[encodedRuleList.identifier] = persisted
                            profileLists.append(persisted)
                            continue
                        }
                        guard let list = try await WKContentRuleListStore.default().compileContentRuleList(
                            forIdentifier: encodedRuleList.identifier,
                            encodedContentRuleList: encodedRuleList.json
                        ) else {
                            throw BraveContentBlockerError.compilationFailed(encodedRuleList.identifier)
                        }
                        newlyCompiledRuleLists[encodedRuleList.identifier] = list
                        profileLists.append(list)
                    }
                    newlyCompiledProfiles[encodedProfile.settings] = profileLists
                }
                guard !Task.isCancelled, let self else { return }
                // Commit only after every profile compiled. A partial failure
                // therefore cannot replace a coherent last-known-good set.
                Self.sharedCompiledBraveRuleLists.merge(newlyCompiledRuleLists) { _, new in new }
                self.compiledRuleLists.merge(newlyCompiledProfiles) { _, new in new }
                if global.shieldLevel == .off {
                    self.currentRuleLists = []
                } else {
                    self.currentRuleLists = newlyCompiledProfiles[global]
                        ?? self.compiledRuleLists[global]
                        ?? self.currentRuleLists
                }
                self.isCompilingPrivacy = false
                self.privacyError = nil
                for tab in self.tabs { self.configure(tab) }
                for tab in self.tabs where reloadIDs.contains(tab.id) && tab.webView.url != nil {
                    tab.webView.reload()
                }
            } catch is CancellationError {
                return
            } catch {
                guard let self else { return }
                self.isCompilingPrivacy = false
                self.privacyError = error.localizedDescription
                // Deliberately retain and reapply the last-known-good lists.
                for tab in self.tabs { self.configure(tab) }
                for tab in self.tabs where reloadIDs.contains(tab.id) && tab.webView.url != nil {
                    tab.webView.reload()
                }
            }
        }
    }

    private func configure(_ tab: BrowserTab) {
        tab.configurePrivacy { [weak self, weak tab] url in
            guard let self, let tab else {
                return BrowserPrivacyConfiguration(
                    ruleLists: [],
                    settings: PrivacySettings(shieldLevel: .off),
                    ruleState: .unavailable
                )
            }
            return self.privacyConfiguration(for: url, isPrivate: tab.isPrivate)
        }
    }

    private func persistSession() {
        let saved = tabs.compactMap { tab -> SavedTab? in
            guard !tab.isPrivate else { return nil }
            return SavedTab(title: tab.title, url: tab.url)
        }
        persist(saved, key: sessionKey)
    }

    private func normalizeSplitState() {
        if selectedTabID == nil || !tabs.contains(where: { $0.id == selectedTabID }) {
            selectedTabID = tabs.first?.id
        }
        guard let splitTabID else { return }
        if splitTabID == selectedTabID || !tabs.contains(where: { $0.id == splitTabID }) {
            self.splitTabID = nil
        }
    }

    private func normalizedURL(_ url: URL) -> String {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.fragment = nil
        return components?.string ?? url.absoluteString
    }

    private func normalizedHost(_ host: String?) -> String? {
        guard var host = host?.lowercased(), !host.isEmpty else { return nil }
        if host.hasPrefix("www.") { host.removeFirst(4) }
        return host
    }

    private func effectivePrivacy(for url: URL?, isPrivate: Bool) -> PrivacySettings {
        guard let host = normalizedHost(url?.host) else { return preferences.privacy.effective }
        return effectivePrivacy(forHost: host, isPrivate: isPrivate)
    }

    private func effectivePrivacy(forHost host: String, isPrivate: Bool) -> PrivacySettings {
        let source = isPrivate ? privateSitePrivacyOverrides : sitePrivacyOverrides
        let matchingOverrides = source
            .filter { host == $0.key || host.hasSuffix(".\($0.key)") }
            .sorted { $0.key.count < $1.key.count }
        return matchingOverrides.reduce(preferences.privacy) { settings, entry in
            entry.value.applying(to: settings)
        }.effective
    }

    private func privacyConfiguration(for url: URL?, isPrivate: Bool) -> BrowserPrivacyConfiguration {
        let settings = effectivePrivacy(for: url, isPrivate: isPrivate)
        guard settings.shieldLevel != .off else {
            return BrowserPrivacyConfiguration(ruleLists: [], settings: settings, ruleState: .off)
        }
        if let exact = compiledRuleLists[settings] {
            let state: PrivacyRuleState
            if privacyError != nil { state = .lastKnownGood }
            else if isCompilingPrivacy { state = .updating }
            else { state = .active }
            return BrowserPrivacyConfiguration(ruleLists: exact, settings: settings, ruleState: state)
        }
        if !currentRuleLists.isEmpty {
            return BrowserPrivacyConfiguration(
                ruleLists: currentRuleLists,
                settings: settings,
                ruleState: .lastKnownGood
            )
        }
        return BrowserPrivacyConfiguration(
            ruleLists: [],
            settings: settings,
            ruleState: isCompilingPrivacy ? .updating : .unavailable
        )
    }

    private func persist<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    nonisolated private static func read<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private struct SavedTab: Codable {
        let title: String
        let url: URL?
    }

    private enum Keys {
        static let session = "browser.session.v1"
    }
}

@MainActor
private final class DownloadCompletionPresenter: NSObject, @preconcurrency UIDocumentInteractionControllerDelegate {
    private var documentInteractionController: UIDocumentInteractionController?
    private weak var previewHost: UIViewController?
    private var previewSecurityScope: SecurityScopedResourceLease?

    func presentCompletion(
        for url: URL,
        sceneSessionIdentifier: String?,
        securityScopedDirectory: URL?
    ) {
        let securityScope = SecurityScopedResourceLease(securityScopedDirectory)
        guard let host = Self.topViewController(sceneSessionIdentifier: sceneSessionIdentifier) else {
            securityScope.release()
            return
        }
        let alert = UIAlertController(
            title: "Download complete",
            message: url.lastPathComponent,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Done", style: .cancel) { _ in
            securityScope.release()
        })
        alert.addAction(UIAlertAction(title: "Share", style: .default) { [weak self] _ in
            Task { @MainActor in
                self?.presentShareSheet(
                    for: url,
                    sceneSessionIdentifier: sceneSessionIdentifier,
                    securityScope: securityScope
                )
            }
        })
        alert.addAction(UIAlertAction(title: "Open", style: .default) { [weak self] _ in
            Task { @MainActor in
                self?.presentPreview(
                    for: url,
                    sceneSessionIdentifier: sceneSessionIdentifier,
                    securityScope: securityScope
                )
            }
        })
        host.present(alert, animated: true)
    }

    private func presentShareSheet(
        for url: URL,
        sceneSessionIdentifier: String?,
        securityScope: SecurityScopedResourceLease
    ) {
        guard let host = Self.topViewController(sceneSessionIdentifier: sceneSessionIdentifier) else {
            securityScope.release()
            return
        }
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        activity.completionWithItemsHandler = { _, _, _, _ in
            securityScope.release()
        }
        if let popover = activity.popoverPresentationController {
            popover.sourceView = host.view
            popover.sourceRect = CGRect(x: host.view.bounds.midX, y: host.view.bounds.midY, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        host.present(activity, animated: true)
    }

    private func presentPreview(
        for url: URL,
        sceneSessionIdentifier: String?,
        securityScope: SecurityScopedResourceLease
    ) {
        guard let host = Self.topViewController(sceneSessionIdentifier: sceneSessionIdentifier) else {
            securityScope.release()
            return
        }
        previewSecurityScope?.release()
        previewSecurityScope = securityScope
        let controller = UIDocumentInteractionController(url: url)
        controller.delegate = self
        documentInteractionController = controller
        previewHost = host
        if !controller.presentPreview(animated: true) {
            if !controller.presentOptionsMenu(from: host.view.bounds, in: host.view, animated: true) {
                releasePreviewSecurityScope()
            }
        }
    }

    func documentInteractionControllerViewControllerForPreview(
        _ controller: UIDocumentInteractionController
    ) -> UIViewController {
        previewHost ?? UIViewController()
    }

    func documentInteractionControllerDidEndPreview(_ controller: UIDocumentInteractionController) {
        releasePreviewSecurityScope()
    }

    func documentInteractionControllerDidDismissOptionsMenu(
        _ controller: UIDocumentInteractionController
    ) {
        releasePreviewSecurityScope()
    }

    private func releasePreviewSecurityScope() {
        previewSecurityScope?.release()
        previewSecurityScope = nil
        documentInteractionController = nil
        previewHost = nil
    }

    private static func topViewController(sceneSessionIdentifier: String?) -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene: UIWindowScene?
        if let sceneSessionIdentifier {
            scene = scenes.first { $0.session.persistentIdentifier == sceneSessionIdentifier }
        } else {
            scene = scenes.first { $0.windows.contains(where: \.isKeyWindow) }
        }
        guard let scene else { return nil }
        let root = (scene.windows.first(where: \.isKeyWindow) ?? scene.windows.first)?.rootViewController
        return topViewController(from: root)
    }

    private static func topViewController(from controller: UIViewController?) -> UIViewController? {
        if let presented = controller?.presentedViewController {
            return topViewController(from: presented)
        }
        if let navigation = controller as? UINavigationController {
            return topViewController(from: navigation.visibleViewController)
        }
        if let tab = controller as? UITabBarController {
            return topViewController(from: tab.selectedViewController)
        }
        if let split = controller as? UISplitViewController {
            return topViewController(from: split.viewControllers.last)
        }
        return controller
    }
}

private final class SecurityScopedResourceLease {
    private let url: URL?
    private var isActive: Bool

    init(_ url: URL?) {
        self.url = url
        isActive = url != nil
    }

    func release() {
        guard isActive else { return }
        isActive = false
        url?.stopAccessingSecurityScopedResource()
    }

    deinit {
        release()
    }
}
