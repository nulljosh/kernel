import SwiftUI

struct LibraryView: View {
    @State private var store = DataStore.shared
    @Environment(\.openWindow) private var openWindow
    @State private var auth = AuthStore()
    @AppStorage("spine-theme") private var theme: String = "system"
    @State private var showAddPages = false
    @State private var openSlug: String?
    @State private var showAccount = false
    @State private var query = ""
    @State private var meaning: [Meaning.Hit] = []
    @AppStorage("kernel.sort") private var sort = "recent"   // recent, title, progress, short; same keys as the web
    @AppStorage("kernel.show") private var show = "all"      // see Topics.keep
    @AppStorage("kernel.covers") private var covers = true   // iPhone and iPad: a grid of covers, or a list
    @State private var openShelves: Set<String> = ["Currently reading"]
    @State private var showSample = false
    @State private var selected: String?   // Mac: the book in the chapters column
    @State private var chapter: Int?        // Mac: the chapter in the text column
    @AppStorage("kernel.onboarded") private var onboarded = false
    @State private var showOnboarding = false
    @State private var addNext = false   // picked Add your own book on the first run: open it once signed in
    /// False while the launch splash is on screen, so the first-run pages wait for it.
    var splashDone = true
    var speaker = Speaker.shared
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var tab = UserDefaults.standard.string(forKey: "kernel.tab") ?? "home"   // `-kernel.tab library` for the UI tests
    /// iPhone: Home, Library and Settings as tabs. iPad and Mac show the books down the side.
    private var tabbed: Bool { sizeClass == .compact }
    #else
    private let tabbed = false
    #endif

