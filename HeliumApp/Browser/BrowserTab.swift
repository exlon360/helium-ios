import Combine
import Foundation
import HeliumCore
import UIKit
import UniformTypeIdentifiers
import WebKit

enum PrivacyRuleState: Equatable {
    case off
    case active
    case updating
    case lastKnownGood
    case unavailable
}

struct BrowserPrivacyConfiguration {
    let ruleLists: [WKContentRuleList]
    let settings: PrivacySettings
    let ruleState: PrivacyRuleState
}

struct PagePrivacyMetrics: Equatable {
    var estimatedRuleMatches = 0
    var observedDomains = 0
    var observedResources = 0
    var ruleState: PrivacyRuleState = .updating

    static let initial = PagePrivacyMetrics()
}

@MainActor
final class BrowserTab: NSObject, ObservableObject, Identifiable {
    let id: UUID
    let isPrivate: Bool
    let webView: WKWebView

    @Published var title: String
    @Published var url: URL?
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var estimatedProgress = 0.0
    @Published var isLoading = false
    @Published var lastError: String?
    @Published var faviconURL: URL?
    @Published private(set) var privacyMetrics = PagePrivacyMetrics.initial

    var onNavigation: ((BrowserTab, URL, String) -> Void)?
    var onOpenWindow: ((URL) -> Void)?
    var onDownloadFinished: ((BrowserDownloadResult) -> Void)?
    var onDownloadActivityChanged: ((BrowserTab, Bool) -> Void)?

    private var observations: [NSKeyValueObservation] = []
    private var privacyConfigured = false
    private var pendingRequest: PendingRequest?
    private var currentPrivacy = PrivacySettings(shieldLevel: .off).effective
    private var hasContentRuleList = false
    private var privacyConfigurationProvider: ((URL?) -> BrowserPrivacyConfiguration)?
    private var pendingHTTPSFallback: PendingHTTPSFallback?
    private var permittedHTTPFallback: URL?
    private let fingerprintSessionSeed = UInt32.random(in: 0...UInt32.max)
    private var activeDownloads: [ObjectIdentifier: ActiveDownload] = [:]

    private struct ActiveDownload {
        let download: WKDownload
        let sourceURL: URL?
        var destinationURL: URL?
        var securityScopedDirectory: URL?
        var destinationPicker: DownloadDestinationPicker?
        var sceneSessionIdentifier: String?
    }

    private struct PendingHTTPSFallback {
        let navigation: WKNavigation
        let secureURL: URL
        let fallbackRequest: URLRequest
    }

    /// Keeps the complete main-frame request while Shields finishes compiling.
    /// This is intentionally not just a URL: replaying a POST as a GET would
    /// discard its method, headers, and body.
    private struct PendingRequest {
        let request: URLRequest
        let fallbackRequest: URLRequest?
    }

    init(
        id: UUID = UUID(),
        url: URL? = nil,
        title: String = "New Tab",
        isPrivate: Bool = false
    ) {
        self.id = id
        self.url = url
        self.title = title
        self.isPrivate = isPrivate

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = isPrivate ? .nonPersistent() : .default()
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        // HTTPS behavior is selected per top-level navigation below.
        configuration.upgradeKnownHostsToHTTPS = false
        self.webView = WKWebView(frame: .zero, configuration: configuration)

        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = true
        observeWebView()
        pendingRequest = url.map {
            PendingRequest(
                request: URLRequest(url: $0, cachePolicy: .useProtocolCachePolicy),
                fallbackRequest: nil
            )
        }
    }

    deinit {
        observations.forEach { $0.invalidate() }
    }

