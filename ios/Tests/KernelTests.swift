import XCTest
@testable import Kernel

/// The app's pure rules, the same ones the web tests pin in *.test.js: chapters, the notes split into lines,
/// highlights merging, the offline catch-up, Kindle clippings, Today's five, durations and the morning line.
final class KernelTests: XCTestCase {
    func testChaptersPreferTopHeadings() {
        let md = "# Book\n\n# One\nA\n\n# Two\nB\n\n## Inner\nC"
        XCTAssertEqual(parseChapters(md).map(\.title), ["One", "Two"])   // a bare leading title is not a chapter
        XCTAssertEqual(parseChapters("# Only\n\n## A\nx\n## B\ny").map(\.title), ["A", "B"])
        XCTAssertEqual(parseChapters("no headings").map(\.title), ["Whole book"])
        XCTAssertTrue(parseChapters("  \n").isEmpty)
    }

    func testFindLineAndSnippet() {
        let f = findLine("# One\n\nNothing here.\n\n# Two\n\nThe kernel of the idea.", "kernel")
        XCTAssertEqual(f?.ch, 1)
        XCTAssertTrue(snippet(f?.text ?? "", "kernel").contains("kernel"))
        XCTAssertNil(findLine("# One\n\ntext", "absent"))
    }

    func testBlocksSplitParagraphsAndLists() {
        let lines = Speaker.blocks("First line\nsame paragraph.\n\n- a point\n- another\n\n---\n\n## Heading")
        XCTAssertEqual(lines.count, 4)
        XCTAssertEqual(lines.first?.line, "First line same paragraph.")
    }

    /// The same pages and answer as the reflow test in epub.test.js.
    func testReflow() {
        let page = { (n: Int, body: String) in "\(n) THE BOOK\n\(body)" }
        XCTAssertEqual(Ebook.reflow([
            page(1, "The first line of the page runs the full width here\nand the second one ends with a bro-\nken word. Short end."),
            page(2, "# not a heading, only a note that runs the full width\nand this sentence carries on over the page to the next"),
            page(3, "one, where it stops.\n3"),
        ]), "The first line of the page runs the full width here and the second one ends with a broken word. Short end.\n\nnot a heading, only a note that runs the full width and this sentence carries on over the page to the next one, where it stops.")
    }

    /// The same cases as unspoken() in epub.test.js.
    func testContentsAndCopyrightAreNotRead() {
        let long = String(repeating: "This paragraph is long enough to count as a real section of the book, with plenty of words in it. ", count: 3)
        let says = { (x: String) in Ebook.unspoken(x, Ebook.section(x)) }
        XCTAssertTrue(says("<body><h1>My Book</h1><ol>\(String(repeating: "<li><a href=\"a.xhtml#b\">A chapter with a long name</a></li>", count: 20))</ol></body>"))
        XCTAssertTrue(says("<body><p>\(long)</p><p>Copyright © 2025. All rights reserved.</p></body>"))
        XCTAssertFalse(says("<body><h1>One</h1><p>\(long)<a href=\"n.xhtml\">See note 1</a></p></body>"))
    }

    /// The same cases as clean() in epub.test.js.
    func testCleanKeepsRealText() {
        let body = "This line of body text runs the full width of a page\nand so does the second line of body text on this page"
        let heads = Ebook.reflow(["Chapter 1", "Chapter 2", "Chapter 3"].map { "\($0)\n\(body)" })
        for h in ["Chapter 1", "Chapter 2", "Chapter 3"] { XCTAssertTrue(heads.contains(h), h) }
        XCTAssertTrue(Ebook.reflow(["\(body)\nin the spring of the year", "1945.\n\(body)", body + " x"]).contains("1945."))
        let out = Ebook.reflow([12, 13, 14, 15].map { "\($0 % 2 == 1 ? "THE CHAPTER \($0)" : "\($0) THE BOOK")\n\(body)" })
        let mixed = Ebook.reflow([14, 15, 16, 17].map { "\($0 % 2 == 1 ? "Objects \($0)" : "\($0) Chapter 2")\n\(body)" })
        XCTAssertFalse(mixed.contains("Chapter 2"), mixed)
        let front = Ebook.reflow(["xiv Foreword", "Foreword xv", "xvi Foreword", "Foreword xvii"].enumerated().map { "\($1)\n\(body) \($0)a" })
        XCTAssertFalse(front.contains("Foreword"), front)
        XCTAssertTrue(Ebook.reflow(["i am the first line\n\(body)", "\(body) b", "\(body) c"]).contains("i am the first line"))
        XCTAssertFalse(out.contains("THE CHAPTER") || out.contains("THE BOOK") || out.contains("14"), out)
    }
    func testWholeBookSearchAndMarks() {
        let long = (0..<30).map { "Sentence number \($0) fills the paragraph with a fair few words." }.joined(separator: " ")
        let md = "# Book\n\n## One\n\n\(long)\n\nThe needle is here.\n\n## Two\n\nMore text."
        let f = findLine(md, "needle", full: true)
        XCTAssertEqual(f.map { Speaker.passages(parseChapters(md)[$0.ch].text)[$0.line].line }, "The needle is here.")
        XCTAssertEqual(Kindle.marks(md, ["More text.", "old"], have: [.init(ch: 0, text: "old")]), [.init(ch: 1, text: "More text.")])
    }