    var body: some View {
        Group {
            #if os(macOS)
            // Mac: the books down the side, the chapters and their text fill the rest of the window.
            NavigationSplitView {
                list
                    .navigationSplitViewColumnWidth(min: 280, ideal: 340, max: 520)
                    .navigationTitle("Library")
                    .toolbar { accountButton }.highlights(store)
            } content: {
                if let slug = selected {
                    SummaryDetailView(slug: slug, store: store, chapter: $chapter, find: query).id(slug)
                        .navigationSplitViewColumnWidth(min: 280, ideal: 360, max: 560)
                } else {
                    ContentUnavailableView("Pick a book", systemImage: "books.vertical", description: Text("Its chapters open here."))
                        .navigationTitle("Library")
                }
            } detail: {
                if let slug = selected, let ch = chapter {
                    ChapterView(index: ch, store: store).id("\(slug)/\(ch)")
                } else {
                    ContentUnavailableView("Pick a chapter", systemImage: "text.book.closed", description: Text("Read it here, or press play to listen."))
                }
            }
            .onChange(of: selected) { _, _ in chapter = nil }
            #else
            if sizeClass == .regular {
                // iPad: the books down the side, a picked book (and its chapters) in the detail column.
                // ponytail: two columns, not three; the chapter pushes inside the book column.
                NavigationSplitView {
                    iosList.navigationSplitViewColumnWidth(min: 300, ideal: 360, max: 460)
                } detail: {
                    NavigationStack { home }
                }
            } else {
                TabView(selection: $tab) {
                    page("home") {
                        NavigationStack {
                            home.navigationTitle("Home").toolbar { addButton }.highlights(store)
                        }
                    }
                    .tabItem { Label("Home", systemImage: "house") }
                    page("library") { NavigationStack { iosList } }
                        .tabItem { Label("Library", systemImage: "books.vertical") }
                    // Built fresh on each visit, and for each account: a typed password or DELETE never waits there.
                    // The clear ground stays: a tab whose content is empty is left out of the bar altogether.
                    page("settings") { ZStack { Color.clear; if tab == "settings" { AccountView(auth: auth, store: store, inTab: true).id(auth.user?.id) } } }
                        .tabItem { Label("Settings", systemImage: "gearshape") }
                }
            }
            #endif
        }
        .sheet(isPresented: $showAccount) { AccountView(auth: auth, store: store) }
        // Signing in from the first-run pages or the Sign in button lands on your summaries, not on Settings.
        .onChange(of: auth.isSignedIn) { was, now in
            guard !was && now && !CommandLine.flag("UITEST_ACCOUNT") else { return }
            showAccount = false
            if showOnboarding { leaveOnboarding(.skip) }   // a session read back late: this is not a first run
            #if os(iOS)
            if tab == "settings" { tab = "home" }
            #endif
        }
        .task(id: NoteTap.shared.slug) {   // a tapped reminder: open its book
            guard let s = NoteTap.shared.slug else { return }
            NoteTap.shared.slug = nil
            #if os(macOS)
            selected = s
            #else
            tab = "library"; openSlug = s
            #endif
        }
        .sheet(isPresented: $showAddPages) { AddPagesView(store: store) }
        .onAppear {
            if CommandLine.flag("UITEST_ACCOUNT") { showAccount = true }   // screenshots of the Account sheet
            if CommandLine.flag("UITEST_HEARD") { ProOffer.shared.answered(402); ProOffer.shared.chapterHeard() }   // a summary just finished, without Kernel Pro
            if CommandLine.flag("UITEST_PLAYER") {   // screenshots of the player bar, silent
                store.loadSample(); speaker.showPausedForScreenshot(chapters: parseChapters(store.summaryMarkdown(for: "sample")))
            }
            #if os(macOS)
            // Mac store shots: `-UITEST_OPEN slug`, `-UITEST_CHAPTER n`.
            if let open = UserDefaults.standard.string(forKey: "UITEST_OPEN") {
                NSApp.windows.first?.setFrame(NSRect(x: 40, y: 40, width: 1440, height: 900), display: true)
                selected = open
                let ch = UserDefaults.standard.string(forKey: "UITEST_CHAPTER").flatMap { Int($0) }   // launch arguments arrive as strings
                Task { try? await Task.sleep(for: .milliseconds(600)); chapter = ch }   // after onChange(of: selected) clears it
            }
            #endif
        }
        // First launch, signed out; never in screenshot modes. iPhone and iPad lay the pages under the splash, which
        // lifts off them; the Mac's sheet waits for it.
        #if os(iOS)
        .accessibilityHidden(showOnboarding)
        .overlay {
            if showOnboarding {
                OnboardingView(ready: splashDone, finish: leaveOnboarding).background(Color(uiColor: .systemBackground).ignoresSafeArea())
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onAppear { if firstRun { showOnboarding = true } }
        #else
        .onChange(of: splashDone, initial: true) { _, done in if done && firstRun { showOnboarding = true } }
        .sheet(isPresented: $showOnboarding) { OnboardingView(finish: leaveOnboarding) }
        #endif
        // Playback follows you off the chapter: a bar along the bottom with pause and stop,
        // on every screen, for as long as something is playing or paused.
        .safeAreaInset(edge: .bottom) { if !tabbed { player } }   // iPhone: inside each tab, above the tab bar
        .animation(.snappy, value: speaker.active)
        #if os(macOS)
        .frame(minWidth: 1040, minHeight: 600)
        #endif
        .preferredColorScheme(scheme(for: theme))
        .task(id: "\(auth.user?.id.description ?? "") \(store.summaryIndex.count)") { await loadShelves() }
        // Fires once the stored session has been read back, and again on sign-in or
        // sign-out, so the shelf follows the account without a manual refresh.
        .task(id: auth.user?.id) {
            if auth.isSignedIn {
                await store.loadSummaries()
                if addNext { addNext = false; if store.summaryIndex.isEmpty { showAddPages = true } }
                await Nudge.schedule(store.summaryIndex)
                #if os(iOS)
                WatchSync.shared.activate()
                WatchSync.shared.push(store.summaryIndex)
                #endif
            }
        }
    }

    private func loadShelves() async {
        guard auth.isSignedIn, !store.summaryIndex.isEmpty else { return }
        let id = auth.user?.userMetadata["goodreads"]?.stringValue
        await store.loadGoodreads(id)
        // Signed in to Goodreads: refresh the shelves on open when the last sync is over an hour old.
        if let at = Goodreads.shared.data?.at, at.timeIntervalSinceNow < -3600 || CommandLine.flag("GOODREADS_SYNC"), await Goodreads.shared.sync() { await store.loadGoodreads(id) }
    }

    private var firstRun: Bool { !onboarded && !auth.isSignedIn && !CommandLine.flag("UITEST_SNAPSHOT") && !CommandLine.flag("UITEST_ACCOUNT") }

    /// The pages leave, then what was picked on the last one opens.
    private func leaveOnboarding(_ choice: OnboardingChoice) {
        onboarded = true
        withAnimation(.snappy) { showOnboarding = false }
        switch choice {
        case .skip: break
        case .add: addNext = true; showAccount = true
        case .signIn: showAccount = true
        case .goodreads: Task { await store.loadGoodreads(nil) }
        case .sample:
            guard !auth.isSignedIn else { break }   // the sample replaces the shelf; an account already has one
            store.loadSample()
            #if os(macOS)
            selected = "sample"
            #else
            tab = "library"; showSample = true
            #endif
        }
    }

    @ViewBuilder
    private var player: some View {
        // The bar holds the Kernel Pro plans, so it stays for them when the last chapter has just ended.
        if speaker.active || ProOffer.shared.show { MiniPlayer(store: store).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { speaker.barHeight = $0 } }
    }

    #if os(iOS)
    /// One tab. Only the tab on screen holds the player, so its sheets open once.
    private func page(_ name: String, @ViewBuilder _ content: () -> some View) -> some View {
        content().safeAreaInset(edge: .bottom) { if tab == name { player } }.tag(name)
    }

    private var homeShelves: some View {
        HomeView(store: store) { filter in show = filter; tab = "library" }.navigationTitle("Home").roomForPlayer()
    }

    /// Home once there are books. Until then the iPhone shows what Library does, the iPad a hint.
    @ViewBuilder
    private var home: some View {
        if auth.isSignedIn && store.summaryError == nil && !store.summaryIndex.isEmpty {
            homeShelves
        } else if tabbed { list }
        else { ContentUnavailableView("Pick a book", systemImage: "books.vertical", description: Text("Its chapters open here.")) }
    }
    #endif

    @ToolbarContentBuilder
    private var addButton: some ToolbarContent {
        if auth.isSignedIn {
            ToolbarItem(placement: .automatic) {
                Button("Add a book", systemImage: "plus") { showAddPages = true }
            }
        }
    }

    @ToolbarContentBuilder
    private var accountButton: some ToolbarContent {
        addButton
        if store.summaryIndex.count > 1 {
            ToolbarItem(placement: .automatic) {
                Menu {
                    Picker("Sort", selection: $sort) {
                        Text("Recently edited").tag("recent"); Text("Title").tag("title"); Text("Progress").tag("progress"); Text("Shortest first").tag("short")
                    }
                    #if os(iOS)
                    Picker("View", selection: $covers) { Label("Covers", systemImage: "square.grid.3x2").tag(true); Label("List", systemImage: "list.bullet").tag(false) }
                    #endif
                } label: { Image(systemName: "arrow.up.arrow.down") }
                .accessibilityLabel("Sort")
            }
        }
        #if os(iOS)
        if !tabbed { accountItem }   // iPhone: the Settings tab
        #else
        accountItem
        #endif
    }

    private var accountItem: some ToolbarContent {
        ToolbarItem(placement: .automatic) {
            Button { showAccount = true } label: { Image(systemName: auth.isSignedIn ? "person.crop.circle.fill" : "person.crop.circle") }
                .accessibilityLabel(auth.isSignedIn ? "Account" : "Sign in")
        }
    }

    #if os(iOS)
    private var iosList: some View {
        list
            .navigationDestination(isPresented: $showSample) { SummaryDetailView(slug: "sample", store: store) }
            .navigationDestination(item: $openSlug) { SummaryDetailView(slug: $0, store: store) }
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(sizeClass == .regular ? .inline : .automatic)
            .toolbar { accountButton }.modifier(HighlightsButton(store: store, on: !tabbed))   // iPhone: on Home, beside today's five
            .roomForPlayer()
    }
    #endif

    @ViewBuilder
    private var list: some View {
        if !auth.isSignedIn {
            ContentUnavailableView {
                Label("Your books, read to you", systemImage: "headphones")
            } description: {
                Text("Sign in, add a PDF or EPUB you own, and press play.")
            } actions: {
                Button("Sign in") { showAccount = true }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large).tint(amber).modifier(OnAmber())
                Button("Try a sample chapter") {
                    store.loadSample()
                    #if os(macOS)
                    selected = "sample"
                    #else
                    tab = "library"; showSample = true
                    #endif
                }
            }
        } else if store.summaryError != nil {
            LoadFailed { await store.loadSummaries() }
        } else if store.summaryIndex.isEmpty {
            ContentUnavailableView {
                Label("No books yet", systemImage: "books.vertical")
            } description: {
                Text("Add a PDF or EPUB you own and Kernel reads it to you.")
            } actions: {
                Button("Add a book") { showAddPages = true }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large).tint(amber).modifier(OnAmber())
            }
        } else {
            let filters = Topics.filters(store.summaryIndex)
            let now = filters.contains { $0.tag == show } ? show : "all"   // the last book left this filter, or its topic is gone
            let rows = store.summaryIndex.filter { Topics.keep(now, $0) }.sorted(by: sort)
            let q = query.trimmingCharacters(in: .whitespaces).lowercased()
            let shown = q.isEmpty ? rows : rows.filter { $0.title.lowercased().contains(q) || $0.content.lowercased().contains(q) }
            // The Goodreads shelves, folded so a few hundred read books do not bury the
            // summaries. Currently reading starts open; a search opens whatever it hits.
            let shelves = [("Currently reading", DataStore.without(store.summaryIndex.filter { $0.finished != nil }.map(\.title), store.goodreadsReading)), ("Read on Goodreads, not here yet", PhotoNext.shared.ordered(store.goodreadsQueue)), ("Want to read", store.goodreadsToRead)]
                .map { ($0.0, q.isEmpty ? $0.1 : $0.1.filter { $0.title.lowercased().contains(q) || $0.author.lowercased().contains(q) }) }
                .filter { !$0.1.isEmpty }
            Group {
                #if os(macOS)
                List(selection: $selected) { filterRow(filters, now); listRows(shown, shelves, q) }.listStyle(.sidebar)
                #else
                List {
                    if !tabbed && q.isEmpty { NavigationLink { homeShelves } label: { Label("Home", systemImage: "house") } }   // iPad: back to where it opened
                    filterRow(filters, now); listRows(shown, shelves, q)
                }.frame(maxWidth: 680).frame(maxWidth: .infinity).listStyle(.plain)
                #endif
            }
            #if os(iOS)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search your books")   // at the top (#86)
            #else
            .searchable(text: $query, prompt: "Search your books")
            #endif
            .overlay { if shown.isEmpty && shelves.isEmpty && meaning.isEmpty && !q.isEmpty { ContentUnavailableView.search(text: query) } }
            .task(id: q) {   // search by meaning once typing stops, on the device
                meaning = []
                guard q.count >= 4, (try? await Task.sleep(for: .milliseconds(500))) != nil else { return }
                meaning = await Meaning.shared.search(q, in: store.summaryIndex)
            }
        }
    }

