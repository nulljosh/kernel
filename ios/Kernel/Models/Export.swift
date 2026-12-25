import Foundation

extension DataStore {
    /// Everything you have in one zip: a Markdown file per book with its chapter notes, your highlights and notes
    /// together, every row as JSON (positions, collections, share links), and your Goodreads shelves if this device
    /// has them. Same contents as the web's export. Nil if the zip could not be made.
    func writeExport() -> URL? {
        let fm = FileManager.default, tmp = fm.temporaryDirectory
        let day = Date.now.formatted(.iso8601.year().month().day())
        let dir = tmp.appending(path: "Kernel \(day)", directoryHint: .isDirectory)
        try? fm.removeItem(at: dir); try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        for e in summaryIndex {
            let notes = (e.notes ?? [:]).filter { Int($0.key) != nil }.sorted   // "finished" and "full" are marks, not notes
                 { (Int($0.key) ?? 0) < (Int($1.key) ?? 0) }
                .map { "## Note, chapter \((Int($0.key) ?? 0) + 1)\n\n\($0.value)" }.joined(separator: "\n\n")
            try? "# \(e.title)\n\n\(e.content)\n\(notes.isEmpty ? "" : "\n\(notes)\n")".write(to: dir.appending(path: "\(e.slug).md"), atomically: true, encoding: .utf8)
        }
        try? exportMarkdown(summaryIndex).write(to: dir.appending(path: "Highlights.md"), atomically: true, encoding: .utf8)
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? enc.encode(summaryIndex).write(to: dir.appending(path: "kernel.json"))
        if let g = Goodreads.shared.data { try? enc.encode(g.shelves).write(to: dir.appending(path: "goodreads.json")) }
        // ponytail: reading a folder "for uploading" is the system's own zipper; no zip library needed.
        var out: URL?
        NSFileCoordinator().coordinate(readingItemAt: dir, options: .forUploading, error: nil) { zipped in
            let dest = tmp.appending(path: "Kernel \(day).zip")
            try? fm.removeItem(at: dest)
            if (try? fm.copyItem(at: zipped, to: dest)) != nil { out = dest }
        }
        return out
    }
}

extension SummaryEntry {
    /// The due date as an iCalendar file: one all-day event, with a reminder at 9 the morning before. Same file as
    /// dueCalendar in due.js; change both together. Nil if no day is set.
    func dueCalendar(now: Date = .now) -> String? {
        guard due != nil, let day = notes?["due"] else { return nil }
        let name = title.replacingOccurrences(of: #"([\\;,])"#, with: #"\\$1"#, options: .regularExpression)
            .replacingOccurrences(of: #"\s*\n\s*"#, with: #"\\n"#, options: .regularExpression)
        let summary = "SUMMARY:Due back: \(name)".replacingOccurrences(of: ".{60}(?=.)", with: "$0\r\n ", options: .regularExpression)   // long lines are folded
        let stamp = ISO8601DateFormatter().string(from: now).filter { $0 != "-" && $0 != ":" }
        return ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Kernel//Due dates//EN", "BEGIN:VEVENT",
                "UID:due-\(rowID ?? slug)@kernel.jaybulb.com", "DTSTAMP:\(stamp)",
                "DTSTART;VALUE=DATE:\(day.filter { $0 != "-" })", summary, "TRANSP:TRANSPARENT",
                "BEGIN:VALARM", "ACTION:DISPLAY", "DESCRIPTION:Library book due tomorrow", "TRIGGER:-PT15H", "END:VALARM",
                "END:VEVENT", "END:VCALENDAR", ""].joined(separator: "\r\n")
    }
}
