import SwiftUI

/// What the user picked on the last page. LibraryView acts on it as the pages leave.
/// `add` is signIn for someone new: Add a book opens by itself once they are in.
enum OnboardingChoice { case sample, add, signIn, goodreads, skip }

/// Three short first-run pages: what it is, what it looks like, and where to start. iPhone and iPad swipe between
/// them, the Mac shows one at a time; both have Next. The last page is three ways in, one tap each.
struct OnboardingView: View {
    /// False while the splash still covers it, so the books fan out in sight.
    var ready = true
    let finish: (OnboardingChoice) -> Void
    @State var page = 0
    @State private var goodreads = false

    private static let pages: [(title: LocalizedStringKey, body: LocalizedStringKey)] = [
        ("Your books, read to you.", "Add a PDF or EPUB you own and it becomes an audiobook."),
        ("Follow every word.", "Each word lights up as it is read, and your place is kept."),
        ("Where would you like to start?", "You can do the others any time."),
    ]
    private var last: Bool { page == Self.pages.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip") { finish(.skip) }
                    .keyboardShortcut(.cancelAction).buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 48, minHeight: 48)
                    .accessibilityHint("Closes the introduction")
            }
            .padding(.horizontal, 20)

            #if os(iOS)
            TabView(selection: $page) {
                ForEach(0..<Self.pages.count, id: \.self) { pageContent($0).tag($0) }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            #else
            pageContent(page).id(page).transition(.opacity)
            #endif

            dots.padding(.vertical, 24)
            Group {
                if last {
                    HStack(spacing: 6) {
                        Text("Already have an account?").foregroundStyle(.secondary)
                        Button("Sign in") { finish(.signIn) }.buttonStyle(.plain).fontWeight(.semibold).foregroundStyle(amber)
                    }
                    .font(.kernel(.subheadline))
                } else {
                    Button("Next") { withAnimation { page += 1 } }.buttonStyle(GoldCapsule()).keyboardShortcut(.defaultAction)
                }
            }
            .frame(maxWidth: 480, minHeight: 48)   // iPad: a full-width capsule looks stretched
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .sensoryFeedback(.selection, trigger: page)
        // Goodreads' own sign-in, kept on this device: the shelves show up in the library behind it.
        .sheet(isPresented: $goodreads) { GoodreadsSignIn { finish(.goodreads) } }
        #if os(macOS)
        .frame(width: 480, height: 600)
        #endif
    }

    /// The picture, then the words under it. The last page has its three ways in where the picture was, words first.
    private func pageContent(_ i: Int) -> some View {
        ViewThatFits(in: .vertical) {   // the largest text, or a phone on its side, scrolls
            pageStack(i)
            ScrollView { pageStack(i).padding(.vertical, 24) }
        }
        .frame(maxWidth: 520).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func pageStack(_ i: Int) -> some View {
        VStack(spacing: 40) {
            if i == 0 { CoverFan(go: ready).frame(height: 220) }
            if i == 1 { ReadAlong(on: page == 1) }
            VStack(spacing: 12) {
                Text(Self.pages[i].title).font(.kernel(.largeTitle, weight: .bold))
                Text(Self.pages[i].body).font(.kernel(.title3)).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if i == 2 { ways }
        }
        .padding(.horizontal, 20)
    }

    private var ways: some View {
        VStack(spacing: 12) {
            way("Try a sample chapter", "The Art of War. No account needed.", "headphones", main: true) { finish(.sample) }
            way("Add your own book", "Create a free account, then pick a PDF or EPUB.", "plus") { finish(.add) }
            way("Bring my Goodreads shelves", "Your login stays on this device.", "books.vertical") { goodreads = true }
        }
    }

    private func way(_ title: LocalizedStringKey, _ detail: LocalizedStringKey, _ icon: String, main: Bool = false, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(main ? onAmber : amber)
                    .frame(width: 44, height: 44).background(main ? amber : amber.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.kernel(.body, weight: .semibold))
                    Text(detail).font(.kernel(.footnote)).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.kernel(.footnote, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .padding(16)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay { if main { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(amber, lineWidth: 1.5) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title)).accessibilityHint(Text(detail))
    }

    private var dots: some View {
        HStack(spacing: 8) {
            ForEach(0..<Self.pages.count, id: \.self) { i in
                Capsule().fill(i == page ? amber : Color.secondary.opacity(0.3)).frame(width: i == page ? 24 : 8, height: 8)
            }
        }
        .animation(.snappy, value: page)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(page + 1) of \(Self.pages.count)")
    }
}

/// The reader in small: a line of The Art of War, each word lit in turn, over a player. Silent. Held still with Reduce Motion.
private struct ReadAlong: View {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var word = 5
    private static let lines = [["The", "art", "of", "war", "is"], ["of", "vital", "importance"], ["to", "the", "State."]]
    private static let count = 11

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Self.lines.indices, id: \.self) { l in
                    HStack(spacing: 0) {
                        ForEach(Self.lines[l].indices, id: \.self) { w in
                            token(Self.lines[l][w], at: Self.lines[..<l].map(\.count).reduce(0, +) + w)
                        }
                    }
                }
            }
            VStack(spacing: 16) {
                Capsule().fill(.primary.opacity(0.1)).frame(height: 5)
                    .overlay { GeometryReader { g in Capsule().fill(amber).frame(width: g.size.width * CGFloat(word + 1) / CGFloat(Self.count)) } }
                HStack(spacing: 32) {
                    Image(systemName: "gobackward.15")
                    Image(systemName: "pause.fill").font(.system(size: 20)).foregroundStyle(onAmber).frame(width: 52, height: 52).background(amber, in: Circle())
                    Image(systemName: "goforward.30")
                }
                .font(.system(size: 24, weight: .medium)).foregroundStyle(amber)
            }
        }
        .padding(24)
        .frame(maxWidth: 360)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .task(id: on) {
            guard on, !still else { return }
            word = 0
            while (try? await Task.sleep(for: .milliseconds(420))) != nil { withAnimation(.easeOut(duration: 0.16)) { word = (word + 1) % Self.count } }
        }
        .accessibilityHidden(true)
    }

    private func token(_ text: String, at i: Int) -> some View {
        Text(verbatim: text).font(.custom("KernelSans-Semibold", fixedSize: 25))
            .foregroundStyle(i == word ? AnyShapeStyle(onAmber) : i < word ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 4).padding(.vertical, 2)
            .background(amber.opacity(i == word ? 1 : 0), in: RoundedRectangle(cornerRadius: 7))
    }
}

