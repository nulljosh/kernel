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
    @State private var across = 6           // Mac and iPad: covers in a row, from the window's width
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
    private var picked: String? { openSlug ?? (showSample ? "sample" : nil) }   // iPad: the book beside the list
    #else
    private let tabbed = false
    #endif

    var body: some View {
        Group {
            #if os(macOS)
            // Mac: covers fill the window until you pick a book; then the books go down the side, its chapters and their
            // text beside them. Signed out, the window is the sign-in page and nothing else.
            if gated { SignInGate(auth: auth, store: store, sample: openSample) }
            else if selected == nil {
                NavigationStack { macList }.onGeometryChange(for: Int.self) { max(3, Int($0.size.width / 180)) } action: { across = $0 }
            } else { NavigationSplitView {
                macList
                    .navigationSplitViewColumnWidth(min: 280, ideal: 340, max: 520)
                    .toolbar { Button("All books", systemImage: "square.grid.2x2") { selected = nil }.keyboardShortcut("l").help("All books") }
            } content: {
                if let slug = selected {
                    SummaryDetailView(slug: slug, store: store, chapter: $chapter, find: query).id(slug)
                        .navigationSplitViewColumnWidth(min: 280, ideal: 360, max: 560)
                }
            } detail: {
                if let slug = selected, let ch = chapter {
                    ChapterView(index: ch, store: store).id("\(slug)/\(ch)")
                } else {
                    ContentUnavailableView("Pick a chapter", systemImage: "text.book.closed", description: Text("Read it here, or press play to listen."))
                }
            } }
            #else
            if sizeClass == .regular {
                // iPad: like the Mac, covers until you pick a book. ponytail: two columns; the chapter pushes in the book's.
                if let slug = picked {
                    NavigationSplitView {
                        iosList.navigationSplitViewColumnWidth(min: 300, ideal: 340, max: 460).toolbar {
                            ToolbarItem(placement: .topBarLeading) { Button("All books", systemImage: "square.grid.2x2") { openSlug = nil; showSample = false }.keyboardShortcut("l") }
                        }
                    } detail: {
                        NavigationStack { SummaryDetailView(slug: slug, store: store, find: query) }.id(slug)
                    }
                    .navigationSplitViewStyle(.balanced)
                } else {
                    NavigationStack { iosList }.onGeometryChange(for: Int.self) { max(3, Int($0.size.width / 180)) } action: { across = $0 }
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
        #if os(macOS)
        .onChange(of: selected) { _, _ in chapter = nil }
        .onChange(of: NoteTap.shared.settings) { _, open in   // Command-comma
            guard open else { return }
            NoteTap.shared.settings = false
            if !gated { showAccount = true }
        }
        #endif
        .task(id: NoteTap.shared.slug) {   // a tapped reminder: open its book
            guard let s = NoteTap.shared.slug else { return }
            // Handoff can name a book added on the other device since this one last looked: fetch it first, or its page
            // opens empty and stays so. Before slug is cleared, because clearing it cancels this task.
            if store.summary(for: s) == nil {
                await store.loadSummaries()
                if Task.isCancelled { return }   // another book was picked meanwhile
            }
            NoteTap.shared.slug = nil
            #if os(macOS)
            selected = s
            #else
            tab = "library"; openSlug = s
            #endif
            // Continue my book with that book already in the player: a page that is open does not load again, so start it
            // here, and leave it alone if it is playing (toggle would pause it).
            if NoteTap.shared.play && speaker.slug == s {
                NoteTap.shared.play = false
                if !speaker.playing || speaker.paused { speaker.toggle() }
            }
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

    #if os(macOS)
    private var gated: Bool { !auth.isSignedIn && selected == nil && !CommandLine.flag("UITEST_PLAYER") }
    #endif
    private var firstRun: Bool { !onboarded && !auth.isSignedIn && !CommandLine.flag("UITEST_SNAPSHOT") && !CommandLine.flag("UITEST_ACCOUNT") }

    private func openSample() {
        store.loadSample()
        #if os(macOS)
        selected = "sample"
        #else
        tab = "library"; showSample = true
        #endif
    }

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
            openSample()
        }
    }

    @ViewBuilder
    private var player: some View {
        if speaker.active { MiniPlayer(store: store).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { speaker.barHeight = $0 } }
    }

    #if os(iOS)
    /// One tab. Only the tab on screen holds the player, so its sheets open once.
    private func page(_ name: String, @ViewBuilder _ content: () -> some View) -> some View {
        content().safeAreaInset(edge: .bottom) { if tab == name { player } }.tag(name)
    }

    /// Home once there are books. Until then it shows what Library does.
    @ViewBuilder
    private var home: some View {
        if auth.isSignedIn && store.summaryError == nil && !store.summaryIndex.isEmpty {
            HomeView(store: store) { filter in show = filter; tab = "library" }.navigationTitle("Home").roomForPlayer()
        } else { list }
    }
    #endif

    #if os(iOS)
    @ToolbarContentBuilder
    private var addButton: some ToolbarContent {
        if auth.isSignedIn {
            ToolbarItem(placement: .automatic) {
                Button("Add a book", systemImage: "plus") { showAddPages = true }
            }
        }
    }

    @ToolbarContentBuilder
    private var libraryButtons: some ToolbarContent {
        addButton
        if store.summaryIndex.count > 1 {
            ToolbarItem(placement: .automatic) {
                SortMenu()
            }
        }
    }
    #endif

    #if os(iOS)
    private var iosList: some View {
        list
            .navigationDestination(isPresented: tabbed ? $showSample : .constant(false)) { SummaryDetailView(slug: "sample", store: store) }
            .navigationDestination(item: tabbed ? $openSlug : .constant(nil)) { SummaryDetailView(slug: $0, store: store) }
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(sizeClass == .regular ? .inline : .automatic)
            .toolbar { if tabbed { libraryButtons } }
            .safeAreaInset(edge: .bottom, spacing: 0) { if !tabbed { SidebarBar(auth: auth, store: store, account: $showAccount, add: $showAddPages) } }
            .roomForPlayer()
    }
    #endif

    #if os(macOS)
    private var macList: some View {
        list.navigationTitle("Library")
            .safeAreaInset(edge: .bottom, spacing: 0) { SidebarBar(auth: auth, store: store, account: $showAccount, add: $showAddPages) }
    }
    #endif

    @ViewBuilder
    private var list: some View {
        if !auth.isSignedIn {
            SignedOut(signIn: { showAccount = true }, sample: openSample)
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
                let rows = List(selection: $selected) { filterRow(filters, now); listRows(shown, shelves, q) }
                if selected == nil { rows.listStyle(.inset) } else { rows.listStyle(.sidebar) }
                #else
                List { filterRow(filters, now); listRows(shown, shelves, q) }.listStyle(.plain)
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
        // Mac and iPad have no Home: its top rows sit here, and the book you are partway through leaves the plain rows.
        let cont = q.isEmpty && !tabbed ? shown.first(where: \.started) : nil
        if Goal.shared.target > 0 && q.isEmpty && !tabbed { GoalRow().frame(maxWidth: 560, alignment: .leading).listRowSeparator(.hidden) }
        if let cont {
            #if os(macOS)
            ContinueCard(entry: cont, store: store).tag(cont.slug)
            #else
            PickRow(slug: cont.slug, picked: $openSlug) { ContinueCard(entry: cont, store: store) }.listRowSeparator(.hidden)
            #endif
        }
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
    }

    /// Covers or rows. A search is always rows: they show the line that matched.
    @ViewBuilder
    private func books(_ all: [SummaryEntry], _ q: String) -> some View {
        #if os(iOS)
        if covers && q.isEmpty && (tabbed || picked == nil) { CoverGrid(books: all, store: store, across: tabbed ? 3 : across) { openSlug = $0 } } else { ForEach(all) { bookLink($0) } }
        #else
        if selected == nil && q.isEmpty { CoverGrid(books: all, store: store, across: across) { selected = $0 } } else { ForEach(all) { bookLink($0) } }
        #endif
    }

    @ViewBuilder
    private func bookLink(_ entry: SummaryEntry) -> some View {
        #if os(macOS)
        SummaryRow(entry: entry, store: store, query: query).tag(entry.slug).contextMenu { Button("Open in New Window") { openWindow(id: "book", value: entry.slug) } }
        #else
        if tabbed { NavigationLink { SummaryDetailView(slug: entry.slug, store: store, find: query) } label: { SummaryRow(entry: entry, store: store, query: query) } }
        else { PickRow(slug: entry.slug, picked: $openSlug) { SummaryRow(entry: entry, store: store, query: query) } }
        #endif
    }
}