    /// The same rule as passages() in listen.js.
    func testPassages() {
        let s = String(repeating: "A sentence of a fair length, to add up to a passage worth cutting somewhere. ", count: 12).trimmingCharacters(in: .whitespaces)
        let out = Speaker.passages("## One\n\nShort.\n\n\(s)").map(\.line)
        XCTAssertEqual(Array(out.prefix(2)), ["One", "Short."])
        XCTAssertTrue(out.count > 4 && out.dropFirst(2).allSatisfy { $0.count <= 400 && $0.hasSuffix(".") })
        XCTAssertEqual(out.dropFirst(2).joined(separator: " "), s)
    }

    func testJumpBySeconds() {
        let sizes = [100, 300, 300]
        XCTAssertEqual(Speaker.move(sizes, line: 1, at: 50, by: 275).map { [$0.line, $0.at] }, [2, 25])
        XCTAssertEqual(Speaker.move(sizes, line: 0, at: 10, by: -275).map { [$0.line, $0.at] }, [0, 0])
        XCTAssertNil(Speaker.move(sizes, line: 2, at: 200, by: 550))
        XCTAssertEqual(Speaker.wordStart("one two three", 6), 4)
    }

    /// A picked voice moves to its better download, matched by the name without the quality.
    func testVoiceNameDropsTheQuality() {
        XCTAssertEqual(["Samantha", "Samantha (Enhanced)", "Ava (Premium)"].map(Speaker.voiceName), ["Samantha", "Samantha", "Ava"])
        let voices = Speaker.deviceVoices()
        XCTAssertEqual(Set(voices.map { "\($0.language) \(Speaker.voiceName($0.name))" }).count, voices.count)   // one copy of each
    }

    func testMarksMergeKeepsBothSidesAndHonoursRemovals() {
        typealias M = ListenState.Mark
        let base = [M(ch: 0, text: "a")], local = [M(ch: 0, text: "a"), M(ch: 1, text: "b")], server = [M(ch: 2, text: "c")]
        let merged = ListenState.merge(base: base, local: local, server: server)
        XCTAssertEqual(Set(merged), [M(ch: 1, text: "b"), M(ch: 2, text: "c")])   // "a" was removed on the other device
    }

    /// A library refresh brings another device's highlight while the book is loaded: the next save must keep it.
    func testRefreshKeepsAnotherDevicesHighlight() {
        typealias M = ListenState.Mark
        let a = M(ch: 0, text: "a"), b = M(ch: 0, text: "b"), s = Speaker.shared
        let entry = SummaryEntry(rowID: nil, slug: "rebase-test", title: "T", content: "# One\nx", updatedAt: "v",
                                 listen: ListenState(for: "v", chapters: [:], pos: .init(ch: 0, line: 0), marks: [a]), cover: nil, shareToken: nil)
        s.load(slug: entry.slug, chapters: parseChapters(entry.content), entry: entry) { $0.marks ?? [] }
        defer { s.unload() }
        s.rebase(from: [a], to: [a, b])
        XCTAssertEqual(s.marks, [a, b])
        XCTAssertEqual(ListenState.merge(base: [a, b], local: s.marks, server: [a, b]), [a, b])
        // A save sent with a and b comes back with d from another device, after c was marked here: all four stay.
        let c = M(ch: 0, text: "c"), d = M(ch: 0, text: "d")
        s.rebase(from: [], to: [c])
        s.rebase(from: [a, b], to: [a, b, d])
        XCTAssertEqual(s.marks, [a, b, c, d])
    }