    func load(_ url: URL) {
        pendingHTTPSFallback = nil
        permittedHTTPFallback = nil
        self.url = url
        faviconURL = nil
        lastError = nil
        let request = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy)
        guard privacyConfigured else {
            pendingRequest = PendingRequest(request: request, fallbackRequest: nil)
            return
        }
        applyPrivacy(for: url)
        guard privacyConfigured else {
            pendingRequest = PendingRequest(request: request, fallbackRequest: nil)
            return
        }
        pendingRequest = nil
        webView.load(request)
    }

    func reloadOrStop() {
        if webView.isLoading {
            webView.stopLoading()
        } else if webView.url != nil {
            webView.reload()
        } else if let url {
            load(url)
        }
    }

    func goBack() {
        guard webView.canGoBack else { return }
        webView.goBack()
    }

    func goForward() {
        guard webView.canGoForward else { return }
        webView.goForward()
    }

    /// The provider is consulted for every navigation, so a redirect to a site
    /// with different overrides receives the right list and script policy
    /// before its document is allowed to execute.
    func configurePrivacy(
        provider: @escaping (URL?) -> BrowserPrivacyConfiguration
    ) {
        privacyConfigurationProvider = provider
        applyPrivacy(for: pendingRequest?.request.url ?? webView.url ?? url)
        guard privacyConfigured else { return }
        if let pendingRequest {
            self.pendingRequest = nil
            let navigation = webView.load(pendingRequest.request)
            if let fallbackRequest = pendingRequest.fallbackRequest,
               let secureURL = pendingRequest.request.url,
               let navigation {
                pendingHTTPSFallback = PendingHTTPSFallback(
                    navigation: navigation,
                    secureURL: secureURL,
                    fallbackRequest: fallbackRequest
                )
            }
        }
    }

    private func applyPrivacy(for url: URL?) {
        guard let configuration = privacyConfigurationProvider?(url) else { return }
        let settings = configuration.settings.effective
        currentPrivacy = settings
        hasContentRuleList = !configuration.ruleLists.isEmpty
        privacyMetrics = PagePrivacyMetrics(ruleState: configuration.ruleState)

        // Fail closed when Shields is enabled and there is no last-known-good
        // list. The user can still use the app chrome or turn Shields off, but
        // a compilation failure must never silently release an unfiltered
        // pending navigation.
        let isWaitingForRequiredRules = settings.shieldLevel != .off
            && !hasContentRuleList
            && configuration.ruleState != .off
        privacyConfigured = !isWaitingForRequiredRules
        guard privacyConfigured else {
            // Keep the last installed controller state on the visible document
            // until the replacement profile is ready. New main-frame requests
            // are held in `pendingRequest` by the policy delegate below.
            return
        }

        let controller = webView.configuration.userContentController
        controller.removeAllContentRuleLists()
        controller.removeAllUserScripts()
        if settings.shieldLevel != .off {
            for ruleList in configuration.ruleLists {
                controller.add(ruleList)
            }
        }
        if settings.shieldLevel != .off,
           settings.blockFingerprinting || settings.sendGlobalPrivacyControl || settings.sendDoNotTrack {
            controller.addUserScript(
                WKUserScript(
                    source: Self.privacyScript(
                        settings: settings,
                        seed: fingerprintSeed(for: url)
                    ),
                    injectionTime: .atDocumentStart,
                    forMainFrameOnly: false
                )
            )
        }
    }

    private func observeWebView() {
        observations = [
            webView.observe(\.title, options: [.new]) { [weak self] webView, _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.title = webView.title?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
                        ?? webView.url?.host
                        ?? "New Tab"
                }
            },
            webView.observe(\.url, options: [.new]) { [weak self] webView, _ in
                Task { @MainActor in self?.url = webView.url }
            },
            webView.observe(\.canGoBack, options: [.new]) { [weak self] webView, _ in
                Task { @MainActor in self?.canGoBack = webView.canGoBack }
            },
            webView.observe(\.canGoForward, options: [.new]) { [weak self] webView, _ in
                Task { @MainActor in self?.canGoForward = webView.canGoForward }
            },
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
                Task { @MainActor in self?.estimatedProgress = webView.estimatedProgress }
            },
            webView.observe(\.isLoading, options: [.new]) { [weak self] webView, _ in
                Task { @MainActor in self?.isLoading = webView.isLoading }
            }
        ]
    }

    private func fingerprintSeed(for url: URL?) -> UInt32 {
        var hash = 2_166_136_261 ^ fingerprintSessionSeed
        for byte in (url?.host?.lowercased() ?? "local-page").utf8 {
            hash ^= UInt32(byte)
            hash &*= 16_777_619
        }
        return hash
    }

    private static func privacyScript(settings: PrivacySettings, seed: UInt32) -> String {
        """
        (() => {
          const define = (object, key, getter) => {
            try { Object.defineProperty(object, key, { get: getter, configurable: true }); } catch (_) {}
          };
          if (\(settings.blockFingerprinting ? "true" : "false")) {
            const siteSeed = \(seed) >>> 0;
            const hardwareValues = [2, 4, 8, 12];
            const memoryValues = [2, 4, 8];
            define(Navigator.prototype, 'hardwareConcurrency', () => hardwareValues[siteSeed % hardwareValues.length]);
            define(Navigator.prototype, 'deviceMemory', () => memoryValues[(siteSeed >>> 3) % memoryValues.length]);
            define(Navigator.prototype, 'webdriver', () => undefined);
            try {
              const original = HTMLCanvasElement.prototype.toDataURL;
              HTMLCanvasElement.prototype.toDataURL = function(...args) {
                try {
                  const context = this.getContext('2d');
                  if (!context || !this.width || !this.height) return original.apply(this, args);
                  const x = siteSeed % this.width;
                  const y = (siteSeed >>> 8) % this.height;
                  const channel = (siteSeed >>> 16) % 3;
                  const pixel = context.getImageData(x, y, 1, 1);
                  const saved = new Uint8ClampedArray(pixel.data);
                  pixel.data[channel] ^= 1;
                  context.putImageData(pixel, x, y);
                  const result = original.apply(this, args);
                  pixel.data.set(saved);
                  context.putImageData(pixel, x, y);
                  return result;
                } catch (_) { return original.apply(this, args); }
              };
            } catch (_) {}
            const maskWebGL = prototype => {
              try {
                const original = prototype.getParameter;
                prototype.getParameter = function(parameter) {
                  if (parameter === 37445) return 'Apple Inc.';
                  if (parameter === 37446) return `Apple GPU ${siteSeed % 4}`;
                  return original.call(this, parameter);
                };
              } catch (_) {}
            };
            if (typeof WebGLRenderingContext !== 'undefined') maskWebGL(WebGLRenderingContext.prototype);
            if (typeof WebGL2RenderingContext !== 'undefined') maskWebGL(WebGL2RenderingContext.prototype);
          }
          if (\(settings.sendGlobalPrivacyControl ? "true" : "false")) {
            define(Navigator.prototype, 'globalPrivacyControl', () => true);
          }
          if (\(settings.sendDoNotTrack ? "true" : "false")) {
            define(Navigator.prototype, 'doNotTrack', () => '1');
          }
        })();
        """
    }

    private func updatePrivacyMetrics() {
        let javascript = """
        (() => {
          const urls = new Set();
          try { performance.getEntriesByType('resource').forEach(e => e.name && urls.add(e.name)); } catch (_) {}
          try {
            document.querySelectorAll('[src], [href], [action]').forEach(node => {
              ['src', 'href', 'action'].forEach(key => {
                try { const value = node[key]; if (value) urls.add(value); } catch (_) {}
              });
            });
          } catch (_) {}
          return JSON.stringify(Array.from(urls));
        })();
        """
        let blockedDomains = Set(
            ContentBlockerRuleGenerator.estimatedBlockingDomains(settings: currentPrivacy)
        )
        let ruleState = privacyMetrics.ruleState
        Task { [weak self, weak webView] in
            guard let self, let webView,
                  let json = try? await webView.evaluateJavaScript(javascript) as? String,
                  let data = json.data(using: .utf8),
                  let resources = try? JSONDecoder().decode([String].self, from: data) else { return }
            let hosts = resources.compactMap { URL(string: $0)?.host?.lowercased() }
            let estimatedMatches = hosts.filter { host in
                var candidate = host
                while true {
                    if blockedDomains.contains(candidate) { return true }
                    guard let dot = candidate.firstIndex(of: ".") else { return false }
                    candidate = String(candidate[candidate.index(after: dot)...])
                }
            }.count
            privacyMetrics = PagePrivacyMetrics(
                estimatedRuleMatches: estimatedMatches,
                observedDomains: Set(hosts).count,
                observedResources: resources.count,
                ruleState: ruleState
            )
        }
    }

    private func upgradedURL(from url: URL) -> URL? {
        guard url.scheme?.lowercased() == "http",
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        components.scheme = "https"
        if components.port == 80 { components.port = nil }
        return components.url
    }

    private func canFallbackToHTTP(after error: any Error) -> Bool {
        var currentError: NSError? = error as NSError
        while let candidate = currentError {
            if [NSURLErrorDomain, "kCFErrorDomainCFNetwork"].contains(candidate.domain),
               candidate.code == NSURLErrorCannotConnectToHost {
                return true
            }
            currentError = candidate.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        // TLS trust, certificate, protocol, timeout, and cancellation failures
        // deliberately do not downgrade. Standard mode falls back only when
        // the HTTPS port is actually unavailable.
        return false
    }

    private func isLocalNetworkHost(_ host: String?) -> Bool {
        guard let host = host?.lowercased() else { return false }
        if host == "localhost" || host.hasSuffix(".localhost") || host.hasSuffix(".local") {
            return true
        }
        if host.contains(":"),
           (host == "::1" || host.hasPrefix("fc") || host.hasPrefix("fd") || host.hasPrefix("fe80:")) {
            return true
        }
        let octets = host.split(separator: ".").compactMap { UInt8($0) }
        guard octets.count == 4 else { return false }
        return octets[0] == 10
            || octets[0] == 127
            || (octets[0] == 169 && octets[1] == 254)
            || (octets[0] == 172 && (16...31).contains(octets[1]))
            || (octets[0] == 192 && octets[1] == 168)
    }
}

