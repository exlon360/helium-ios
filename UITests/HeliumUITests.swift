import XCTest

@MainActor
final class HeliumUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        app = XCUIApplication()
        app.launchArguments += [
            "-helium.completedOnboarding", "YES",
            "-helium.browser.layout", "Vertical",
            "-helium.theme", "Dark",
            "-helium.browser.framelessMode", "NO",
            "-helium.browser.framelessPinSidebar", "NO",
            "-helium.browser.framelessPinTopBar", "NO",
            "-helium.browser.verticalTabsRight", "NO",
            "-helium.browser.centerAddressBar", "NO",
            "-helium.browser.minimalAddressBar", "NO",
            "-helium.browser.roundedContent", "YES",
            "-helium.browser.nativeFrameMaterials", "NO",
            "-helium.browser.showHomeButton", "NO",
            "-helium.browser.bookmarksBar", "Only show on New Tab page",
            "-helium.browser.tabGroupsInBookmarks", "YES"
        ]
        app.launch()

        let useDefaults = app.buttons["Use defaults"]
        if useDefaults.waitForExistence(timeout: 2) {
            useDefaults.tap()
        }
    }

    func testVerticalTabsAndNewTabShell() {
        let expandTabs = app.buttons["Expand vertical tabs"]
        let collapseTabs = app.buttons["Collapse vertical tabs"]
        if expandTabs.waitForExistence(timeout: 2) {
            expandTabs.tap()
        }
        XCTAssertTrue(collapseTabs.waitForExistence(timeout: 3))

        XCTAssertTrue(app.buttons["New tab"].exists)
        XCTAssertTrue(app.buttons["Add shortcut"].exists)
        XCTAssertTrue(app.buttons["Privacy shields"].exists)
        XCTAssertTrue(app.buttons["Helium menu"].exists)

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Helium vertical tabs"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    func testSettingsSurface() {
        let menu = app.buttons["Helium menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.tap()

        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 3))
        let menuSurface = app.scrollViews["Helium menu"]
        for _ in 0..<4 where !settings.isHittable {
            menuSurface.swipeUp()
        }
        XCTAssertTrue(settings.isHittable)
        settings.tap()

        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 3))
        let referenceStateScreenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        referenceStateScreenshot.name = "Helium iPad settings reference state"
        referenceStateScreenshot.lifetime = .keepAlways
        add(referenceStateScreenshot)

        let searchField = app.textFields["Search settings"].firstMatch
        if !searchField.exists {
            let searchSettings = app.buttons["Search settings"]
            XCTAssertTrue(searchSettings.exists)
            searchSettings.tap()
        }
        XCTAssertTrue(searchField.waitForExistence(timeout: 2))
        searchField.tap()
        searchField.typeText("privacy")
        XCTAssertEqual(searchField.value as? String, "privacy")
        XCTAssertTrue(app.staticTexts["Privacy and security"].firstMatch.waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Delete browsing data"].firstMatch.waitForExistence(timeout: 2))

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Helium iPad settings"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    func testShieldsPanel() {
        let shields = app.buttons["Privacy shields"]
        XCTAssertTrue(shields.waitForExistence(timeout: 5))
        shields.tap()

        XCTAssertTrue(app.staticTexts["Estimated rule matches"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Observed domains"].exists)
        XCTAssertTrue(app.buttons["Show this site's protection details"].exists)

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Helium iPad shields"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

}
