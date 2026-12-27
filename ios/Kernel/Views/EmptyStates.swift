import SwiftUI

/// The library could not load and nothing is kept on this device yet: say so plainly and offer another try.
struct LoadFailed: View {
    let retry: () async -> Void
    @State private var trying = false
    var body: some View {
        ContentUnavailableView {
            Label("Could not reach your library", systemImage: "wifi.exclamationmark")
        } description: {
            Text("Check your connection, then try again.")
        } actions: {
            Button(trying ? "Trying…" : "Try again") { Task { trying = true; await retry(); trying = false } }
                .disabled(trying)
        }
    }
}

/// Signed out: two ways in.
struct SignedOut: View {
    let signIn: () -> Void
    let sample: () -> Void
    var body: some View {
        ContentUnavailableView {
            Label("Your books, read to you", systemImage: "headphones")
        } description: {
            Text("Sign in, add a PDF or EPUB you own, and press play.")
        } actions: {
            Button("Sign in", action: signIn)
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large).tint(amber).modifier(OnAmber())
            Button("Try a sample chapter", action: sample)
        }
    }
}

#if os(macOS)
/// The Mac window before anyone signs in: sign in or create an account, with one free chapter to try.
struct SignInGate: View {
    let auth: AuthStore
    let store: DataStore
    let sample: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            AccountView(auth: auth, store: store, inTab: true)
            Button("Try a sample chapter", action: sample).macRow().fixedSize()
            Spacer(minLength: 0)
        }
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("Kernel")
    }
}
#endif

extension View {
    /// A button in a Mac form reads as a row in the accent colour, like iPhone, not a grey push button.
    @ViewBuilder func macRow() -> some View {
        #if os(macOS)
        buttonStyle(RowButton())
        #else
        self
        #endif
    }
}

struct RowButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration c: Configuration) -> some View {
        c.label.foregroundStyle(!enabled ? AnyShapeStyle(.tertiary) : c.role == .destructive ? AnyShapeStyle(.red) : AnyShapeStyle(amber))
            .opacity(c.isPressed ? 0.5 : 1)
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
    }
}
