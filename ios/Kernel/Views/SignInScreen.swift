import AuthenticationServices
import SwiftUI

// Split out of AccountView.swift.
extension AccountView {
    // MARK: - Signed out

    /// Matches the web sign-in: icon, bold title, Apple first, then email and password, one orange pill.

    var authScreen: some View {
        ScrollView {
            VStack(spacing: 14) {
                // The app icon, as on the web sign-in: the white mark on the gold tile.
                KernelMark(side: 56, color: .white)
                    .frame(width: 72, height: 72)
                    .background(LinearGradient(colors: [Color(red: 0.96, green: 0.72, blue: 0.24), Color(red: 0.79, green: 0.48, blue: 0)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .accessibilityHidden(true)
                    .padding(.top, 12)
                Text(isSigningUp ? "Create your account" : "Sign in to Kernel")
                    .font(.kernel(.title, weight: .semibold)).tracking(-0.8)
                    .multilineTextAlignment(.center)
                Text(isSigningUp ? "The books you own, read to you. Private to your account." : "Your books. Private to your account.")
                    .font(.kernel(.subheadline)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .padding(.bottom, 8)

                if !isSigningUp && auth.hasSavedBiometricCredentials() {
                    Button {
                        run { try await auth.biometricLogin(); return nil }
                    } label: {
                        Label("Sign in with Face ID", systemImage: "faceid").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered).clipShape(Capsule())
                }

                SignInWithAppleButton(.continue) { auth.prepareApple($0) } onCompletion: { result in
                    run {
                        guard try await auth.signInWithApple(result) else { return nil }
                        await store.loadSummaries()
                        return nil
                    }
                }
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: 46)
                .clipShape(Capsule())

                HStack(spacing: 10) {
                    Rectangle().fill(.quaternary).frame(height: 1)
                    Text("or").font(.kernel(.footnote)).foregroundStyle(.secondary)
                    Rectangle().fill(.quaternary).frame(height: 1)
                }
                .padding(.vertical, 4)

                TextField("Email", text: $email)
                    .textContentType(.emailAddress)
                    #if os(iOS)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    #endif
                    .autocorrectionDisabled()
                    .textFieldStyle(.plain).padding(12)
                    .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                SecureField(isSigningUp ? "Password, 8 characters or more" : "Password", text: $password)
                    .textContentType(isSigningUp ? .newPassword : .password)
                    .textFieldStyle(.plain).padding(12)
                    .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button {
                    run {
                        if isSigningUp {
                            let live = try await auth.signUp(email: email, password: password)
                            if !live { return "Check your email to confirm the account, then sign in." }
                        } else {
                            try await auth.signIn(email: email, password: password)
                        }
                        await store.loadSummaries()
                        return nil
                    }
                } label: {
                    Text(isSigningUp ? "Create account" : "Sign in")
                        .font(.kernel(.body, weight: .medium)).foregroundStyle(onAmber)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(amber, in: Capsule())
                }
                .buttonStyle(.plain)
                .opacity(email.isEmpty || password.isEmpty ? 0.5 : 1)
                .disabled(email.isEmpty || password.isEmpty)

                if let message {
                    Text(message).font(.kernel(.footnote)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }

                HStack {
                    if !isSigningUp {
                        Button("Forgot password?") {
                            run {
                                try await auth.resetPassword(email: email)
                                return "Reset link sent to \(email)."
                            }
                        }
                        .disabled(email.isEmpty)
                    }
                    Spacer()
                    Button(isSigningUp ? "Have an account? Sign in" : "New here? Create an account") {
                        isSigningUp.toggle()
                        message = nil
                    }
                }
                .font(.kernel(.footnote)).foregroundStyle(.secondary)
                .buttonStyle(.plain)

            }
            .frame(maxWidth: 380)
            .padding(.horizontal, 24).padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
    }
}
