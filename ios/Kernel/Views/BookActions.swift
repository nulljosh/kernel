import SwiftUI
import UniformTypeIdentifiers

// Actions under a book's title, split out of SummaryDetailView.swift.

/// Which collection the book is in: pick one, make a new one, or none.
struct CollectionMenu: View {
    let store: DataStore, slug: String, current: String?
    @State private var naming = false
    @State private var newCollection = ""
    @State private var dating = false

    var body: some View {
        Menu {
            ForEach(store.collections, id: \.self) { n in
                Button { Task { await store.setCollection(n, for: slug) } } label: { if n == current { Label(n, systemImage: "checkmark") } else { Text(n) } }
            }
            Button("New collection…", systemImage: "plus") { newCollection = ""; naming = true }
            if current != nil { Button("Remove from \(current!)", systemImage: "minus.circle", role: .destructive) { Task { await store.setCollection(nil, for: slug) } } }
            Divider()
            WholeBookButton(store: store, slug: slug)
            PartialButton(store: store, slug: slug)
            Button("Due back", systemImage: "calendar") { dating = true }
            if let ics = store.summary(for: slug)?.dueCalendar() { CalendarFileButton(ics: ics) }
        } label: {
            HStack(spacing: 4) { Image(systemName: "folder"); current.map(Text.init(verbatim:)) ?? Text("Add to a collection") }
        }
        .font(.kernel(.footnote)).menuStyle(.button).buttonStyle(.borderless)
        .accessibilityLabel(current.map { "Collection, \($0)" } ?? "Add to a collection")
        .alert("New collection", isPresented: $naming) {
            TextField("Name", text: $newCollection)
            Button("Cancel", role: .cancel) {}
            Button("Add") { Task { await store.setCollection(newCollection, for: slug) } }
        }
        .sheet(isPresented: $dating) { DueSheet(store: store, slug: slug, due: store.summary(for: slug)?.due) }
    }
}

/// Borrowed from a library: the day it is due back, kept in the row's notes under "due" (same key as the web). Remove it when returned.
struct DueSheet: View {
    let store: DataStore, slug: String, due: Date?
    @Environment(\.dismiss) private var dismiss
    @State private var day: Date

    init(store: DataStore, slug: String, due: Date?) {
        self.store = store; self.slug = slug; self.due = due
        _day = State(initialValue: due ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Due back", selection: $day, displayedComponents: .date)
                if due != nil { Button("Remove", role: .destructive) { save("") } }
            }
            .formStyle(.grouped)
            .navigationTitle("Due back")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save(SummaryEntry.dueDay.string(from: day)) } }
            }
        }
        .presentationDetents([.medium])
        #if os(macOS)
        .frame(minWidth: 360, minHeight: 200)
        #endif
    }

    private func save(_ v: String) {
        Task { await store.setNote(v, key: "due", for: slug) }
        dismiss()
    }
}

/// The due date as a calendar file: opened in the calendar app on the Mac, handed to the share sheet elsewhere.
struct CalendarFileButton: View {
    let ics: String

    var body: some View {
        #if os(macOS)
        Button("Calendar file", systemImage: "calendar.badge.plus") {
            let file = FileManager.default.temporaryDirectory.appending(path: "due-back.ics")
            if (try? ics.write(to: file, atomically: true, encoding: .utf8)) != nil { NSWorkspace.shared.open(file) }
        }
        #else
        ShareLink(item: CalendarExport(text: ics), preview: SharePreview("due-back.ics")) { Label("Calendar file", systemImage: "calendar.badge.plus") }
        #endif
    }
}

struct CalendarExport: Transferable {
    let text: String
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: UTType(filenameExtension: "ics") ?? .calendarEvent) { Data($0.text.utf8) }
            .suggestedFileName("due-back.ics")
    }
}

/// Finished: mark the book done, or not. The day is kept in the row's notes under "finished" (DataStore.setFinished).
struct FinishedButton: View {
    let store: DataStore, slug: String

    var body: some View {
        let done = store.summary(for: slug)?.finished != nil
        Button { Task { await store.setFinished(!done, for: slug) } } label: {
            HStack(spacing: 4) { Image(systemName: done ? "checkmark.circle.fill" : "checkmark.circle"); Text(done ? "Finished" : "Mark finished") }
        }
        .font(.kernel(.footnote)).buttonStyle(.borderless)
        .accessibilityLabel(done ? "Finished. Tap to mark not finished." : "Mark finished")
    }
}

/// The book itself or a summary of it. New imports are marked; a book added word for word before 20.3 is not, so you can say so.
struct WholeBookButton: View {
    let store: DataStore, slug: String

    var body: some View {
        let full = store.summary(for: slug)?.full == true
        Button(full ? "This is a summary" : "This is the whole book", systemImage: full ? "text.alignleft" : "headphones") { Task { await store.setFull(!full, for: slug) } }
    }
}

/// Partly added: you say some chapters are missing, kept in the row's notes under "partial" (same key as the web).
struct PartialButton: View {
    let store: DataStore, slug: String

    var body: some View {
        let partial = store.summary(for: slug)?.partial == true
        Button(partial ? "All chapters are here" : "Some chapters are missing", systemImage: partial ? "circle.fill" : "circle.lefthalf.filled") { Task { await store.setNote(partial ? "" : "1", key: "partial", for: slug) } }
    }
}

extension DataStore {
    /// Finished: the day you marked it done, in its notes under "finished" (no new column; same key as the web).
    func setFinished(_ on: Bool, for slug: String) async {
        await setNote(on ? String(ISO8601DateFormatter().string(from: .now).prefix(10)) : "", key: "finished", for: slug)
    }
    /// The book itself, not a summary: so a share link stops working.
    func setFull(_ on: Bool, for slug: String) async {
        if on { await stopSharing(slug) }
        if Speaker.shared.slug == slug { Speaker.shared.unload() }
        await setNote(on ? "1" : "", key: "full", for: slug)
    }
}

/// The chapters a partly added book lacks, under the ones it has.
struct MissingChapters: View {
    let names: [String]
    var body: some View {
        if !names.isEmpty {
            Section("Missing chapters") {
                ForEach(names, id: \.self) { Text(verbatim: $0).foregroundStyle(.secondary).selectionDisabled() }
            }
        }
    }
}
