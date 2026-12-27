import SwiftUI

/// The library's order, and on iPhone and iPad covers or a list.
struct SortMenu: View {
    @AppStorage("kernel.sort") private var sort = "recent"
    @AppStorage("kernel.covers") private var covers = true

    var body: some View {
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

#if os(macOS)
/// The Mac's sidebar buttons, along the bottom: your profile (Settings), then highlights, sort and add.
struct SidebarBar: View {
    let auth: AuthStore
    let store: DataStore
    @Binding var account: Bool
    @Binding var add: Bool
    @State private var highlights = false

    var body: some View {
        HStack(spacing: 14) {
            Button { account = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: auth.isSignedIn ? "person.crop.circle.fill" : "person.crop.circle").font(.title2)
                    Text(auth.isSignedIn ? auth.handle : String(localized: "Sign in")).font(.kernel(.body, weight: .medium)).lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .help("Settings").accessibilityLabel(auth.isSignedIn ? "Account" : "Sign in")
            Spacer(minLength: 0)
            if store.summaryIndex.contains(where: { !($0.listen?.marks ?? []).isEmpty }) {
                Button { highlights = true } label: { Image(systemName: "highlighter") }.help("Highlights").accessibilityLabel("Highlights")
            }
            if store.summaryIndex.count > 1 { SortMenu().menuStyle(.button).menuIndicator(.hidden).fixedSize().help("Sort") }
            if auth.isSignedIn { Button { add = true } label: { Image(systemName: "plus") }.help("Add a book").accessibilityLabel("Add a book") }
        }
        .buttonStyle(.borderless).imageScale(.large)
        .padding(.horizontal, 14).frame(height: 44)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
        .sheet(isPresented: $highlights) { HighlightsView(store: store) }
    }
}
#endif
