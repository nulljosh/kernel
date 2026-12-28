import SwiftUI

// Rows at the top of the library, split out of LibraryView.swift.

/// The weekly goal: a gold ring and the minutes so far.
struct GoalRow: View {
    var body: some View {
        let g = Goal.shared
        let f = min(1, Double(g.minutes) / Double(max(g.target, 1)))
        return HStack(spacing: 14) {
            ZStack {
                Circle().inset(by: 2.5).stroke(amber.opacity(0.2), lineWidth: 5)
                Circle().inset(by: 2.5).trim(from: 0, to: f).stroke(amber, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(g.met ? "Weekly goal met" : g.streak > 1 ? "\(g.streak)-day streak" : "This week").font(.kernel(.footnote, weight: .semibold)).foregroundStyle(amber)
                Text("\(g.minutes) of \(g.target) min").font(.kernel(.headline)).monospacedDigit()
            }
            Spacer(minLength: 8)
            // The week as seven dots, the way Books shows it: gold where you listened, a ring on today.
            let cal = Calendar.current
            let names = cal.veryShortStandaloneWeekdaySymbols
            let today = cal.dateComponents([.day], from: Goal.week(), to: cal.startOfDay(for: .now)).day ?? 0
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 4) {
                        Text(names[(cal.firstWeekday - 1 + i) % 7]).font(.kernel(.caption2)).foregroundStyle(.secondary)
                        Circle().fill(g.days.contains(i) ? amber : amber.opacity(0.15)).frame(width: 9, height: 9)
                            .overlay { if i == today { Circle().strokeBorder(amber, lineWidth: 1.5).frame(width: 15, height: 15) } }
                            .frame(width: 15, height: 15)
                    }
                }
            }
            .accessibilityHidden(true)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// Continue: bigger cover, where you are and what is left, a gold progress line.
struct ContinueCard: View {
    let entry: SummaryEntry
    let store: DataStore