/// A handful of books fanned out, the Kernel mark on the front one. Opens once; held still with Reduce Motion.
private struct CoverFan: View {
    let go: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var open = false
    private static let cloth: [Color] = [.init(red: 0.29, green: 0.16, blue: 0.06), .init(red: 0.56, green: 0.32, blue: 0.09), .init(red: 0.69, green: 0.42, blue: 0.13)]
    var body: some View {
        ZStack {
            ForEach(-3...3, id: \.self) { book($0) }
        }
        .padding(.bottom, 16)   // the turned corners hang lower than the front book
        .onChange(of: go, initial: true) { _, go in if go { withAnimation(still ? nil : .spring(duration: 0.8, bounce: 0.25)) { open = true } } }
        .accessibilityHidden(true)
    }

    // Its own function with typed steps: as one expression, CI's Xcode gives up type-checking it.
    private func book(_ i: Int) -> some View {
        let depth: Int = abs(i)
        let cloth: Color = i == 0 ? amber : Self.cloth[3 - depth]
        let turn: Double = open ? Double(i) * 11 : 0
        let slide: CGFloat = open ? CGFloat(i) * 20 : 0
        return RoundedRectangle(cornerRadius: 8).fill(cloth)
            .overlay { if i == 0 { KernelMark(side: 124, color: onAmber) } }
            .frame(width: 132, height: 198)
            .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
            .rotationEffect(.degrees(turn), anchor: .bottom)
            .offset(x: slide)
            .zIndex(Double(-depth))
    }
}

/// The gold capsule: Kernel's amber with the same dark text the Sign in button uses in LibraryView.
private struct GoldCapsule: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.kernel(.body, weight: .semibold))
            .foregroundStyle(onAmber)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(amber, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