    func testCatchUpLetsTheLaterPlaceWin() {
        let mine = ListenState(for: "v1", chapters: [:], pos: .init(ch: 2, line: 0, at: 1000), marks: [.init(ch: 0, text: "a")])
        let theirs = ListenState(for: "v1", chapters: [:], pos: .init(ch: 5, line: 3, at: 2000), marks: [.init(ch: 1, text: "b")])
        let out = ListenState.catchUp(mine, server: theirs)
        XCTAssertEqual(out.pos.ch, 5); XCTAssertEqual(out.marks?.count, 2)
        XCTAssertEqual(ListenState.catchUp(theirs, server: mine).pos.ch, 5)
        let edited = ListenState(for: "v0", chapters: [:], pos: .init(ch: 9, line: 0, at: 9999))
        XCTAssertEqual(ListenState.catchUp(mine, server: edited).pos.ch, 2)   // the text changed since: keep ours
    }

    /// Continue my book opens the book listened to last, not the first by title.
    func testLatestPlaceComesFirst() {
        func e(_ t: String, ch: Int, at: Double?) -> SummaryEntry {
            SummaryEntry(rowID: nil, slug: t, title: t, content: "", updatedAt: "v", listen: ListenState(for: "v", chapters: [:], pos: .init(ch: ch, line: 0, at: at)), cover: nil, shareToken: nil)
        }
        XCTAssertEqual([e("A", ch: 1, at: nil), e("B", ch: 1, at: 1000), e("C", ch: 1, at: 2000), e("D", ch: 0, at: 3000)].going.map(\.title), ["C", "B", "A"])
    }

    func testFinishedBookLeavesCurrentlyReading() {
        func e(_ t: String, ch: Int, done: Bool) -> SummaryEntry {
            SummaryEntry(rowID: nil, slug: t, title: t, content: "", updatedAt: "v", listen: ListenState(for: "v", chapters: [:], pos: .init(ch: ch, line: 0)), cover: nil, shareToken: nil, notes: done ? ["finished": "2026-12-13"] : nil)
        }
        let reading = e("A", ch: 3, done: false), done = e("B", ch: 3, done: true), fresh = e("C", ch: 0, done: false), doneUnplayed = e("D", ch: 0, done: true)
        let all = [done, reading, fresh, doneUnplayed]
        let kept = { (show: String) in all.filter { Topics.keep(show, $0) }.map(\.title) }
        XCTAssertEqual(kept("started"), ["A"]); XCTAssertEqual(kept("new"), ["C"]); XCTAssertEqual(kept("finished"), ["B", "D"]); XCTAssertEqual(kept("all").count, 4)
        XCTAssertEqual(Topics.filters(all).map { "\($0.tag) \($0.count)" }, ["all 4", "started 1", "new 1", "finished 2"])
        XCTAssertEqual(Topics.filters([fresh]).map(\.tag), ["all"])   // "Not started" would be the whole shelf, so it is not offered
        var some = reading; some.notes = ["partial": "1", "missing": "Chapter 2: Two\n\n Chapter 3 "]
        XCTAssertEqual(some.missing, ["Chapter 2: Two", "Chapter 3"]); some.notes?["partial"] = nil; XCTAssertEqual(some.missing, [])
        var gappy = reading; gappy.notes = ["partial": "1"]   // chapters missing: under Partly added, and still In progress
        XCTAssertEqual(Topics.filters([gappy, fresh]).map { "\($0.tag) \($0.count)" }, ["all 2", "started 1", "new 1", "partial 1"])
        XCTAssertEqual(all.sorted(by: "title").first?.title, "A")
        XCTAssertNil(reading.due)
        var dated = reading; dated.notes = ["due": "2027-01-05"]   // set on the web; the day, not the time
        XCTAssertEqual(Calendar.current.dateComponents([.month, .day], from: dated.due!).day, 5)
        XCTAssertEqual(Topics.filters([dated, fresh]).map { "\($0.tag) \($0.count)" }, ["all 2", "started 1", "new 1", "due 1"])   // under Checked out
        let gr = ["How AI Thinks: A Guide", "Fiend"].map { DataStore.GoodreadsBook(title: $0, author: "", cover: nil, url: nil, readAt: nil, rating: nil) }
        XCTAssertEqual(DataStore.without(["How AI Thinks"], gr).map(\.title), ["Fiend"])
        XCTAssertEqual(DataStore.without([], gr).count, 2)
    }

