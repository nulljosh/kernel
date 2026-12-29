import StoreKitTest
import XCTest

/// Buys Kernel Pro in the real app from Apple's local test store: no card, no Apple ID, nothing charged, nothing spoken.
/// The plans come from Kernel.storekit, so keep its price and trial the same as App Store Connect.
/// Needs a signed build (CODE_SIGN_IDENTITY=-) on iOS 26.2: from 26.3 to 26.5 the simulator ignores test stores outside Xcode.
@MainActor
final class PaywallTests: XCTestCase {
    private let plans = ["com.heyitsmejosh.spine.pro.yearly", "com.heyitsmejosh.spine.pro.monthly"]
    private var store: SKTestSession!
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        store = try SKTestSession(configurationFileNamed: "Kernel")
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
    }

    /// The end of a summary's chapter, for someone without Pro: the plans, with everything a person has to know before
    /// paying. Buying closes them, and Settings says so until the plan runs out. "paywall" is also the App Review image.
    func testPlansAfterAChapterThenBuy() throws {
        launch(["UITEST_HEARD", "-kernel.proAsked", "0"])
        let screen = waitFor("39\\.99")
        sleep(5)   // the plans fade in, and a sheet in the wrong place closes itself
        picture("paywall")
        for (what, pattern) in [("title", "Kernel Pro"), ("what it is", "natural voices, summaries and Ask"), ("the limit", "summaries: about 24 chapters a month, or 6 in the free trial"),
                                ("yearly price", "39\\.99"), ("monthly price", "[^0-9]4\\.99"), ("3-day trial", "(3|three)[ -]?days?"),
                                ("renewal", "renews until you cancel"), ("restore", "restore"), ("terms", "terms"), ("privacy", "privacy")] {
            XCTAssertNotNil(screen.range(of: pattern, options: [.regularExpression, .caseInsensitive]), "\(what) missing from: \(screen)")
        }
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Try It Free' OR label BEGINSWITH 'Accept Offer'")).firstMatch.tap()
        for _ in 0..<15 where store.allTransactions().isEmpty { sleep(2) }
        let bought = store.allTransactions().map(\.productIdentifier)
        XCTAssertTrue(bought.count == 1 && plans.contains(bought[0]), "bought: \(bought)")
        sleep(5)
        XCTAssertFalse(read().contains("39.99"), "the plans should close once bought")

        launch(["UITEST_ACCOUNT"])
        waitFor("Kernel Pro[ ,|]+On\\b")
        picture("bought")

        try store.expireSubscription(productIdentifier: bought[0])
        launch(["UITEST_ACCOUNT"])
        waitFor("Kernel Pro[ ,|]+Natural voices")
        // The row opens saying Natural voices and asks the store every few seconds, so give it time to be wrong.
        sleep(10)
        XCTAssertNil(read().range(of: "Kernel Pro[ ,|]+On\\b", options: .regularExpression), "Settings still says On after the plan ran out")
        picture("expired")
    }

    /// Settings has the way in for anyone who looks for it, before any chapter was heard, and no meter for voices they don't have.
    func testPlansFromSettings() {
        launch(["UITEST_ACCOUNT", "-kernel.naturalUnlocked", "NO"])
        let settings = waitFor("Kernel Pro")
        XCTAssertFalse(settings.contains("chapters of natural voice left"), settings)
        app.buttons["kernel-pro"].firstMatch.tap()
        waitFor("39\\.99")
        picture("from-settings")
    }

    private func launch(_ arguments: [String]) {
        app.terminate()
        app.launchArguments = ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library"] + arguments
        app.launch()
    }

    /// One whole snapshot every few seconds: a live query times out on a slow CI simulator.
    @discardableResult
    private func waitFor(_ pattern: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        var screen = ""
        for _ in 0..<15 {
            sleep(3)
            screen = read()
            if screen.range(of: pattern, options: .regularExpression) != nil { return screen }
        }
        picture("missing")
        XCTFail("\(pattern) missing from: \(screen)", file: file, line: line)
        return screen
    }

    private func read() -> String {
        func labels(_ e: XCUIElementSnapshot) -> [String] { [e.label, e.value as? String ?? ""].filter { !$0.isEmpty } + e.children.flatMap(labels) }
        return (try? app.snapshot()).map { labels($0).joined(separator: " | ") } ?? ""
    }

    /// A picture to look at, not a check: a slow CI simulator can time out taking one, and that must not end the test
    /// before its checks run (or hide what waitFor found missing). Any other failure still counts.
    private func picture(_ name: String) {
        let slow = XCTExpectedFailure.Options()
        slow.isStrict = false
        slow.issueMatcher = { $0.compactDescription.contains("Timed out while requesting screenshot") }
        XCTExpectFailure("The simulator was too slow for a picture", options: slow) {
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
        }
    }
}
