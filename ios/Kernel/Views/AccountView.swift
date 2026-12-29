import AuthenticationServices
import SwiftUI
import UserNotifications

/// Sign in, sign up, and account deletion.
///
/// Auth is optional on purpose: the rankings, library and picks are all bundled and
/// readable signed-out. Signing in only adds your own summaries. An app that shows a
/// stranger nothing but a login wall is the Guideline 4.2 risk this avoids.
struct AccountView: View {
    @Environment(\.colorScheme) var colorScheme
    let auth: AuthStore
    let store: DataStore
    var inTab = false   // the iPhone's Settings tab: nothing to close, and it leaves room for the player
    @Environment(\.dismiss) private var dismiss

    @State private var path: [SettingsPage] = UserDefaults.standard.string(forKey: "UITEST_PAGE").flatMap(SettingsPage.init).map { [$0] } ?? []   // screenshots open on a page
    @State var email = ""
    @State var password = ""
    @State var isSigningUp = false
    @State var message: String?
    @State var busy = false
    @State var confirmDelete = ""
    @State var showDelete = false
    @State var username = ""
    @State var goodreads = ""
    @State var exportZip: URL?
    @State var nudge = Nudge.enabled
    @State var showGoodreads = false
    @State var importingCSV = false
    @State var showStorage = false
    @State var showPro = false
    @State var subscribed = false
    @AppStorage("kernel.nudgeHour") var nudgeHour = 9
    @AppStorage("kernel.recap") var recap = false
    @State var usage: VoiceUsage?
    @State var usageChecked = false
    @AppStorage("spine-theme") var theme: String = "system"
    @State var newEmail = ""
    @State var newPassword = ""

    var generated: Bool { auth.user?.userMetadata["avatar_source"]?.stringValue == "generated" }
    var linkedPhoto: String? {
        auth.user?.userMetadata["goodreads_avatar"]?.stringValue
    }
    var goodreadsProfile: [String: AnyJSON]? { auth.user?.userMetadata["goodreads_profile"]?.objectValue }

    /// Photo, genres, about, interests and best quote from the public profile, saved with the link.
    func goodreadsMeta(_ id: String) async -> [String: AnyJSON] {
        guard let url = URL(string: "https://kernel.jaybulb.com/api/goodreads?user=\(id)&profile=1"),
              let (data, resp) = try? await URLSession.shared.data(from: url), (resp as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONDecoder().decode(AnyJSON.self, from: data), let o = json.objectValue, o["name"]?.stringValue != nil else { return [:] }
        var profile: [String: AnyJSON] = [:]
        for k in ["about", "interests", "genres", "quote"] { profile[k] = o[k] ?? .null }
        return ["goodreads_avatar": o["avatar"] ?? .null, "goodreads_profile": .object(profile)]
    }

    func saveGoodreads() {
        let id = goodreads.firstMatch(of: /(\d{3,})/).map { String($0.1) }
        run {
            if !goodreads.trimmingCharacters(in: .whitespaces).isEmpty && id == nil { return "That does not look like a Goodreads profile link." }
            var meta: [String: AnyJSON] = ["goodreads": id.map { .string($0) } ?? .null]
            if let id { meta.merge(await goodreadsMeta(id)) { _, new in new } } else { meta["goodreads_avatar"] = .null; meta["goodreads_profile"] = .null }
            try await auth.setMetadata(meta)
            await store.loadGoodreads(id)
            return id == nil ? "Unlinked." : "Linked. \(store.goodreadsQueue.count) books read, not here yet."
        }
    }

    func saveUsername() {
        let u = username.lowercased().filter { $0.isLetter || $0.isNumber || "._-".contains($0) }.prefix(32)
        guard !u.isEmpty else { username = auth.handle; return }
        run { try await auth.setMetadata(["username": .string(String(u))]); username = auth.handle; return "Username saved." }
    }

    var body: some View {
        #if os(macOS)
        // A Mac sheet grows to its content; this one is taller than most windows, so the form
        // scrolls inside a fixed frame with Done in its own bar along the bottom. Escape closes it.
        VStack(spacing: 0) {
            content.frame(height: 552)   // the stack is greedy; pin it so the Done row stays inside the 600
            if !inTab { Divider(); HStack {
                if !path.isEmpty { Button("Back") { path.removeLast() }.keyboardShortcut("[") }   // a Mac sheet has no title bar to hold one
                Spacer(); Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
                .padding(.horizontal, 20).frame(height: 47) }
        }
        .frame(width: 520, height: inTab ? 552 : 600)
        .preferredColorScheme(scheme(for: theme))
        #else
        content.preferredColorScheme(scheme(for: theme))
        #endif
    }

    private var content: some View {
        NavigationStack(path: $path) {
            Group {
                if auth.isSignedIn {
                    Form { menu }
                    #if os(macOS)
                    // The default Mac form style is a fixed grid: no scrolling, headers and footers
                    // as single truncated lines. Grouped scrolls and wraps, the way iOS already does.
                    .formStyle(.grouped)
                    #endif
                    .navigationDestination(for: SettingsPage.self) {
                        #if os(macOS)
                        page($0).navigationBarBackButtonHidden()   // the bottom bar has Back, with its shortcut
                        #else
                        page($0)
                        #endif
                    }
                    .navigationTitle("Settings")
                } else {
                    authScreen
                        #if os(iOS)
                        .navigationBarTitleDisplayMode(.inline)
                        #endif
                }
            }
            #if os(iOS)
            .toolbar {
                if !inTab { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
            }
            .roomForPlayer()
            #endif
            .disabled(busy)
        }
        .onChange(of: auth.isSignedIn) { path = [] }   // signing out or deleting the account leaves its page
    }

    // MARK: - Plumbing

    /// Every button is the same shape: disable the form, run one throwing call, show
    /// either the message it returns or the error it threw. Worth the six lines to keep
    /// that out of each call site.
    func run(_ work: @escaping () async throws -> String?) {
        busy = true
        message = nil
        Task {
            do {
                message = try await work()
            } catch {
                message = error.localizedDescription
            }
            busy = false
        }
    }
}
