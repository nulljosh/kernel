import XCTest

/// Library walks added after PreviewScreenshot grew too long: search and collections. Never presses Listen.
/// Shots go to SHOTS_DIR (TEST_RUNNER_SHOTS_DIR on the xcodebuild line).
@MainActor
final class LibraryWalk: XCTestCase {
    /// Search inside the books: the matching line under the row, a Found row on the book, the chapter opened at that line.
    func testSearch() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library"]
        app.launch()
        sleep(4)
        app.swipeDown()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10)); field.tap(); field.typeText("gephi")
        sleep(2)
        saveTo("search-results", XCUIScreen.main.screenshot())
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Data Science'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5)); row.tap()
        let found = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Gephi'")).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10))
        sleep(1)
        saveTo("search-found", XCUIScreen.main.screenshot())
        found.tap()
        sleep(2)
        saveTo("search-jumped", XCUIScreen.main.screenshot())
    }

    /// The end of Home clears the player bar; on iPad, which has no Home, the library's own buttons do.
    func testPlayerRoom() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "UITEST_PLAYER", "-kernel.onboarded", "YES", "-kernel.tab", "home"]
        app.launch()
        let bar = app.buttons["Back 15 seconds"].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 15))
        if UIDevice.current.userInterfaceIdiom == .pad {
            sleep(4); saveTo("player-room", XCUIScreen.main.screenshot())
            XCTAssertLessThanOrEqual(app.buttons["Sort"].firstMatch.frame.maxY, bar.frame.minY, "the player covers the library's buttons")
            return
        }
        let last = app.descendants(matching: .any).matching(NSPredicate(format: "label ENDSWITH 'to listen'")).firstMatch   // in the card at the foot of Home
        for _ in 0..<12 where !(last.exists && last.frame.maxY < bar.frame.minY) { app.swipeUp() }
        saveTo("player-room", XCUIScreen.main.screenshot())
        XCTAssertTrue(last.exists)
        XCTAssertLessThan(last.frame.maxY, bar.frame.minY, "the player covers the end of Home")
    }

    /// Collections: put a book in a new one from its page, then the library groups it.
    func testCollections() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library"]
        app.launch()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Data Science'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15)); row.tap()
        let more = app.buttons["More"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 10)); more.tap()
        let menu = app.buttons["Add to a collection"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5)); menu.tap()
        app.buttons["New collection…"].firstMatch.tap()
        let name = app.textFields["Name"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5)); name.typeText("Work")
        app.buttons["Add"].firstMatch.tap()
        sleep(2)
        saveTo("collection-book", XCUIScreen.main.screenshot())
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Work"].waitForExistence(timeout: 5))
        sleep(2)
        saveTo("collection-library", XCUIScreen.main.screenshot())
    }

    /// Sort and filter: shortest first, then only the books in progress.
    func testSortFilter() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library"]   // no -kernel.sort here: an argument would pin the setting
        app.launch()
        // The toolbar redraws after each pick, so wait for the menu and the item every time (CI's simulator is slower).
        func sort(_ item: String) {
            let menu = app.buttons["Sort"].firstMatch
            XCTAssertTrue(menu.waitForExistence(timeout: 15)); menu.tap()
            let b = app.buttons[item].firstMatch
            XCTAssertTrue(b.waitForExistence(timeout: 5)); b.tap()
            sleep(1)
        }
        // The filters are a row of pills on the library, each with its count.
        func show(_ name: String) {
            let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            XCTAssertTrue(b.waitForExistence(timeout: 15), name); b.tap()
            sleep(1)
            XCTAssertTrue(b.isSelected, "\(name) should be the filter in use")
        }
        show("All books")   // settings persist between runs
        sort("Shortest first")
        saveTo("sort-short", XCUIScreen.main.screenshot())
        show("In progress")
        saveTo("show-started", XCUIScreen.main.screenshot())
        show("All books"); sort("List")
        saveTo("library-list", XCUIScreen.main.screenshot())
        sort("Covers"); sort("Recently edited")   // back to the defaults, so later store shots are not filtered
    }

    /// Search by meaning: words that are not in the book still find the line that means it. On the device, no network.
    func testMeaning() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library"]
        app.launch()
        sleep(4)
        app.swipeDown()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10)); field.tap(); field.typeText("seeing how people are connected")
        XCTAssertTrue(app.staticTexts["Close in meaning"].waitForExistence(timeout: 60))
        sleep(1)
        saveTo("meaning-results", XCUIScreen.main.screenshot())
    }

    /// Highlights across books, and one shared as a card (the share sheet, nothing sent).
    func testHighlightsPage() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "home"]
        app.launch()
        let open = app.buttons["Highlights"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 15)); open.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Gephi'")).firstMatch.waitForExistence(timeout: 5))
        sleep(1)
        saveTo("highlights", XCUIScreen.main.screenshot())
        let sheet = app.otherElements["ActivityListView"].firstMatch   // slow to open on GitHub's Macs
        app.buttons["Export"].firstMatch.tap()
        _ = sheet.waitForExistence(timeout: 20)
        saveTo("highlights-export", XCUIScreen.main.screenshot())
        app.launch()   // a fresh start, not a swipe: a sheet that opened late used to cover the next button
        XCTAssertTrue(open.waitForExistence(timeout: 15)); open.tap()
        let card = app.buttons["Share as a card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15)); card.tap()
        _ = sheet.waitForExistence(timeout: 20)
        saveTo("highlight-share", XCUIScreen.main.screenshot())
    }

    /// Today's five at the top of the library; Done hides it until tomorrow.
    func testTodaysFive() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "home", "-kernel.reviewed", ""]
        app.launch()
        XCTAssertTrue(app.staticTexts["Today's five"].waitForExistence(timeout: 15))
        sleep(2)
        saveTo("todays-five", XCUIScreen.main.screenshot())
    }

    /// Your note under a chapter. Never presses Listen.
    func testChapterNote() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library"]
        app.launch()
        let book = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Data Science'")).firstMatch
        XCTAssertTrue(book.waitForExistence(timeout: 15)); book.tap()
        let chapter = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Machine Learning Tool'")).firstMatch
        XCTAssertTrue(chapter.waitForExistence(timeout: 10)); chapter.tap()
        let note = app.textFields["What you want to remember from this chapter"].firstMatch
        for _ in 0..<4 where !note.isHittable { app.swipeUp() }
        XCTAssertTrue(note.waitForExistence(timeout: 5)); note.tap(); note.typeText("Try WEKA on last year's reading log.")
        sleep(2)
        saveTo("chapter-note", XCUIScreen.main.screenshot())
    }

    /// Add this book on a Goodreads row opens Add a book with the title filled in.
    func testSummarizeFromGoodreads() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library"]
        app.launch()
        let row = app.staticTexts["The Man Who Solved the Market"].firstMatch   // no Goodreads link in screenshot data, so it is text, not a button
        for _ in 0..<5 where !row.isHittable { app.swipeUp() }   // on screen, not only in the list
        XCTAssertTrue(row.waitForExistence(timeout: 10)); row.press(forDuration: 1.2)
        let add = app.buttons["Add this book"].firstMatch
        if !add.waitForExistence(timeout: 5) { row.press(forDuration: 1.2) }   // a slow runner can miss the first press
        add.tap()
        XCTAssertTrue(app.textFields["Book title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["Book title"].value as? String, "The Man Who Solved the Market")
        sleep(1)
        saveTo("summarize-goodreads", XCUIScreen.main.screenshot())
    }

    /// Your reading at the bottom of the library: the counts, and Goodreads books by year.
    func testReadingStats() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "home"]
        app.launch()
        let header = app.staticTexts["Your reading"].firstMatch
        for _ in 0..<8 where !header.isHittable { app.swipeUp() }
        XCTAssertTrue(header.waitForExistence(timeout: 10))
        app.swipeUp(); sleep(1)
        saveTo("reading-stats", XCUIScreen.main.screenshot())
    }

    /// Add a book offers Import Kindle or Readwise highlights, which opens the file picker (nothing is picked).
    func testKindleImport() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library", "UITEST_SIGNED_IN"]
        app.launch()
        let row = app.staticTexts["The Man Who Solved the Market"].firstMatch
        for _ in 0..<5 where !row.isHittable { app.swipeUp() }   // on screen, not only in the list
        XCTAssertTrue(row.waitForExistence(timeout: 10)); row.press(forDuration: 1.2)
        let add = app.buttons["Add this book"].firstMatch
        if !add.waitForExistence(timeout: 5) { row.press(forDuration: 1.2) }   // a slow runner can miss the first press
        add.tap()
        let kindle = app.buttons["Import Kindle or Readwise highlights"].firstMatch
        for _ in 0..<3 where !kindle.isHittable { app.swipeUp() }
        XCTAssertTrue(kindle.waitForExistence(timeout: 5))
        sleep(1)
        saveTo("kindle-import", XCUIScreen.main.screenshot())
    }

    /// Add a book can keep a PDF word for word instead of summarizing each chapter.
    func testImportWordForWord() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library", "-kernel.importSummarize", "NO"]
        app.launch()
        let row = app.staticTexts["The Man Who Solved the Market"].firstMatch
        for _ in 0..<5 where !row.isHittable { app.swipeUp() }   // on screen, not only in the list
        XCTAssertTrue(row.waitForExistence(timeout: 10)); row.press(forDuration: 1.2)
        let add = app.buttons["Add this book"].firstMatch
        if !add.waitForExistence(timeout: 5) { row.press(forDuration: 1.2) }   // a slow runner can miss the first press
        add.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'A PDF or EPUB without DRM becomes an audiobook'")).firstMatch.waitForExistence(timeout: 5))
        sleep(1)
        saveTo("import-word-for-word", XCUIScreen.main.screenshot())
    }

    /// Continue my book (Siri): the library opens the book you are partway through. Silent in screenshot runs.
    func testContinueMyBook() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "home", "UITEST_CONTINUE"]
        app.launch()
        XCTAssertTrue(app.staticTexts["The Art of War"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["More"].firstMatch.waitForExistence(timeout: 10), "opens the book itself, from any tab")
        sleep(2)
        saveTo("continue-my-book", XCUIScreen.main.screenshot())
    }

    /// The command palette (⌘K on a Mac or an iPad keyboard), opened at launch for the shot, filtered to one book.
    func testCommandPalette() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library", "UITEST_PALETTE"]
        app.launch()
        let field = app.textFields["Find a book or action"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        sleep(1)
        saveTo("palette", XCUIScreen.main.screenshot())
        field.tap()
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 10)   // CI's first keyboard is slow to come up; a Mac's own keyboard shows none, so not asserted
        field.typeText("data")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Data Science'")).firstMatch.waitForExistence(timeout: 15))
        saveTo("palette-typed", XCUIScreen.main.screenshot())
        field.typeText("zzq")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Nothing matches'")).firstMatch.waitForExistence(timeout: 15))
        saveTo("palette-none", XCUIScreen.main.screenshot())
    }

    /// Storage: what is kept on this device, opened from Settings > Data.
    func testStorage() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "UITEST_ACCOUNT", "-UITEST_PAGE", "Data", "-kernel.onboarded", "YES", "-kernel.tab", "library"]
        app.launch()
        let open = app.buttons["Storage on this device"].firstMatch
        for _ in 0..<6 where !open.isHittable { app.swipeUp() }
        XCTAssertTrue(open.waitForExistence(timeout: 10)); open.tap()
        XCTAssertTrue(app.staticTexts["Storage"].waitForExistence(timeout: 5))
        sleep(1)
        saveTo("storage", XCUIScreen.main.screenshot())
    }

    /// Sleep timer set to 15 minutes from the player bar menu: the menu then says when it pauses and that a shake adds ten. Never presses Play.
    func testSleepNote() {
        let app = XCUIApplication()
        app.launchArguments += ["-kernel.onboarded", "YES", "-kernel.tab", "library", "UITEST_PLAYER"]
        app.launch()
        let speed = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Speed'")).firstMatch
        XCTAssertTrue(speed.waitForExistence(timeout: 15)); speed.tap()
        let timer = app.buttons["Sleep timer"].firstMatch
        XCTAssertTrue(timer.waitForExistence(timeout: 5)); timer.tap()
        let fifteen = app.buttons["15 min"].firstMatch
        XCTAssertTrue(fifteen.waitForExistence(timeout: 5)); fifteen.tap()
        sleep(1); speed.tap()
        sleep(1)
        saveTo("sleep-note", XCUIScreen.main.screenshot())
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Shake for ten more'")).firstMatch.exists)
    }

    /// The largest accessibility text size: the library, a book and a chapter should wrap, never clip.
    func testLargestText() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        sleep(6)
        saveTo("ax-library", XCUIScreen.main.screenshot())
        let book = app.buttons.matching(NSPredicate(format: "label CONTAINS 'The Art of War'")).firstMatch
        XCTAssertTrue(book.waitForExistence(timeout: 10)); book.tap()
        sleep(3)
        saveTo("ax-book", XCUIScreen.main.screenshot())
        let chapter = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Laying Plans'")).firstMatch
        for _ in 0..<6 where !chapter.isHittable { app.swipeUp() }
        if chapter.waitForExistence(timeout: 10) { chapter.tap(); sleep(3); saveTo("ax-chapter", XCUIScreen.main.screenshot()) }
    }

    /// The interface in French: the library and Home, with the books themselves left as written.
    func testFrench() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Bibliothèque"].waitForExistence(timeout: 10))
        sleep(3)
        saveTo("fr-library", XCUIScreen.main.screenshot())
        let home = app.tabBars.buttons["Accueil"].firstMatch
        XCTAssertTrue(home.waitForExistence(timeout: 5)); home.tap()
        XCTAssertTrue(app.staticTexts["Votre lecture"].waitForExistence(timeout: 5))
        saveTo("fr-home", XCUIScreen.main.screenshot())
    }

    /// First run, last page: Goodreads is one of the three ways in, and opens Goodreads' own sign-in. Types nothing.
    func testOnboardingGoodreads() {
        let app = XCUIApplication()
        app.launchArguments += ["-kernel.onboarded", "NO"]
        app.launch()
        let next = app.buttons["Next"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 15)); sleep(3); next.tap(); sleep(1)   // the splash lifts off first
        app.buttons["Next"].firstMatch.tap(); sleep(1)
        saveTo("onboard-goodreads", XCUIScreen.main.screenshot())
        let gr = app.buttons["Bring my Goodreads shelves"].firstMatch
        XCTAssertTrue(gr.exists); gr.tap()
        sleep(5)
        saveTo("onboard-goodreads-sheet", XCUIScreen.main.screenshot())
    }

    /// Account, signed in (mocked): profile, Listening, Goodreads, Notifications, Data, then credentials.
    func testAccountSections() {
        executionTimeAllowance = 360   // five launches, each up to 40 seconds on a busy cloud Mac
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "UITEST_ACCOUNT", "UITEST_ERRORLOG", "-kernel.onboarded", "YES", "-kernel.tab", "library"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Listening"].waitForExistence(timeout: 10))
        sleep(1)
        saveTo("settings", XCUIScreen.main.screenshot())
        let sepia = app.buttons["Sepia"].firstMatch
        for _ in 0..<4 where !sepia.isHittable { app.swipeUp() }
        sepia.tap()
        XCTAssertTrue(sepia.isSelected, "tapping a page should wear it")
        sleep(1)
        saveTo("settings-looks", XCUIScreen.main.screenshot())
        app.buttons["Auto"].firstMatch.tap()
        for (page, proof) in [("Data", "Export everything"), ("Notifications", "Weekly recap"), ("Goodreads", "Sign in to Goodreads"), ("Account", "Delete account")] {
            app.terminate()
            app.launchArguments += ["-UITEST_PAGE", page]
            app.launch()
            let row = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", proof)).firstMatch
            sleep(2)
            saveTo("settings-\(page.lowercased())", XCUIScreen.main.screenshot())
            for _ in 0..<4 where !row.exists { app.swipeUp() }
            XCTAssertTrue(row.waitForExistence(timeout: 10), "\(page) should show \(proof)")
        }
    }

    /// The rows open their pages and Back returns to the menu.
    func testSettingsRows() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "UITEST_ACCOUNT", "-kernel.onboarded", "YES", "-kernel.tab", "library"]
        app.launch()
        for page in ["Goodreads", "Notifications", "Data"] {
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", page)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 10)); row.tap()
            XCTAssertTrue(app.navigationBars[page].waitForExistence(timeout: 5), "\(page) should open")
            app.navigationBars[page].buttons.firstMatch.tap()
        }
        XCTAssertTrue(app.staticTexts["Listening"].waitForExistence(timeout: 5))
    }

    /// Reading with no audio: scroll a chapter, wait, go back, and the chapter offers Resume. Never presses Play.
    func testReadingPlace() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library", "-kernel.show", "all"]   // another walk may have left a filter on
        app.launch()
        let find = app.searchFields.firstMatch
        XCTAssertTrue(find.waitForExistence(timeout: 15)); find.tap(); find.typeText("Feng")
        let book = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Good Feng Shui'")).firstMatch
        XCTAssertTrue(book.waitForExistence(timeout: 5)); book.tap()
        sleep(2); saveTo("reading-book", XCUIScreen.main.screenshot())
        let ch = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS ' min'")).element(boundBy: 2)
        XCTAssertTrue(ch.waitForExistence(timeout: 10)); ch.tap()
        sleep(2); app.swipeUp(); app.swipeUp(); sleep(4)
        saveTo("reading-scrolled", XCUIScreen.main.screenshot())
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Resume'")).firstMatch.waitForExistence(timeout: 5), "reading should have saved a place")
        saveTo("reading-resume", XCUIScreen.main.screenshot())
    }

    /// Sepia from Account > Appearance: the chapter reader on warm paper, even with the system in dark mode.
    func testSepia() { readerShot("sepia") }

    /// Black from Account > Appearance: the reader on true black, for OLED screens.
    func testBlack() { readerShot("black") }

    private func readerShot(_ theme: String) {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library", "-spine-theme", theme, "-kernel.show", "all"]
        app.launch()
        let find = app.searchFields.firstMatch
        XCTAssertTrue(find.waitForExistence(timeout: 15)); find.tap(); find.typeText("Feng")
        let book = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Good Feng Shui'")).firstMatch
        XCTAssertTrue(book.waitForExistence(timeout: 5)); book.tap()
        let ch = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS ' min'")).element(boundBy: 2)
        XCTAssertTrue(ch.waitForExistence(timeout: 10)); ch.tap()
        sleep(2)
        saveTo("\(theme)-chapter", XCUIScreen.main.screenshot())
    }

    /// Connections: long-press a highlight, and the same idea elsewhere in your books comes up. Never presses Play.
    func testConnections() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "home"]
        app.launch()
        let open = app.buttons["Highlights"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 15)); open.tap()
        let line = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Gephi'")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 5)); line.press(forDuration: 1.2)
        let item = app.buttons["Connections"].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 5)); item.tap()
        XCTAssertTrue(app.staticTexts["Also in your books"].waitForExistence(timeout: 30) || app.staticTexts["Nothing close in your other books yet."].exists)
        sleep(1)
        saveTo("connections", XCUIScreen.main.screenshot())
    }

    /// The Home Screen widgets (Continue, and Continue with the week), drawn in the app at their real sizes.
    func testWidgets() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "UITEST_WIDGETS", "-kernel.onboarded", "YES", "-kernel.tab", "library"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Continue"].firstMatch.waitForExistence(timeout: 10))
        sleep(1)
        saveTo("widgets", XCUIScreen.main.screenshot())
    }

    /// Share to Kernel: the sheet Safari shows, drawn in the app (a test cannot open another app's share sheet).
    func testShareSheet() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "UITEST_SHARE", "-kernel.onboarded", "YES", "-kernel.tab", "library"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Save to Kernel"].waitForExistence(timeout: 10))
        sleep(1)
        saveTo("share-sheet", XCUIScreen.main.screenshot())
    }

    /// Mark Read on Goodreads: the book's own Goodreads page inside Kernel, where Goodreads' button does the marking.
    func testGoodreadsBookPage() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "UITEST_GOODREADS_PAGE", "-kernel.onboarded", "YES", "-kernel.tab", "library"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Goodreads"].waitForExistence(timeout: 10))
        sleep(6)   // the page loads from goodreads.com
        saveTo("goodreads-book", XCUIScreen.main.screenshot())
    }

    /// Key ideas on a book, then a chapter's "In short" and a quiz answered once. All from the summary's own text.
    func testStudy() {
        let app = XCUIApplication()
        app.launchArguments += ["UITEST_SNAPSHOT", "-kernel.onboarded", "YES", "-kernel.tab", "library", "-kernel.show", "all"]
        app.launch()
        let find = app.searchFields.firstMatch
        XCTAssertTrue(find.waitForExistence(timeout: 15)); find.tap(); find.typeText("Feng")
        let book = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Good Feng Shui'")).firstMatch
        XCTAssertTrue(book.waitForExistence(timeout: 5)); book.tap()
        XCTAssertTrue(app.staticTexts["Key ideas"].waitForExistence(timeout: 10) || app.staticTexts["KEY IDEAS"].exists)
        sleep(1); saveTo("key-ideas", XCUIScreen.main.screenshot())
        let ch = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Chapter 1:'")).firstMatch
        for _ in 0..<4 where !ch.isHittable { app.swipeUp() }
        ch.tap(); sleep(2)
        let quiz = app.buttons["Quiz me"].firstMatch
        for _ in 0..<40 where !quiz.isHittable { app.swipeUp(velocity: .fast) }
        saveTo("chapter-bottom", XCUIScreen.main.screenshot())
        XCTAssertTrue(quiz.waitForExistence(timeout: 5)); quiz.tap(); sleep(1)
        app.swipeUp(); sleep(1)
        saveTo("chapter-end", XCUIScreen.main.screenshot())
    }
}
