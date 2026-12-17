import SwiftUI

/// What the user picked on the last page. LibraryView acts on it after the cover closes.
enum OnboardingChoice { case sample, signIn, goodreads, skip }

/// Three short first-run pages. iPhone swipes between them, the Mac shows one at a time;
/// both have Next. The last page offers the sample chapter, sign-in, or your Goodreads shelves.
struct OnboardingView: View {
    let finish: (OnboardingChoice) -> Void
    @State private var page = 0
    @State private var goodreads = false

    private static let pages: [(title: LocalizedStringKey, body: LocalizedStringKey)] = [
        ("Remember every book.", "Chapter summaries of the books you own, read or listened to."),
        ("Every chapter in plain words.", "Read it, or press play and one narrator explains it."),
        ("Start with a sample.", "Look at one chapter first. No account needed."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip") { finish(.skip) }
                    .keyboardShortcut(.cancelAction)
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 48)
                    .accessibilityHint("Closes the introduction")
            }
            .padding(.horizontal, 20)

            #if os(iOS)
            TabView(selection: $page) {
                ForEach(0..<Self.pages.count, id: \.self) { pageContent($0).tag($0) }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            #else
            pageContent(page)
            #endif

            dots.padding(.bottom, 24)
            bottomButtons
                .frame(maxWidth: 480)   // iPad: a full-width capsule looks stretched
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
        }
        #if os(macOS)
        .frame(width: 480, height: 560)
        #endif
    }

    private func pageContent(_ i: Int) -> some View {
        VStack(spacing: 24) {
            Spacer(minLength: 0)
            visual(i).frame(height: 160)
            Text(Self.pages[i].title)
                .font(.kernel(.largeTitle, weight: .bold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(Self.pages[i].body)
                .font(.kernel(.title3))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func visual(_ i: Int) -> some View {
        switch i {
        case 0: CoverFan()
        case 1: Image(systemName: "text.book.closed").font(.system(size: 96, weight: .regular)).foregroundStyle(amber).accessibilityHidden(true)
        default: Image(systemName: "books.vertical").font(.system(size: 96, weight: .regular)).foregroundStyle(amber).accessibilityHidden(true)
        }
    }

    private var dots: some View {
        HStack(spacing: 8) {
            ForEach(0..<Self.pages.count, id: \.self) { i in
                Circle().fill(i == page ? amber : Color.secondary.opacity(0.3)).frame(width: 8, height: 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(page + 1) of \(Self.pages.count)")
    }

    @ViewBuilder
    private var bottomButtons: some View {
        if page < Self.pages.count - 1 {
            Button("Next") { withAnimation { page += 1 } }
                .buttonStyle(GoldCapsule())
                .keyboardShortcut(.defaultAction)
        } else {
            VStack(spacing: 8) {
                Button("Try a sample chapter") { finish(.sample) }
                    .buttonStyle(GoldCapsule())
                    .keyboardShortcut(.defaultAction)
                Button("Sign in") { finish(.signIn) }
                    .buttonStyle(OutlineCapsule())
                // Goodreads' own sign-in, kept on this device: the shelves show up in the library behind it.
                Button("Bring my Goodreads shelves") { goodreads = true }
                    .font(.kernel(.subheadline, weight: .semibold)).foregroundStyle(amber)
                    .frame(minHeight: 44)
                    .sheet(isPresented: $goodreads) { GoodreadsSignIn { finish(.goodreads) } }
            }
        }
    }
}

/// A handful of books fanned out, the Kernel mark on the front one. Opens once; held still with Reduce Motion.
private struct CoverFan: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var open = false
    private static let cloth: [Color] = [.init(red: 0.29, green: 0.16, blue: 0.06), .init(red: 0.56, green: 0.32, blue: 0.09), .init(red: 0.69, green: 0.42, blue: 0.13)]
    var body: some View {
        ZStack {
            ForEach(-3...3, id: \.self) { book($0) }
        }
        .padding(.bottom, 16)   // the turned corners hang lower than the front book
        .onAppear { if still { open = true } else { withAnimation(.spring(duration: 0.8, bounce: 0.25).delay(0.15)) { open = true } } }
        .accessibilityHidden(true)
    }

    // Its own function with typed steps: as one expression, CI's Xcode gives up type-checking it.
    private func book(_ i: Int) -> some View {
        let depth: Int = abs(i)
        let cloth: Color = i == 0 ? amber : Self.cloth[3 - depth]
        let turn: Double = open ? Double(i) * 11 : 0
        let slide: CGFloat = open ? CGFloat(i) * 16 : 0
        return RoundedRectangle(cornerRadius: 6).fill(cloth)
            .overlay { if i == 0 { KernelMark(side: 88, color: onAmber) } }
            .frame(width: 96, height: 144)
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

/// The plain capsule: an outline, no fill.
private struct OutlineCapsule: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.kernel(.body, weight: .semibold))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .overlay(Capsule().strokeBorder(Color.secondary.opacity(0.5), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
