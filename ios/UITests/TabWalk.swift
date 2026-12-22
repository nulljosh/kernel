import XCTest

/// Saves a shot under the host's SHOTS_DIR. Shared by every walk.
func saveTo(_ name: String, _ shot: XCUIScreenshot) {
    let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] ?? NSTemporaryDirectory()
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    try? shot.pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
}

/// The iPhone's tabs, and what lives on Home.
@MainActor
final class TabWalk: XCTestCase {
    /// Home and Settings; the Library tab is in PreviewScreenshot.testReadme. The iPad has a sidebar instead.
    func testTabs() {
        let app = XCUIApplication()
        app.launchArguments += ["-kernel.onboarded", "YES", "UITEST_SNAPSHOT"]
        app.launch()
        guard app.tabBars.buttons["Home"].waitForExistence(timeout: 15) else { return }
        for tab in ["Home", "Library", "Settings"] { XCTAssertTrue(app.tabBars.buttons[tab].exists, "\(tab) is missing from the bar") }
        sleep(5)
        for tab in ["Home", "Settings"] {
            app.tabBars.buttons[tab].tap(); sleep(3)
            saveTo(tab, XCUIScreen.main.screenshot())
        }
    }

    /// Home's own links: Keep listening opens the book, and a shelf's heading opens Library with that filter on. Silent.
    func testHomeLinks() {
        let app = XCUIApplication()
        app.launchArguments += ["-kernel.onboarded", "YES", "-kernel.tab", "home", "UITEST_SNAPSHOT"]
        app.launch()
        guard app.tabBars.buttons["Home"].waitForExistence(timeout: 15) else { return }
        let shelf = app.buttons["New on your shelf"].firstMatch
        XCTAssertTrue(shelf.waitForExistence(timeout: 5)); shelf.tap(); sleep(1)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Not started'")).firstMatch.isSelected, "the heading should open Library on the same books")
        saveTo("home-see-all", XCUIScreen.main.screenshot())
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'All books'")).firstMatch.tap()
        app.tabBars.buttons["Home"].tap()
        app.buttons["Keep listening"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Mark finished"].firstMatch.waitForExistence(timeout: 10), "Keep listening should open the book")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Keep listening"].firstMatch.waitForExistence(timeout: 5))
    }

    /// The weekly goal ring on Home, then the goal picker in Account.
    func testWeeklyGoal() {
        let app = XCUIApplication()
        app.launchArguments += ["-kernel.onboarded", "YES", "-kernel.tab", "home", "UITEST_SNAPSHOT", "-kernel.goal", "60"]
        app.launch()
        XCTAssertTrue(app.staticTexts["38 of 60 min"].firstMatch.waitForExistence(timeout: 15))
        sleep(1)
        saveTo("goal-library", XCUIScreen.main.screenshot())
        (app.tabBars.buttons["Settings"].exists ? app.tabBars.buttons["Settings"] : app.buttons["Account"].firstMatch).tap()
        let goal = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Weekly goal'")).firstMatch
        for _ in 0..<6 where !goal.isHittable { app.swipeUp() }
        sleep(1)
        saveTo("goal-account", XCUIScreen.main.screenshot())
    }
}