extension BrowserTab: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        lastError = nil
        if let pendingHTTPSFallback,
           let navigation,
           pendingHTTPSFallback.navigation === navigation {
            self.pendingHTTPSFallback = nil
        }
        guard let url = webView.url else { return }
        let resolvedTitle = webView.title?.nilIfEmpty ?? url.host ?? url.absoluteString
        onNavigation?(self, url, resolvedTitle)
        updatePrivacyMetrics()
        Task {
            let script = "Array.from(document.querySelectorAll('link[rel~=icon]')).map(link => link.href).filter(Boolean).pop() || ''"
            guard let value = try? await webView.evaluateJavaScript(script) as? String,
                  let favicon = URL(string: value),
                  ["http", "https"].contains(favicon.scheme?.lowercased() ?? "") else { return }
            faviconURL = favicon
        }
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: any Error
    ) {
        guard !handleNavigationFailure(navigation, error: error, in: webView) else { return }
        lastError = error.localizedDescription
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        guard !handleNavigationFailure(navigation, error: error, in: webView) else { return }
        lastError = error.localizedDescription
    }

    private func handleNavigationFailure(
        _ navigation: WKNavigation?,
        error: any Error,
        in webView: WKWebView
    ) -> Bool {
        let isCancelled = (error as NSError).code == NSURLErrorCancelled
        guard let pendingHTTPSFallback,
              let navigation,
              pendingHTTPSFallback.navigation === navigation else {
            return isCancelled
        }

        self.pendingHTTPSFallback = nil
        guard !isCancelled,
              currentPrivacy.httpsUpgrade == .standard,
              canFallbackToHTTP(after: error) else { return true }
        permittedHTTPFallback = pendingHTTPSFallback.fallbackRequest.url
        webView.load(pendingHTTPSFallback.fallbackRequest)
        return true
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        preferences: WKWebpagePreferences,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy, WKWebpagePreferences) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel, preferences)
            return
        }
        let scheme = url.scheme?.lowercased() ?? ""
        guard ["http", "https", "about", "data", "blob"].contains(scheme) else {
            let isExplicitUserLink = navigationAction.navigationType == .linkActivated
            let isMainFrameOrNewWindow = navigationAction.targetFrame == nil
                || navigationAction.targetFrame?.isMainFrame == true
            if isExplicitUserLink, isMainFrameOrNewWindow {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
            decisionHandler(.cancel, preferences)
            return
        }

        // A nil target frame is a new-window request and is handled by the UI
        // delegate below. It must not replace the current tab's site policy.
        let isMainFrameNavigation = navigationAction.targetFrame?.isMainFrame == true
        if isMainFrameNavigation, ["http", "https"].contains(scheme) {
            let isPendingUpgrade = pendingHTTPSFallback?.secureURL == url
            if !isPendingUpgrade {
                pendingHTTPSFallback = nil
                if permittedHTTPFallback != url { permittedHTTPFallback = nil }
            }
            applyPrivacy(for: url)
            guard privacyConfigured else {
                let fallbackRequest = pendingHTTPSFallback?.secureURL == url
                    ? pendingHTTPSFallback?.fallbackRequest
                    : nil
                pendingRequest = PendingRequest(
                    request: navigationAction.request,
                    fallbackRequest: fallbackRequest
                )
                decisionHandler(.cancel, preferences)
                return
            }
        }
        preferences.allowsContentJavaScript = !currentPrivacy.blockScripts

        if isMainFrameNavigation,
           scheme == "http",
           currentPrivacy.httpsUpgrade != .off,
           !isLocalNetworkHost(url.host) {
            if permittedHTTPFallback == url {
                permittedHTTPFallback = nil
            } else if let secureURL = upgradedURL(from: url) {
                let method = navigationAction.request.httpMethod?.uppercased() ?? "GET"
                let canSafelyFallback = method == "GET" || method == "HEAD"
                let fallbackRequest = currentPrivacy.httpsUpgrade == .standard && canSafelyFallback
                    ? navigationAction.request
                    : nil
                var secureRequest = navigationAction.request
                secureRequest.url = secureURL
                let upgradedNavigation = webView.load(secureRequest)
                if let fallbackRequest, let upgradedNavigation {
                    pendingHTTPSFallback = PendingHTTPSFallback(
                        navigation: upgradedNavigation,
                        secureURL: secureURL,
                        fallbackRequest: fallbackRequest
                    )
                } else {
                    pendingHTTPSFallback = nil
                }
                decisionHandler(.cancel, preferences)
                return
            }
        }
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download, preferences)
            return
        }
        decisionHandler(.allow, preferences)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void
    ) {
        let contentDisposition = (navigationResponse.response as? HTTPURLResponse)?
            .value(forHTTPHeaderField: "Content-Disposition")?
            .lowercased()
        let isAttachment = contentDisposition?.contains("attachment") == true
        decisionHandler(isAttachment || !navigationResponse.canShowMIMEType ? .download : .allow)
    }

    func webView(
        _ webView: WKWebView,
        navigationAction: WKNavigationAction,
        didBecome download: WKDownload
    ) {
        register(download, sourceURL: navigationAction.request.url)
    }

    func webView(
        _ webView: WKWebView,
        navigationResponse: WKNavigationResponse,
        didBecome download: WKDownload
    ) {
        register(download, sourceURL: navigationResponse.response.url)
    }

    private func register(_ download: WKDownload, sourceURL: URL?) {
        activeDownloads[ObjectIdentifier(download)] = ActiveDownload(
            download: download,
            sourceURL: sourceURL ?? download.originalRequest?.url,
            destinationURL: nil,
            securityScopedDirectory: nil,
            destinationPicker: nil,
            sceneSessionIdentifier: webView.window?.windowScene?.session.persistentIdentifier
        )
        download.delegate = self
        notifyDownloadActivityChanged()
    }

    private func notifyDownloadActivityChanged() {
        onDownloadActivityChanged?(self, !activeDownloads.isEmpty)
    }
}