    @ViewBuilder
    private func filterRow(_ filters: [(tag: String, name: String, count: Int)], _ now: String) -> some View {
        if filters.count > 1 { FilterRow(filters: filters, current: now) { show = $0 }.listRowSeparator(.hidden) }
    }

    @ViewBuilder
    private func listRows(_ shown: [SummaryEntry], _ shelves: [(String, [DataStore.GoodreadsBook])], _ q: String) -> some View {
        // The Mac has no Home: its top rows sit here, and the book you are partway through leaves the plain rows.
        #if os(macOS)
        let cont = q.isEmpty ? shown.first(where: \.started) : nil
        if Goal.shared.target > 0 && q.isEmpty { GoalRow().listRowSeparator(.hidden) }
        if let cont { ContinueCard(entry: cont, store: store).tag(cont.slug) }
        if q.isEmpty { TodaysFive(store: store) }
        #else
        let cont: SummaryEntry? = nil
        #endif
        // Your collections, A to Z, then the books in none. A search shows one plain list.
        let plain = shown.filter { $0.slug != cont?.slug }
        let names = q.isEmpty ? store.collections.filter { n in plain.contains { $0.collection == n } } : []
        ForEach(names, id: \.self) { name in
            Section(name) { books(plain.filter { $0.collection == name }, q) }
        }
        let rest = plain.filter { names.isEmpty || $0.collection == nil }
        if names.isEmpty { books(rest, q) }
        else if !rest.isEmpty { Section("Library") { books(rest, q) } }
        if !q.isEmpty { MeaningResults(hits: meaning, store: store) }
        ForEach(shelves, id: \.0) { label, books in
            ShelfSection(label: label, books: books, open: openShelves.contains(label) || !q.isEmpty, store: store) { openShelves.formSymmetricDifference([label]) }
        }
        #if os(macOS)
        if q.isEmpty { ReadingStats(store: store).padding(.vertical, 8).listRowSeparator(.hidden) }
        #endif
    }

    /// Covers or rows. A search is always rows: they show the line that matched.
    @ViewBuilder
    private func books(_ all: [SummaryEntry], _ q: String) -> some View {
        #if os(iOS)
        if covers && q.isEmpty { CoverGrid(books: all, store: store) { openSlug = $0 } } else { ForEach(all) { bookLink($0) } }
        #else
        ForEach(all) { bookLink($0) }
        #endif
    }

    @ViewBuilder
    private func bookLink(_ entry: SummaryEntry) -> some View {
        #if os(macOS)
        SummaryRow(entry: entry, store: store, query: query).tag(entry.slug).contextMenu { Button("Open in New Window") { openWindow(id: "book", value: entry.slug) } }
        #else
        NavigationLink { SummaryDetailView(slug: entry.slug, store: store, find: query) } label: { SummaryRow(entry: entry, store: store, query: query) }
        #endif
    }
}
