import SwiftUI

/// A book, and the line in it to open at. What every link on Home leads to.
struct BookPlace: Hashable { let slug: String; var find = "" }

/// Home, iPhone and iPad: the week's goal, the book you are in, the others you have started, what is new on your
/// shelf, today's five and your numbers. The whole shelf is in Library.
struct HomeView: View {
    let store: DataStore
    /// Shows Library with one filter on (see Topics.keep).
    let seeAll: (String) -> Void
    @State private var playing: BookPlace?

    var body: some View {
        let books = store.summaryIndex
        let going = books.filter(\.started).sorted { ($0.listen?.pos.at ?? 0) > ($1.listen?.pos.at ?? 0) }
        let fresh = books.filter { !$0.begun && $0.finished == nil }.sorted { ($0.createdAt ?? "") > ($1.createdAt ?? "") }
        let hero = going.first ?? fresh.first
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                if Goal.shared.target > 0 { GoalRow().padding(.horizontal, 20).padding(.bottom, -12) }
                if let hero { ContinueHero(entry: hero, store: store) { play(hero) }.padding(.horizontal, 20) }
                shelf("Jump back in", "started", Array(going.dropFirst()))
                shelf("New on your shelf", "new", fresh.filter { $0.slug != hero?.slug })
                FiveCards(store: store)
                ReadingStats(store: store).padding(.horizontal, 20)
            }
            .padding(.top, 8).padding(.bottom, 24)
            .frame(maxWidth: 760).frame(maxWidth: .infinity)
        }
        .navigationDestination(for: BookPlace.self) { place($0) }
        .navigationDestination(item: $playing) { place($0) }
    }

    private func place(_ p: BookPlace) -> some View { SummaryDetailView(slug: p.slug, store: store, find: p.find) }

    /// Opens the book and plays from where you stopped; the one already in the player just plays or pauses.
    private func play(_ e: SummaryEntry) {
        if Speaker.shared.active && Speaker.shared.slug == e.slug { Speaker.shared.toggle(); return }
        NoteTap.shared.play = true
        playing = BookPlace(slug: e.slug)
    }

    /// A row of covers you swipe through. The heading opens the same books in Library.
    @ViewBuilder
    private func shelf(_ title: LocalizedStringKey, _ filter: String, _ books: [SummaryEntry]) -> some View {
        if !books.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Button { seeAll(filter) } label: {
                    HStack(spacing: 6) {
                        Text(title).font(.kernel(.title3, weight: .semibold))
                        Image(systemName: "chevron.right").font(.kernel(.footnote, weight: .semibold)).foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain).padding(.horizontal, 20)
                .accessibilityHint("Shows them all in Library")
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 16) {
                        ForEach(books.prefix(12)) { e in
                            NavigationLink(value: BookPlace(slug: e.slug)) { BookTile(entry: e, store: store).frame(width: 108) }.buttonStyle(.plain)
                        }
                    }
                    .scrollTargetLayout().padding(.horizontal, 20)
                }
                .scrollTargetBehavior(.viewAligned)
            }
        }
    }
}

/// The book you are in: its cover over a soft wash of its own colours, how far you are, and one button to go on.
private struct ContinueHero: View {
    let entry: SummaryEntry
    let store: DataStore
    let play: () -> Void
    var speaker = Speaker.shared
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let chapters = parseChapters(entry.content)
        let ch = entry.started ? min(entry.listen?.pos.ch ?? 0, max(0, chapters.count - 1)) : 0
        let left = chapters.isEmpty ? minutes(entry.content) : minutes(chapters[ch...].map(\.text).joined())
        let on = speaker.active && speaker.slug == entry.slug && speaker.playing && !speaker.paused
        VStack(alignment: .leading, spacing: 16) {
            NavigationLink(value: BookPlace(slug: entry.slug)) {
                (type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16)) : AnyLayout(HStackLayout(spacing: 16))) {
                    Thumb(url: store.cover(for: entry), width: 96, title: entry.title)
                        .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.started ? "Continue" : "Start here").font(.kernel(.footnote, weight: .semibold)).foregroundStyle(amber)
                        Text(entry.title).font(.kernel(.title3, weight: .bold)).lineLimit(3).multilineTextAlignment(.leading)
                        Text("Chapter \(ch + 1) of \(max(chapters.count, 1)) · \(duration(left)) left").font(.kernel(.footnote)).foregroundStyle(.secondary)
                        if entry.started {
                            ProgressView(value: Double(ch), total: Double(max(chapters.count, 1))).tint(amber).padding(.top, 8)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            Button(action: play) {
                Label(on ? "Pause" : entry.started ? "Keep listening" : "Listen", systemImage: on ? "pause.fill" : "play.fill")
                    .font(.kernel(.body, weight: .semibold)).foregroundStyle(onAmber)
                    .frame(maxWidth: .infinity, minHeight: 48).background(amber, in: Capsule()).contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background {
            Thumb(url: store.cover(for: entry), width: 420, title: nil).blur(radius: 60).opacity(0.28)
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(.quaternary.opacity(0.5))
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// Today's five as cards you swipe through. Done puts them away until tomorrow. The Mac's sidebar shows them as rows.
private struct FiveCards: View {
    let store: DataStore
    @AppStorage("kernel.reviewed") private var reviewed = ""

    var body: some View {
        let (day, five) = TodaysFive.pick(store)
        if !five.isEmpty && reviewed != day {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Today's five").font(.kernel(.title3, weight: .semibold))
                    Spacer()
                    Button("Done for today") { withAnimation { reviewed = day } }.font(.kernel(.subheadline)).foregroundStyle(amber).frame(minHeight: 32)
                }
                .padding(.horizontal, 20)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(five, id: \.1.text) { e, m in
                            NavigationLink(value: BookPlace(slug: e.slug, find: m.text)) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(m.text).font(.kernelItalic(.body)).lineLimit(5, reservesSpace: true).multilineTextAlignment(.leading)
                                    Text("\(e.title) · Ch \(m.ch + 1)").font(.kernel(.footnote)).foregroundStyle(.secondary).lineLimit(1)
                                }
                                .padding(16).frame(width: 280, alignment: .leading)
                                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .scrollTargetLayout().padding(.horizontal, 20)
                }
                .scrollTargetBehavior(.viewAligned)
            }
        }
    }
}