extension BrowserTab: WKDownloadDelegate {
    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping @MainActor @Sendable (URL?) -> Void
    ) {
        let identifier = ObjectIdentifier(download)
        if activeDownloads[identifier] == nil {
            activeDownloads[identifier] = ActiveDownload(
                download: download,
                sourceURL: download.originalRequest?.url ?? response.url,
                destinationURL: nil,
                securityScopedDirectory: nil,
                destinationPicker: nil,
                sceneSessionIdentifier: webView.window?.windowScene?.session.persistentIdentifier
            )
            notifyDownloadActivityChanged()
        }
        if activeDownloads[identifier]?.sceneSessionIdentifier == nil {
            activeDownloads[identifier]?.sceneSessionIdentifier = webView.window?.windowScene?.session.persistentIdentifier
        }

        if UserDefaults.standard.bool(forKey: "helium.downloads.askWhereToSave") {
            let picker = DownloadDestinationPicker(
                scene: webView.window?.windowScene
            ) { [weak self, weak download] selection in
                guard let self, let download else {
                    if let scopedURL = selection?.securityScopedURL {
                        scopedURL.stopAccessingSecurityScopedResource()
                    }
                    completionHandler(nil)
                    return
                }
                let identifier = ObjectIdentifier(download)
                guard self.activeDownloads[identifier] != nil else {
                    selection?.securityScopedURL?.stopAccessingSecurityScopedResource()
                    completionHandler(nil)
                    return
                }
                guard let selection else {
                    self.activeDownloads.removeValue(forKey: identifier)
                    self.notifyDownloadActivityChanged()
                    completionHandler(nil)
                    return
                }
                do {
                    let destination = try BrowserDownloadStorage.reserveDestination(
                        in: selection.directory,
                        suggestedFilename: suggestedFilename
                    )
                    self.activeDownloads[identifier]?.destinationURL = destination
                    self.activeDownloads[identifier]?.securityScopedDirectory = selection.securityScopedURL
                    self.activeDownloads[identifier]?.destinationPicker = nil
                    completionHandler(destination)
                } catch {
                    selection.securityScopedURL?.stopAccessingSecurityScopedResource()
                    self.activeDownloads.removeValue(forKey: identifier)
                    self.notifyDownloadActivityChanged()
                    self.lastError = "Download failed: \(error.localizedDescription)"
                    completionHandler(nil)
                }
            }
            activeDownloads[identifier]?.destinationPicker = picker
            picker.present()
            return
        }

        do {
            let destination = try BrowserDownloadStorage.reserveDestination(
                suggestedFilename: suggestedFilename
            )
            activeDownloads[identifier]?.destinationURL = destination
            completionHandler(destination)
        } catch {
            activeDownloads.removeValue(forKey: identifier)
            notifyDownloadActivityChanged()
            lastError = "Download failed: \(error.localizedDescription)"
            completionHandler(nil)
        }
    }

    func downloadDidFinish(_ download: WKDownload) {
        let identifier = ObjectIdentifier(download)
        guard let context = activeDownloads.removeValue(forKey: identifier) else { return }
        notifyDownloadActivityChanged()
        guard let destination = context.destinationURL else {
            context.securityScopedDirectory?.stopAccessingSecurityScopedResource()
            return
        }
        BrowserDownloadStorage.releaseReservation(for: destination)
        onDownloadFinished?(
            BrowserDownloadResult(
                fileURL: destination,
                sourceURL: context.sourceURL,
                completedAt: Date(),
                isPrivate: isPrivate,
                isManaged: BrowserDownloadStorage.isManagedDestination(destination),
                sceneSessionIdentifier: context.sceneSessionIdentifier,
                securityScopedDirectory: context.securityScopedDirectory
            )
        )
    }

    func download(
        _ download: WKDownload,
        didFailWithError error: any Error,
        resumeData: Data?
    ) {
        if let context = activeDownloads.removeValue(forKey: ObjectIdentifier(download)),
           let destination = context.destinationURL {
            BrowserDownloadStorage.releaseReservation(for: destination)
            try? FileManager.default.removeItem(at: destination)
            context.securityScopedDirectory?.stopAccessingSecurityScopedResource()
        }
        notifyDownloadActivityChanged()
        lastError = "Download failed: \(error.localizedDescription)"
    }

    func download(
        _ download: WKDownload,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping @MainActor @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        completionHandler(.performDefaultHandling, nil)
    }
}

