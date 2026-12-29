import SwiftUI
import UserNotifications

/// The pages behind the rows of Settings. Each holds one thing, so the first screen stays a short menu.
enum SettingsPage: String, Hashable {
    case account = "Account", goodreads = "Goodreads", notifications = "Notifications", data = "Data"
    var title: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

extension AccountView {
    /// The menu: you, your voices, your goal, a row for each page, then how it looks.
    @ViewBuilder
    var menu: some View {
        Section {
            NavigationLink(value: SettingsPage.account) {
                HStack(spacing: 14) {
                    avatar
                    VStack(alignment: .leading, spacing: 2) {
                        Text(auth.handle).font(.kernel(.headline)).lineLimit(1)
                        Text(auth.email ?? "").font(.kernel(.footnote)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }

        Section("Listening") {
            // The meter is for people who have the natural voices; for anyone else it would promise chapters they can't play.
            if ProOffer.shared.unlocked != true {
                EmptyView()
            } else if let usage {
                VStack(alignment: .leading, spacing: 6) {
                    Text(usage.chaptersLeft == 0 ? "Natural voices are used up for now. The device voice takes over."
                         : "About \(usage.chaptersLeft) chapters of natural voice left").font(.kernel(.subheadline))
                    ProgressView(value: usage.monthFraction)
                }
                .padding(.vertical, 2)
            } else {
                Text(usageChecked ? "Natural voice usage is unavailable right now." : "Checking natural voice usage").foregroundStyle(.secondary)
            }
            Button { showPro = true } label: {
                LabeledContent { Text(subscribed ? "On" : "Natural voices") } label: { Label("Kernel Pro", systemImage: "waveform") }
                    .accessibilityElement(children: .combine)
            }
            .accessibilityIdentifier("kernel-pro").macRow()
            .sheet(isPresented: $showPro) { ProView() }
            .task(id: showPro) {
                // One no is not final. Asked once, just after a launch, the test store had nothing for a plan bought a
                // minute before (CI, 2026-12-29), and the row kept saying Natural voices to someone who pays. So it asks
                // again every few seconds, for a minute or until a yes.
                for _ in 0..<20 {
                    let on = await API.subscription() != nil
                    if Task.isCancelled { break }   // Settings closed, or the plans opened or closed and this started over
                    subscribed = on
                    if on { break }
                    try? await Task.sleep(for: .seconds(3))
                }
            }
            Picker(selection: Binding(get: { Goal.shared.target }, set: { m in Task { await Goal.shared.set(m) } })) {
                Text("Off").tag(0)
                ForEach([15, 30, 60, 120], id: \.self) { Text("\($0) min").tag($0) }
            } label: { Label("Weekly goal", systemImage: "target") }
        }
        .task { usage = await Narrator.usage(); usageChecked = true }

        Section {
            row(.goodreads, "books.vertical", value: Goodreads.shared.data.map { "\($0.shelves["read"]?.count ?? 0)" })
            row(.notifications, "bell")
            row(.data, "externaldrive")
        }

        Section("Appearance") { AppearanceTiles(theme: $theme) }
        .task {
            guard let id = auth.user?.userMetadata["goodreads"]?.stringValue, goodreadsProfile == nil else { return }
            let meta = await goodreadsMeta(id)
            if !meta.isEmpty { try? await auth.setMetadata(meta) }
        }
    }

    private func row(_ page: SettingsPage, _ icon: String, value: String? = nil) -> some View {
        NavigationLink(value: page) {
            LabeledContent { if let value { Text(value) } } label: { Label(page.title, systemImage: icon) }
        }
    }

    /// One page: its rows, then whatever the last button had to say.
    func page(_ page: SettingsPage) -> some View {
        Form {
            switch page {
            case .account: account
            case .goodreads: goodreadsLink
            case .notifications: notifications
            case .data: data
            }
            if let message {
                Section { Text(message).font(.kernel(.footnote)).foregroundStyle(.secondary) }
            }
        }
        #if os(macOS)
        .formStyle(.grouped).macRow()
        #else
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationTitle(page.title)
        .roomForPlayer()
        .disabled(busy)
        .onDisappear { message = nil; showDelete = false; confirmDelete = ""; newPassword = "" }   // nothing typed waits behind the menu
    }

    private var avatar: some View {
        AvatarView(svg: generated ? auth.user?.userMetadata["avatar"]?.stringValue : (linkedPhoto == nil ? AvatarArt.svg(seed: auth.user?.email ?? "") : nil),
                   initial: String(auth.email?.first ?? "?"), photo: generated ? nil : linkedPhoto)
    }

    // MARK: - Account

    @ViewBuilder
    private var account: some View {
        // Same profile the web shows at profile.html?u=<username>: username + avatar live in
        // auth user_metadata, so both read and write the same fields.
        Section {
            HStack(spacing: 14) {
                Button { run { try await auth.setMetadata(["avatar": .string(AvatarArt.svg()), "avatar_source": .string("generated")]); return nil } } label: {
                    avatar
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Generate a new avatar")
                VStack(alignment: .leading, spacing: 4) {
                    TextField("Username", text: $username, onCommit: saveUsername)
                        .font(.kernel(.headline))
                        .labelsHidden().textFieldStyle(.plain)   // the Mac grouped form would split it into label and field
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .onSubmit(saveUsername)
                        #endif
                    Text("kernel.jaybulb.com/profile?u=\(auth.handle)").font(.kernel(.caption2)).foregroundStyle(.secondary)
                    Text("Tap the avatar for a new one.").font(.kernel(.caption2)).foregroundStyle(.secondary)
                }
            }
            .onAppear { username = auth.handle }
            LabeledContent("Email", value: auth.email ?? "—")
            LabeledContent("Books", value: "\(store.summaryIndex.count)")
            if let q = goodreadsProfile?["quote"]?.objectValue, let text = q["text"]?.stringValue {
                Text("\u{201C}\(text)\u{201D}" + (q["author"]?.stringValue.map { " \($0)" } ?? ""))
                    .font(.kernelItalic(.footnote)).foregroundStyle(.secondary)
            }
            if let about = goodreadsProfile?["about"]?.stringValue { LabeledContent("About", value: about) }
            if let interests = goodreadsProfile?["interests"]?.stringValue { LabeledContent("Interests", value: interests) }
            if let genres = goodreadsProfile?["genres"]?.arrayValue?.compactMap(\.stringValue), !genres.isEmpty {
                LabeledContent("Favorite genres", value: genres.joined(separator: ", "))
            }
        }

        Section("Credentials") {
            TextField("New email", text: $newEmail).textContentType(.emailAddress).autocorrectionDisabled()
            SecureField("New password", text: $newPassword, prompt: Text("8+ characters")).textContentType(.newPassword)
            Button("Update") {
                run {
                    try await auth.updateCredentials(email: newEmail.isEmpty ? nil : newEmail, password: newPassword.isEmpty ? nil : newPassword)
                    let note = [newEmail.isEmpty ? nil : "Confirmation sent to \(newEmail).", newPassword.isEmpty ? nil : "Password updated."].compactMap { $0 }.joined(separator: " ")
                    newEmail = ""; newPassword = ""
                    return note
                }
            }
            .disabled(newEmail.isEmpty && (newPassword.isEmpty || newPassword.count < 8))
            Button("Email me a reset link") { run { try await auth.resetPassword(email: auth.user?.email ?? ""); return "Reset link sent." } }
        }

        Section {
            Button("Sign out") {
                run {
                    try await auth.signOut()
                    store.clearSummaries()
                    return nil
                }
            }
        }

        Section {
            if showDelete {
                TextField("Type DELETE to confirm", text: $confirmDelete)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.characters)
                    #endif
                Button("Delete my account", role: .destructive) {
                    run {
                        try await auth.deleteAccount()
                        store.clearSummaries()
                        return nil
                    }
                }
                .disabled(confirmDelete != "DELETE")
            } else {
                Button("Delete account", role: .destructive) { showDelete = true }
            }
        } footer: {
            Text("Deletes your account and every book in it, immediately and permanently. There is no undo. Export first if you want a copy.")
        }
    }

    // MARK: - Goodreads

    private var goodreadsLink: some View {
        Section {
            let gr = Goodreads.shared
            if let d = gr.data {
                LabeledContent(gr.imported ? "Imported" : "Signed in", value: "\(d.shelves["read"]?.count ?? 0) read · \(d.shelves["currently-reading"]?.count ?? 0) reading")
                if !gr.imported {
                    Button(gr.syncing ? "Syncing…" : "Sync now", systemImage: "arrow.triangle.2.circlepath") {
                        Task { await gr.sync(); await store.loadGoodreads(auth.user?.userMetadata["goodreads"]?.stringValue) }
                    }
                    .disabled(gr.syncing)
                }
                Button(gr.imported ? "Remove the import" : "Sign out of Goodreads", role: .destructive) {
                    Task { await gr.signOut(); await store.loadGoodreads(auth.user?.userMetadata["goodreads"]?.stringValue) }
                }
            } else {
                Button("Sign in to Goodreads", systemImage: "person.badge.key") { showGoodreads = true }
                // A private profile: Goodreads' own export file instead of a sign-in.
                Button("Import a Goodreads export", systemImage: "doc.badge.plus") { importingCSV = true }
                    .fileImporter(isPresented: $importingCSV, allowedContentTypes: [.commaSeparatedText]) { r in
                        guard let url = try? r.get() else { return }
                        let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
                        if let text = try? String(contentsOf: url, encoding: .utf8), gr.importExport(text) {
                            Task { await store.loadGoodreads(auth.user?.userMetadata["goodreads"]?.stringValue) }
                        }
                    }
            }
            if let e = gr.error { Text(e).font(.kernel(.footnote)).foregroundStyle(.secondary) }
            TextField("Goodreads profile link", text: $goodreads, onCommit: saveGoodreads)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
                #endif
        } header: {
            Text("Goodreads")
        } footer: {
            Text("Opens Goodreads' own sign-in. Shelves, ratings, reviews and progress are read on this device; your Goodreads login never reaches Kernel.")
        }
        .onAppear { goodreads = auth.user?.userMetadata["goodreads"]?.stringValue.map { "goodreads.com/user/show/\($0)" } ?? "" }
        .sheet(isPresented: $showGoodreads) {
            GoodreadsSignIn {
                // Signed in: link the profile too (photo, quote) if it was not linked yet, then refresh the shelves.
                if goodreads.isEmpty, let u = Goodreads.shared.data?.user { goodreads = "goodreads.com/user/show/\(u)"; saveGoodreads() }
                else { Task { await store.loadGoodreads(auth.user?.userMetadata["goodreads"]?.stringValue) } }
            }
        }
    }

    // MARK: - Notifications

    private var notifications: some View {
        Section {
            Toggle("Daily review nudge", isOn: Binding(get: { nudge }, set: { on in
                Task { nudge = await Nudge.enable(on, entries: store.summaryIndex) }
            }))
            Picker("Morning line at", selection: Binding(get: { nudgeHour }, set: { h in nudgeHour = h; Task { await Nudge.schedule(store.summaryIndex) } })) {
                ForEach([7, 8, 9, 10, 12], id: \.self) { h in Text(Calendar.current.date(bySettingHour: h, minute: 0, second: 0, of: .now)!, style: .time).tag(h) }
            }
            .disabled(!nudge)
            Toggle("Weekly recap", isOn: Binding(get: { recap }, set: { on in
                recap = on
                Task { if on { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }; await Nudge.recap() }
            }))
        } header: {
            Text("Notifications")
        } footer: {
            Text("Each morning at the hour you pick, one of your highlights or a line from one of your books; tap it to open the book. Nothing arrives before that hour. The weekly recap comes on the week's last evening with your minutes and days. Nothing leaves this device.")
        }
    }

    // MARK: - Data

    private var data: some View {
        Section {
            if let exportZip {
                ShareLink(item: exportZip) { Label("Export everything", systemImage: "square.and.arrow.up") }
            }
            Button("Storage on this device", systemImage: "internaldrive") { showStorage = true }
                .sheet(isPresented: $showStorage) { StorageView(store: store) }
            if !ErrorLog.isEmpty {
                ShareLink(item: ErrorLog.export()) { Label("Export error log", systemImage: "doc.text.magnifyingglass") }
            }
        } header: {
            Text("Data")
        } footer: {
            Text("One zip: every book with its notes, your highlights, all your data and your Goodreads shelves. Yours to keep. The error log lists what went wrong lately, on this device only; send it with a bug report.")
        }
        .task(id: store.summaryIndex.count) { exportZip = store.writeExport() }
    }
}
