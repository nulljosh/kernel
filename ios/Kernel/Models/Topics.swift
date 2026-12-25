import Foundation

/// Browse by topic: a book's topics from its title, on the device, from topics.json (the same list topics.js reads).
/// A book can sit in more than one topic.
enum Topics {
    /// Topic names in file order, each with one case-insensitive whole-word pattern.
    static let all: [(name: String, re: NSRegularExpression)] = {
        guard let url = Bundle.main.url(forResource: "topics", withExtension: "json"), let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: [String]] else { return [] }
        // JSONSerialization drops key order, so read the names in the order the file lists them.
        let text = String(decoding: data, as: UTF8.self)
        return obj.keys.sorted { text.range(of: "\"\($0)\"")!.lowerBound < text.range(of: "\"\($1)\"")!.lowerBound }.compactMap { name in
            (try? NSRegularExpression(pattern: "\\b(?:\(obj[name]!.joined(separator: "|")))\\b", options: .caseInsensitive)).map { (name, $0) }
        }
    }()

    static func of(_ title: String) -> [String] {
        all.filter { $0.re.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)) != nil }.map(\.name)
    }

    /// Whether a book stays under a Show filter: all, started, new, finished, partial, due or "topic:<name>". Same as keeps in topics.js.
    static func keep(_ show: String, _ e: SummaryEntry) -> Bool {
        switch show {
        case "started": e.started
        case "new": !e.begun && e.finished == nil
        case "finished": e.finished != nil
        case "partial": e.partial
        case "due": e.due != nil
        default: show.hasPrefix("topic:") ? of(e.title).contains(String(show.dropFirst(6))) : true
        }
    }

    /// The filters worth offering, each with its count. One that holds nothing, or every book, says nothing new.
    /// Same as shelfFilters in topics.js.
    static func filters(_ es: [SummaryEntry]) -> [(tag: String, name: String, count: Int)] {
        let fixed = [("all", "All books"), ("started", "In progress"), ("new", "Not started"), ("finished", "Finished"), ("partial", "Partly added"), ("due", "Checked out")]
        return (fixed + shelf(es.map(\.title)).map { ("topic:" + $0, $0) })
            .map { f in (tag: f.0, name: f.1, count: es.filter { keep(f.0, $0) }.count) }
            .filter { $0.tag == "all" || ($0.count > 0 && $0.count < es.count) }
    }

    /// The topics two books or more share.
    static func shelf(_ titles: [String]) -> [String] {
        all.map(\.name).filter { t in titles.filter { of($0).contains(t) }.count >= 2 }
    }
}