@MainActor
private final class DownloadDestinationPicker: NSObject, UIDocumentPickerDelegate {
    struct Selection {
        let directory: URL
        let securityScopedURL: URL?
    }

    private let completion: (Selection?) -> Void
    private weak var scene: UIWindowScene?
    private var hasCompleted = false

    init(scene: UIWindowScene?, completion: @escaping (Selection?) -> Void) {
        self.scene = scene
        self.completion = completion
    }

    func present() {
        guard let scene,
              let host = Self.topViewController(in: scene) else {
            finish(nil)
            return
        }
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.folder],
            asCopy: false
        )
        picker.allowsMultipleSelection = false
        picker.delegate = self
        picker.modalPresentationStyle = .formSheet
        host.present(picker, animated: true)
    }

    func documentPicker(
        _ controller: UIDocumentPickerViewController,
        didPickDocumentsAt urls: [URL]
    ) {
        guard let directory = urls.first else {
            finish(nil)
            return
        }
        let hasSecurityScope = directory.startAccessingSecurityScopedResource()
        finish(
            Selection(
                directory: directory,
                securityScopedURL: hasSecurityScope ? directory : nil
            )
        )
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        finish(nil)
    }

    private func finish(_ selection: Selection?) {
        guard !hasCompleted else { return }
        hasCompleted = true
        completion(selection)
    }

    private static func topViewController(in scene: UIWindowScene) -> UIViewController? {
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

extension BrowserTab: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void
    ) {
        decisionHandler(.prompt)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard navigationAction.targetFrame == nil, let url = navigationAction.request.url else { return nil }
        let isUserLink = navigationAction.navigationType == .linkActivated
        if !currentPrivacy.blockPopups || isUserLink {
            onOpenWindow?(url)
        }
        return nil
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
