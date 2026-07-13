import SwiftUI

enum HeliumSceneID {
    static let browserWindow = "helium-browser-window"
}

struct HeliumSceneState: Codable, Hashable {
    let sessionID: String
    let startsPrivate: Bool

    init(sessionID: String = UUID().uuidString, startsPrivate: Bool = false) {
        self.sessionID = sessionID
        self.startsPrivate = startsPrivate
    }
}

@main
struct HeliumApp: App {
    @StateObject private var sharedData = BrowserSharedData()

    var body: some Scene {
        WindowGroup(
            id: HeliumSceneID.browserWindow,
            for: HeliumSceneState.self
        ) { sceneState in
            HeliumWindowRoot(
                sceneState: sceneState.wrappedValue,
                sharedData: sharedData
            )
        } defaultValue: {
            HeliumSceneState()
        }
    }
}

/// Owns browser state at the scene level so every iPadOS window gets an
/// independent tab model instead of sharing one app-global BrowserStore.
private struct HeliumWindowRoot: View {
    @StateObject private var browser: BrowserStore
    @AppStorage(HeliumOnboardingKeys.completed) private var completedOnboarding = false
    @AppStorage("helium.theme") private var theme = "System"

    init(sceneState: HeliumSceneState, sharedData: BrowserSharedData) {
        _browser = StateObject(
            wrappedValue: BrowserStore(
                sharedData: sharedData,
                sessionID: sceneState.sessionID,
                startsPrivate: sceneState.startsPrivate
            )
        )
    }

    var body: some View {
        Group {
            if completedOnboarding {
                BrowserRootView()
            } else {
                HeliumOnboardingView()
            }
        }
        .environmentObject(browser)
        .tint(HeliumTheme.accent)
        .preferredColorScheme(preferredColorScheme)
        .statusBarHidden(true)
    }

    private var preferredColorScheme: ColorScheme? {
        switch theme {
        case "Light": .light
        case "Dark": .dark
        default: nil
        }
    }
}
