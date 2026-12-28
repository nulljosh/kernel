#if os(macOS) && DEBUG
import SwiftUI

// Every Mac screen on the screenshot shelf, for a look without running the app.
@MainActor private func shelf(_ more: [String: Any] = [:]) -> some View {
    UserDefaults.standard.register(defaults: ["UITEST_SNAPSHOT": true, "kernel.onboarded": true].merging(more) { _, b in b })
    return LibraryView().frame(width: 1300, height: 850).tint(amber).font(.kernel(.body))
}

#Preview("Covers") { shelf() }
#Preview("Book") { shelf(["UITEST_OPEN": "the-art-of-war"]) }
#Preview("Chapter") { shelf(["UITEST_OPEN": "data-science", "UITEST_CHAPTER": "1"]) }
#Preview("Player") { shelf(["UITEST_PLAYER": true]) }
#Preview("Settings") { let _ = shelf(); AccountView(auth: AuthStore(), store: DataStore.shared) }
#Preview("Settings account") { let _ = shelf(["UITEST_PAGE": "Account"]); AccountView(auth: AuthStore(), store: DataStore.shared) }
#Preview("Add a book") { let _ = shelf(); AddPagesView(store: DataStore.shared) }
#Preview("Sign in") { SignInGate(auth: AuthStore(), store: DataStore.shared, sample: {}).frame(width: 1300, height: 850) }
#Preview("Highlights") { let _ = shelf(); HighlightsView(store: DataStore.shared).tint(amber) }
#Preview("Pro") { ProView().tint(amber) }
#Preview("Full player") { let _ = shelf(["UITEST_PLAYER": true]); NowPlaying(store: DataStore.shared).tint(amber) }
#Preview("One page") { let _ = shelf(); OnePage(markdown: DataStore.shared.summaryMarkdown(for: "data-science")).tint(amber) }
#Preview("Welcome") { OnboardingView(finish: { _ in }) }
#endif