    /// The same cases as due.test.js.
    func testDueCalendar() {
        func file(_ id: String, _ title: String, due: String?) -> String? {
            SummaryEntry(rowID: id, slug: "s", title: title, content: "", updatedAt: "v", listen: nil, cover: nil, shareToken: nil, notes: due.map { ["due": $0] })
                .dueCalendar(now: ISO8601DateFormatter().date(from: "2026-12-22T10:20:30Z")!)
        }
        XCTAssertNil(file("r1", "T", due: nil))
        let lines = file("r1", "Sun, Moon; Stars", due: "2027-01-05")!.components(separatedBy: "\r\n")
        XCTAssertEqual(lines.first, "BEGIN:VCALENDAR"); XCTAssertEqual(Array(lines.suffix(2)), ["END:VCALENDAR", ""])
        for l in ["DTSTART;VALUE=DATE:20270105", "DTSTAMP:20261222T102030Z", "UID:due-r1@kernel.jaybulb.com", #"SUMMARY:Due back: Sun\, Moon\; Stars"#] { XCTAssertTrue(lines.contains(l), l) }
        let title = String(repeating: "A very long book title ", count: 8).trimmingCharacters(in: .whitespaces), long = file("r2", title, due: "2027-01-05")!
        XCTAssertTrue(long.components(separatedBy: "\r\n").allSatisfy { $0.count <= 75 })
        XCTAssertTrue(long.replacingOccurrences(of: "\r\n ", with: "").contains("SUMMARY:Due back: \(title)\r\n"))
    }

    func testKindleClippings() {
        let text = "The Book (Jane Doe)\r\n- Your Highlight on page 3 | Location 40-41\r\n\r\nA line worth keeping.\r\n==========\r\nThe Book (Jane Doe)\r\n- Your Note on page 4\r\n\r\nmy note\r\n==========\r\n"
        let books = Kindle.parse(text)
        XCTAssertEqual(books.first?.title, "The Book")
        XCTAssertEqual(books.first?.author, "Jane Doe")
        XCTAssertTrue(books.first?.lines.contains("A line worth keeping.") ?? false)
    }

    @MainActor func testFreePlanHoldsThreeBooks() {
        XCTAssertTrue(DataStore.fits(2, pro: false)); XCTAssertFalse(DataStore.fits(3, pro: false))
        XCTAssertFalse(DataStore.fits(40, pro: false)); XCTAssertTrue(DataStore.fits(40, pro: true))   // a bigger shelf stays, it just stops growing
    }

    func testDailyFiveIsStableForADay() {
        let items = (0..<20).map { "line \($0)" }
        let a = dailyFive(items, text: { $0 }, day: "2026-10-29"), b = dailyFive(items, text: { $0 }, day: "2026-10-29")
        XCTAssertEqual(a, b); XCTAssertEqual(a.count, 5)
        XCTAssertNotEqual(a, dailyFive(items, text: { $0 }, day: "2026-10-30"))
    }

    func testDurations() {
        XCTAssertEqual(duration(45), "45 min"); XCTAssertEqual(duration(120), "2 hr"); XCTAssertEqual(duration(261), "4 hr 21 min")
        XCTAssertEqual(minutes(""), 1); XCTAssertEqual(minutes(String(repeating: "a", count: 11000)), 10)
    }

    func testArticleKeepsProseAndDropsChrome() {
        let html = "<html><nav><p>Home About Contact and some other links that are long enough to count</p></nav><script>var p = '<p>no</p>'</script><article><p>Short.</p><p>The first real paragraph of the article, long enough to be prose and kept.</p><p>A second paragraph with <a href='#'>a link</a> &amp; an entity, also long enough.</p></article><footer><p>Copyright notice that is long enough to pass the bar for prose here.</p></footer></html>"
        XCTAssertEqual(Inbox.article(fromHTML: html), ["The first real paragraph of the article, long enough to be prose and kept.", "A second paragraph with a link & an entity, also long enough."])
    }

    func testStudyAidsFromTheSummaryItself() {
        let book = "# One\n\nHabits are the **compound interest** of self-improvement, small changes adding up over the years.\n\n## Key takeaways\n- Small habits compound into remarkable results over time.\n- Focus on systems rather than goals for lasting change.\n\n# Two\n\nThe **habit loop** has four parts: cue, craving, response and reward, and each can be designed.\n\nEnvironment shapes behavior more than motivation does, so design the space around you.\n\n# Three\n\nMake good habits obvious with an **implementation intention** that names a time and place for the action."
        let ideas = Study.keyIdeas(book)
        XCTAssertEqual(ideas.first, "Small habits compound into remarkable results over time.")
        XCTAssertTrue(ideas[1].hasPrefix("The habit loop has four parts"))
        XCTAssertEqual(ideas.count, 3)
        XCTAssertEqual(Study.recap("# Two\n\nThe habit loop has four parts, and each one can be designed on purpose.\n\nEnvironment shapes behavior more than motivation does. Design the space around you and the habit follows."),
                       ["Environment shapes behavior more than motivation does.", "Design the space around you and the habit follows."])
        let qs = Study.quiz(book, book: book)
        XCTAssertEqual(qs.count, 3)
        XCTAssertTrue(qs[0].question.contains("_____") && !qs[0].question.contains("compound interest"))
        XCTAssertTrue(qs.allSatisfy { $0.choices.count == 3 && $0.choices.contains($0.answer) })
        XCTAssertEqual(Study.quiz(book, book: book), qs)
        let labels = "# L\n\n- **Practical application**: readers learn not just what to do but also why behind the advice given here.\n\n**Good Fengshui** is designed to introduce readers to practical principles. The core philosophy emphasizes:\n\nA **flying star** chart maps how energy moves through a home across the years and the seasons alike."
        XCTAssertEqual(Study.quiz(labels, book: labels + "\n**One** **Two**").map(\.answer), ["Practical application", "flying star"])
    }

    func testMorningLineIsReadable() {
        let content = "# Title\n\nShort.\n\n" + String(repeating: "A long readable paragraph with words. ", count: 10)
        let line = Nudge.line(from: content)
        XCTAssertNotNil(line); XCTAssertLessThanOrEqual(line?.count ?? 999, 171); XCTAssertFalse(line?.hasPrefix("#") ?? true)
    }

    /// Pages the Goodreads app would grab after a sign-in are loaded by Kernel; the sign-in steps are left alone.
    /// The plans wait until a chapter has been heard: a refused voice line alone opens nothing.
    @MainActor
    func testProOfferWaitsForAChapter() {
        let d = UserDefaults(suiteName: "pro-offer-test")!
        d.removePersistentDomain(forName: "pro-offer-test")
        let offer = ProOffer(defaults: d), day = 86_400.0, now = Date(timeIntervalSince1970: 1_800_000_000)
        offer.chapterHeard(now: now); XCTAssertFalse(offer.show, "nobody has been refused a natural voice yet")
        offer.answered(402); XCTAssertFalse(offer.show, "not on the first line")
        offer.answered(429); XCTAssertEqual(offer.unlocked, false)   // a limit is not an answer
        offer.chapterHeard(now: now); XCTAssertTrue(offer.show)
        offer.show = false
        offer.chapterHeard(now: now + day / 2); XCTAssertFalse(offer.show, "once a day at most")
        offer.chapterHeard(now: now + day * 1.5); XCTAssertTrue(offer.show)
        offer.show = false
        XCTAssertEqual(ProOffer(defaults: d).unlocked, false)        // kept for the next launch
        offer.answered(200); offer.chapterHeard(now: now + day * 9); XCTAssertFalse(offer.show, "they have the voices")
    }

    func testGoodreadsStaysInKernel() {
        let ours = { (u: String, m: String?) in Goodreads.claimedByTheirApp(URL(string: u)!, method: m) }
        XCTAssertTrue(ours("https://www.goodreads.com/", "GET"))
        XCTAssertTrue(ours("https://goodreads.com/book/show/1", nil))
        for u in ["https://www.goodreads.com/user/sign_in", "https://www.goodreads.com/ap/signin?x=1", "https://www.goodreads.com/ap/3p_callback", "https://www.amazon.com/", "https://notgoodreads.com/"] { XCTAssertFalse(ours(u, "GET"), u) }
        XCTAssertFalse(ours("https://www.goodreads.com/", "POST"))
    }
}