    var body: some View {
        let chapters = parseChapters(entry.content)
        let ch = min(entry.listen?.pos.ch ?? 0, max(0, chapters.count - 1))
        let left = chapters.isEmpty ? minutes(entry.content) : minutes(chapters[ch...].map(\.text).joined())
        return HStack(spacing: 16) {
            Thumb(url: store.cover(for: entry), width: 64, title: entry.title)
            VStack(alignment: .leading, spacing: 4) {
                Text("Continue").font(.kernel(.footnote, weight: .semibold)).foregroundStyle(amber)
                Text(entry.title).font(.kernel(.headline)).lineLimit(2)
                Text("Chapter \(ch + 1) of \(max(chapters.count, 1)) · \(duration(left)) left").font(.kernel(.footnote)).foregroundStyle(.secondary)
                ProgressView(value: Double(ch), total: Double(max(chapters.count, 1))).tint(amber).frame(maxWidth: 480).padding(.top, 4)
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

/// The Show filter as one row of pills with counts: where you are with a book, then its topics.
struct FilterRow: View {
    let filters: [(tag: String, name: String, count: Int)]
    let current: String
    let pick: (String) -> Void

    var body: some View {
        ScrollViewReader { row in ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(filters, id: \.tag) { f in
                    let on = f.tag == current
                    Button { withAnimation(.snappy) { pick(f.tag) } } label: {
                        HStack(spacing: 6) {
                            Text(LocalizedStringKey(f.name)).fontWeight(on ? .semibold : .regular)
                            Text("\(f.count)").monospacedDigit().opacity(0.75)
                        }
                        .font(.kernel(.subheadline)).foregroundStyle(on ? AnyShapeStyle(onAmber) : AnyShapeStyle(.primary))
                        .padding(.horizontal, 14).frame(minHeight: 36)
                        .background(on ? AnyShapeStyle(amber) : AnyShapeStyle(.quaternary.opacity(0.5)), in: Capsule())
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .scrollClipDisabled()
        .onAppear { if current != "all" { row.scrollTo(current, anchor: .center) } } }   // the one in use starts in sight
    }
}

/// One Goodreads shelf, folded: tap the header to open it.
struct ShelfSection: View {
    let label: String
    let books: [DataStore.GoodreadsBook]
    let open: Bool
    let store: DataStore
    let toggle: () -> Void
    private static let icon = ["Currently reading": "book", "Read on Goodreads, not here yet": "checkmark.circle", "Want to read": "bookmark"]

    var body: some View {
        Section {
            if open { ForEach(books) { GoodreadsRow(book: $0, store: store) } }
        } header: {
            Button { withAnimation(.snappy) { toggle() } } label: {
                HStack(spacing: 8) {
                    Image(systemName: Self.icon[label] ?? "books.vertical").foregroundStyle(.secondary)
                    Text(label)
                    Text("\(books.count)").monospacedDigit().foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "chevron.right").font(.kernel(.caption, weight: .semibold)).foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(open ? 90 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(label), \(books.count) books")
            .accessibilityHint(open ? "Hides the shelf" : "Shows the shelf")
        }
    }
}

/// What a book is, or where you are in it, in one short line. The icon says audiobook or summary.
private struct BookLine: View {
    let entry: SummaryEntry
    var body: some View {
        let time = duration(minutes(entry.content))
        if entry.finished != nil { Label("Finished", systemImage: "checkmark.circle.fill").foregroundStyle(amber) }
        else if let pos = entry.listen?.pos, entry.started { Label("Ch \(pos.ch + 1) · \(time)", systemImage: "play.fill") }
        else { Label(time, systemImage: entry.full ? "headphones" : "text.alignleft") }
        if entry.partial { Label("Partly added", systemImage: "circle.lefthalf.filled") }
        if let due = entry.due { Label("Due \(due.formatted(.dateTime.month(.abbreviated).day()))", systemImage: "calendar") }
    }
}

/// How far into a started book you are, as a thin gold line.
private struct BookProgress: View {
    let entry: SummaryEntry
    var body: some View {
        ProgressView(value: Double(entry.listen?.pos.ch ?? 0), total: Double(max(parseChapters(entry.content).count, entry.listen?.pos.ch ?? 0, 1))).tint(amber)
    }
}

/// A book as its cover: Home's shelves and Library's grid.
struct BookTile: View {
    let entry: SummaryEntry
    let store: DataStore

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Color.clear.aspectRatio(36 / 52, contentMode: .fit)
                .overlay { GeometryReader { g in Thumb(url: store.cover(for: entry), width: g.size.width, title: entry.title) } }
                .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(.primary.opacity(0.08), lineWidth: 1) }   // a white cover on a white page
                .shadow(color: .black.opacity(0.16), radius: 5, y: 3)
                .overlay(alignment: .bottom) { if entry.started { BookProgress(entry: entry).padding(8).background(.regularMaterial) } }   // on the cover, so titles line up
                .padding(.bottom, 6)
            Text(entry.title).font(.kernel(.footnote, weight: .semibold)).lineLimit(2).multilineTextAlignment(.leading)
            BookLine(entry: entry).labelStyle(TightLabel()).font(.kernel(.caption)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// An icon and a word close together; a Label's own gap is made for a full row.
private struct TightLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) { configuration.icon.imageScale(.small); configuration.title }
    }
}

/// One of your books as a row: cover, title, and what it is or where you are in it.
struct SummaryRow: View {
    let entry: SummaryEntry
    let store: DataStore
    var query = ""

    var body: some View {
        HStack(spacing: 14) {
            Thumb(url: store.cover(for: entry), width: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title).font(.kernel(.body, weight: .medium)).lineLimit(2)
                BookLine(entry: entry).labelStyle(TightLabel()).font(.kernel(.footnote)).foregroundStyle(.secondary)
                if entry.started && query.isEmpty { BookProgress(entry: entry) }
                // Where a search matched inside the book: chapter and the line, cut around the words.
                if let f = findLine(entry.content, query, full: entry.full) {
                    Text("Ch \(f.ch + 1) · \(snippet(f.text, query))").font(.kernel(.footnote)).foregroundStyle(.secondary).lineLimit(2)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// Covers three across (the Mac counts them from its window), a list row at a time, so a shelf of hundreds only builds what is on screen.
struct CoverGrid: View {
    let books: [SummaryEntry]
    let store: DataStore
    var across = 3
    let open: (String) -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let n = type.isAccessibilitySize ? 2 : across
        ForEach(Array(stride(from: 0, to: books.count, by: n)), id: \.self) { i in
            HStack(alignment: .top, spacing: 16) {
                ForEach(i..<(i + n), id: \.self) { k in
                    if k < books.count {
                        Button { open(books[k].slug) } label: { BookTile(entry: books[k], store: store) }.buttonStyle(.plain).frame(maxWidth: .infinity)
                    } else { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                }
            }
            .padding(.vertical, 4).listRowSeparator(.hidden)
        }
    }
}

/// iPad: a row that opens its book beside the list, tinted while that book is open.
struct PickRow<Row: View>: View {
    let slug: String
    @Binding var picked: String?
    @ViewBuilder let row: Row
    var body: some View {
        Button { picked = slug } label: { row.frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }.buttonStyle(.plain)
            .listRowBackground(slug == picked ? amber.opacity(0.14) : Color.clear).accessibilityAddTraits(slug == picked ? .isSelected : [])
    }
}
