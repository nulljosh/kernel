import Foundation
import PDFKit
import Compression
import Vision

/// An EPUB (no DRM) or PDF you own becomes a book: "# Title", then "## " per section. Same EPUB rules as epub.js;
/// a PDF uses its outline for chapters, else the chapter headings on its pages, else ten pages at a time. A page with no
/// text layer (a scan) is read on this device with Vision. That text is the audiobook; `summarized` is the other choice, a summary per chapter.
/// ponytail: plain text only; images and tables are dropped.
enum Ebook {
    struct Failure: Error { let message: String }

    static func markdown(_ url: URL) throws -> (title: String, markdown: String) {
        url.pathExtension.lowercased() == "pdf" ? try pdf(url) : try epub(Data(contentsOf: url))
    }

    // MARK: PDF
    static func pdf(_ url: URL) throws -> (title: String, markdown: String) {
        guard let doc = PDFDocument(url: url), doc.pageCount > 0 else { throw Failure(message: "Could not open that PDF.") }
        // A title left by the program that made the file ("Microsoft Word - ch1.docx") is worse than the file's own name.
        let title = (doc.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String).flatMap { t in
            t.contains("Microsoft Word") || ["", "untitled", "chapter", "book"].contains(t.trimmingCharacters(in: .whitespaces).lowercased()) ? nil : t
        } ?? url.deletingPathExtension().lastPathComponent
        var parts: [(String, Range<Int>)] = []
        let raw = (0..<doc.pageCount).map { i in doc.page(at: i).map(pageText) ?? "" }
        let kids = { (o: PDFOutline?) in (0..<(o?.numberOfChildren ?? 0)).compactMap { o?.child(at: $0) } }
        var marks = kids(doc.outlineRoot).flatMap { o in [o] + ((o.label ?? "").lowercased().hasPrefix("part ") ? kids(o) : []) }   // "Part I" opens into its chapters, and keeps what it says before them
            .compactMap { o in o.destination?.page.map { (o.label ?? "", doc.index(for: $0)) } }
            .enumerated().sorted { ($0.element.1, $0.offset) < ($1.element.1, $1.offset) }.map(\.element)   // a Part and its first chapter can share a page
        if marks.count < 2 {
            let found = headings(raw)
            if found.count >= 2 { marks = (found[0].1 > 0 ? [("Opening", 0)] : []) + found }   // what comes before the first one is kept
        }
        if marks.count >= 2 {
            for (i, m) in marks.enumerated() { parts.append((m.0, m.1..<(i + 1 < marks.count ? marks[i + 1].1 : doc.pageCount))) }
        } else {
            for s in stride(from: 0, to: doc.pageCount, by: 10) { let e = min(s + 10, doc.pageCount); parts.append(("Pages \(s + 1) to \(e)", s..<e)) }
        }
        let pages = clean(raw)
        var md = "# \(title)\n"
        for (name, r) in parts where !r.isEmpty && !skips(name) { let t = join(Array(pages[r])); if t.count >= 200 { md += "\n## \(name)\n\n\(t)\n" } }
        guard md.contains("\n## ") else { throw Failure(message: "No readable text in that PDF.") }
        return (title, md)
    }

    /// A page's text layer, or for a scanned page its words read on this device. ponytail: accurate level only.
    static func pageText(_ page: PDFPage) -> String {
        if let s = page.string, s.trimmingCharacters(in: .whitespacesAndNewlines).count > 20 { return s }
        let size = page.bounds(for: .mediaBox).size, scale = 2000 / max(size.width, size.height, 1)
        guard let img = page.thumbnail(of: CGSize(width: size.width * scale, height: size.height * scale), for: .mediaBox).cg else { return "" }
        let req = VNRecognizeTextRequest(); req.recognitionLevel = .accurate; req.usesLanguageCorrection = true
        try? VNImageRequestHandler(cgImage: img).perform([req])
        var out = ""
        for l in (req.results ?? []).compactMap({ $0.topCandidates(1).first?.string }) { out += l + "\n" }   // reflow joins them
        return out
    }

    /// (name, page) for each chapter heading near the top of a page, for a PDF with no outline. A page naming two is a
    /// contents list, and the same one again is a running head. Same as headings in epub.js.
    static func headings(_ pages: [String]) -> [(String, Int)] {
        let heading = /^(chapter (?:\d{1,3}|[ivxl]{1,7}|(?:twenty|thirty|forty|fifty)(?:[- ](?:one|two|three|four|five|six|seven|eight|nine))?|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen)|prologue|introduction|preface|foreword|epilogue|afterword)(?![\p{L}\d])(.*)$/.ignoresCase()
        var out: [(String, Int)] = [], last = ""
        for (p, page) in pages.enumerated() {
            let lines = page.components(separatedBy: .newlines).map { $0.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            let found = lines.enumerated().compactMap { i, s -> (key: String, name: String, i: Int)? in
                guard s.count < 80, s.first?.isUppercase == true, let m = s.firstMatch(of: heading) else { return nil }
                // "Chapter 3: Home" and "Chapter 3 Home" are headings; "Chapter 3 shows that" and "Introduction to Law" are not.
                let rest = m.2
                guard rest.isEmpty || rest.contains(/^ ?[.:\u{2013}\u{2014}-]/)
                    || (s.lowercased().hasPrefix("chapter") && rest.contains(/^ \p{Lu}/) && !s.hasSuffix(".")) else { return nil }
                return (m.1.lowercased(), s, i)
            }
            guard Set(found.map(\.key)).count == 1, found[0].i <= 2, found[0].key != last else { continue }
            last = found[0].key
            out.append((found[0].name, p))
        }
        return out
    }

    private static let headWords: Set = ["chapter", "part", "section", "book", "unit", "lesson", "act", "scene", "day", "week", "appendix"]
    /// "xviii" as 1,000,018, so front matter keeps its own run of pages, apart from 18.
    private static func roman(_ s: Substring) -> Int? {
        guard s.wholeMatch(of: /(xl|l?x{0,3})(ix|iv|v?i{0,3})/) != nil else { return nil }
        let v = s.map { ["i": 1, "v": 5, "x": 10, "l": 50][$0] ?? 0 }
        return v.indices.reduce(1_000_000) { $0 + ($1 + 1 < v.count && v[$1] < v[$1 + 1] ? -v[$1] : v[$1]) }
    }

    /// Each page's lines without its running head, foot and page number, judged over the whole document. Two signs: the same
    /// line sits at the edge of a page one or two away, or its number climbs with the pages, like a page number does.
    /// "Chapter 3" on its own climbs too, so a heading word with a number is never dropped for that. Same as clean in epub.js.
    static func clean(_ pages: [String]) -> [[String]] {
        let lines = pages.map { $0.components(separatedBy: .newlines).map { $0.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
        let edges = lines.map { Array($0.prefix(2)) + Array($0.dropFirst(2).suffix(2)) }
        let folios = { (s: String, p: Int) -> [Int] in   // how far each number at either end of the line is from the page it is on
            guard s.count < 80 else { return [] }
            var out: [Int] = []
            for m in [s.firstMatch(of: /^[^\p{L}\d]*(\d{1,4})(?!\d)(.*)$/)?.output, s.firstMatch(of: /^(?:.*\D)?(\d{1,4})[^\p{L}\d]*$/).map({ ($0.0, $0.1, $0.0.dropLast($0.1.count)) })] {
                guard let m, let n = Int(m.1) else { continue }
                let rest = String(m.2).lowercased().filter { $0.isLetter || $0.isNumber }   // "14 Chapter 2" is still a head
                if !Self.headWords.contains(rest) { out.append(n - p) }
            }
            // Front matter: "xviii Foreword" or "Foreword xix".
            for m in [s.firstMatch(of: /^([ivxl]{1,7}) (.*)$/)?.output, s.firstMatch(of: /^(.*) ([ivxl]{1,7})$/).map({ ($0.0, $0.2, $0.1) })] {
                guard let m, let n = Self.roman(m.1) else { continue }
                let rest = String(m.2).lowercased().filter { $0.isLetter || $0.isNumber }
                if !Self.headWords.contains(rest) { out.append(n - p) }
            }
            return out
        }
        var climbs: [Int: Int] = [:]
        for (p, e) in edges.enumerated() { for o in Set(e.flatMap { folios($0, p) }) { climbs[o, default: 0] += 1 } }
        let enough = max(3, pages.count / 10), same = edges.map { Set($0.map { $0.lowercased() }) }
        return lines.enumerated().map { p, l in
            l.enumerated().filter { i, s in
                guard i < 2 || i >= l.count - 2, s.count < 80 else { return true }
                let k = s.lowercased()
                return !([p - 2, p - 1, p + 1, p + 2].contains { same.indices.contains($0) && same[$0].contains(k) }
                    || folios(s, p).contains { climbs[$0, default: 0] >= ($0 > 500_000 ? 3 : enough) } || s.wholeMatch(of: /[ivxl]{1,7}/) != nil)
            }.map(\.element)
        }
    }

    /// Printed pages as prose to listen to: a word broken over two lines is joined, and lines run on into paragraphs,
    /// across the page break too. Same as reflow in epub.js.
    /// ponytail: a paragraph ends at a short line that closes a sentence; code and tables come out as prose.
    static func reflow(_ pages: [String]) -> String { join(clean(pages)) }
    static func join(_ kept: [[String]]) -> String {
        let widths = kept.joined().map(\.count).sorted(), full = widths.isEmpty ? 0 : widths[widths.count * 3 / 4]
        var out: [String] = [], open = false
        for s in kept.joined() {
            if open, let last = out.last {
                if last.hasSuffix("-"), last.dropLast().last?.isLetter == true, s.first?.isLowercase == true { out[out.count - 1] = last.dropLast() + s }
                else { out[out.count - 1] = last + " " + s }
            } else { out.append(s) }
            open = !(s.count * 10 < full * 8 && ".!?:\"\u{201D}".contains(s.last ?? " "))
        }
        return out.map(noHash).joined(separator: "\n\n")
    }
    /// Nobody listens to these.
    static func skips(_ name: String) -> Bool {
        ["cover", "title page", "half title", "copyright", "copyright page", "contents", "brief contents", "contents in detail", "table of contents", "index"].contains(name.trimmingCharacters(in: .whitespaces).lowercased())
    }
    /// A "#" opening a paragraph (a code comment, a numbered note) would read as a chapter heading.
    static func noHash(_ s: String) -> String { String(s.drop { $0 == "#" || $0 == " " }) }

    // MARK: Summaries
    /// Split at paragraph breaks into pieces the server takes (24,000 characters); a longer paragraph is cut hard.
    static func chunks(_ text: String, max: Int = 24000) -> [String] {
        var out = [""]
        for p in text.components(separatedBy: "\n\n") {
            var rest = Substring(p)
            repeat {
                let piece = rest.prefix(max); rest = rest.dropFirst(piece.count)
                if !out[out.count - 1].isEmpty && out[out.count - 1].count + piece.count + 2 > max { out.append("") }
                out[out.count - 1] += (out[out.count - 1].isEmpty ? "" : "\n\n") + piece
            } while !rest.isEmpty
        }
        return out.filter { !$0.isEmpty }
    }

    /// The same "# Title / ## Chapter" Markdown with each chapter's text replaced by its summary. Same as epub.js.
    static func summarized(_ markdown: String, progress: (Int, Int) -> Void) async throws -> String {
        let secs = markdown.components(separatedBy: "\n## ")
        var md = secs[0].trimmingCharacters(in: .whitespacesAndNewlines) + "\n"
        for (i, s) in secs.dropFirst().enumerated() {
            progress(i + 1, secs.count - 1)
            let name = String(s.prefix { $0 != "\n" }), body = String(s.dropFirst(name.count))
            var sums: [String] = []
            for piece in chunks(body.trimmingCharacters(in: .whitespacesAndNewlines)) { sums.append(try await summarize(piece, title: name)) }
            md += "\n## \(name)\n\n\(sums.joined(separator: "\n\n"))\n"
        }
        return md
    }

    static func summarize(_ text: String, title: String) async throws -> String {
        guard let token = await API.token() else { throw API.Failure(message: "Sign in first.") }
        var req = URLRequest(url: URL(string: "https://kernel.jaybulb.com/api/summarize")!)
        req.httpMethod = "POST"; req.timeoutInterval = 120
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "authorization")
        req.httpBody = try JSONEncoder().encode(["text": text, "title": title])
        struct Out: Decodable { let text: String?; let error: String? }
        let (data, _) = try await URLSession.shared.data(for: req)
        let out = try? JSONDecoder().decode(Out.self, from: data)
        guard let t = out?.text, !t.isEmpty else { throw API.Failure(message: out?.error ?? "Could not summarize \(title).") }
        return t
    }

    // MARK: EPUB
    static func epub(_ data: Data) throws -> (title: String, markdown: String) {
        let files = try unzip(data), str = { (n: String) in files[n].flatMap { String(data: $0, encoding: .utf8) } ?? "" }
        guard let opfPath = str("META-INF/container.xml").firstMatch(of: /full-path="([^"]+)"/)?.1, case let opf = str(String(opfPath)), !opf.isEmpty else { throw Failure(message: "That file is not an EPUB.") }
        let dir = opfPath.contains("/") ? String(opfPath[...opfPath.lastIndex(of: "/")!]) : ""
        var items: [String: String] = [:]
        for m in opf.matches(of: /<item\b[^>]*>/) {
            let tag = String(m.0)
            if let id = tag.firstMatch(of: /id="([^"]+)"/)?.1, let href = tag.firstMatch(of: /href="([^"]+)"/)?.1 { items[String(id)] = String(href) }
        }
        let title = text(String(opf.firstMatch(of: /<dc:title[^>]*>([\s\S]*?)<\/dc:title>/)?.1 ?? "Untitled"))
        var md = "# \(title)\n", n = 0
        for m in opf.matches(of: /<itemref\b[^>]*idref="([^"]+)"/) {
            let page = str(dir + (items[String(m.1)]?.removingPercentEncoding ?? "")), s = section(page)
            guard s.text.count >= 200, !skips(s.title), !unspoken(page, s) else { continue }   // covers, title pages, copyright
            n += s.title.isEmpty ? 1 : 0
            md += "\n## \(s.title.isEmpty ? "Section \(n)" : s.title)\n\n\(s.text)\n"
        }
        guard md.contains("\n## ") else { throw Failure(message: "No readable text in that EPUB (it may have DRM).") }
        return (title, md)
    }

    /// Pages nobody wants read to them: a contents list or an index is mostly links, a copyright page has no heading and
    /// says so. Same as unspoken in epub.js.
    static func unspoken(_ xhtml: String, _ s: (title: String, text: String)) -> Bool {
        let body = xhtml.firstMatch(of: /<body[\s\S]*<\/body>/).map { String($0.0) } ?? xhtml
        let links = body.matches(of: /<a\b[^>]*href=[^>]*>([\s\S]*?)<\/a>/).reduce(0) { $0 + text(String($1.1)).count }
        return Double(links) > Double(text(body).count) * 0.6
            || (s.title.isEmpty && s.text.count < 8000 && s.text.range(of: "all rights reserved|copyright ©", options: [.regularExpression, .caseInsensitive]) != nil)
    }

    static func section(_ xhtml: String) -> (title: String, text: String) {
        let body = xhtml.firstMatch(of: /<body[\s\S]*<\/body>/).map { String($0.0) } ?? xhtml
        let title = text(String(body.firstMatch(of: /<h[1-3][^>]*>([\s\S]*?)<\/h[1-3]>/)?.1 ?? ""))
        let parts = body.matches(of: /<(p|li|h[4-6])[^>]*>([\s\S]*?)<\/(?:p|li|h[4-6])>/).map { m in (m.1.lowercased() == "li" ? "- " : "") + text(String(m.2)) }
            .map(noHash).filter { !$0.replacingOccurrences(of: "- ", with: "").isEmpty }
        return (title, parts.joined(separator: "\n\n"))
    }

    static func text(_ s: String) -> String {
        let plain = s.replacing(/<[^>]+>/, with: "")
            .replacingOccurrences(of: "&nbsp;", with: " ").replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">").replacingOccurrences(of: "&amp;", with: "&")
        return plain.replacing(/\s+/, with: " ").trimmingCharacters(in: .whitespaces)
    }

    /// The files of a zip by name; stored and deflated entries only, which is all EPUBs use.
    static func unzip(_ d: Data) throws -> [String: Data] {
        let b = [UInt8](d)
        func u16(_ p: Int) -> Int { Int(b[p]) | Int(b[p + 1]) << 8 }
        func u32(_ p: Int) -> Int { u16(p) | u16(p + 2) << 16 }
        var end = b.count - 22
        while end >= 0 && u32(end) != 0x06054b50 { end -= 1 }
        guard end >= 0 else { throw Failure(message: "That file is not an EPUB.") }
        var files: [String: Data] = [:], p = u32(end + 16)
        for _ in 0..<u16(end + 10) {
            let method = u16(p + 10), size = u32(p + 20), full = u32(p + 24), nameLen = u16(p + 28), local = u32(p + 42)
            let name = String(decoding: b[(p + 46)..<(p + 46 + nameLen)], as: UTF8.self)
            let start = local + 30 + u16(local + 26) + u16(local + 28), raw = Array(b[start..<(start + size)])
            if method == 0 { files[name] = Data(raw) }
            else if method == 8 {
                var out = [UInt8](repeating: 0, count: max(full, 1))
                let n = compression_decode_buffer(&out, out.count, raw, raw.count, nil, COMPRESSION_ZLIB)   // Apple's ZLIB is raw deflate
                files[name] = Data(out.prefix(n))
            }
            p += 46 + nameLen + u16(p + 30) + u16(p + 32)
        }
        return files
    }
}

extension DataStore {
    /// A whole new book from Markdown. `full`: the book's own text, an audiobook. Marked in notes, like finished, so there is no new column.
    func addBook(title: String, markdown: String, full: Bool = false) async throws {
        guard markdown.utf8.count < 1_900_000 else { throw Ebook.Failure(message: "That book is too long for one import. Split the file in two.") }   // the database takes 2 MB a row
        let name = title.lowercased().replacing(/[^a-z0-9]+/, with: "-").trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let base = name.isEmpty ? "untitled" : name
        // The slug names the book everywhere, so a summary and the book itself need two.
        let slug = ([base] + (2...99).map { "\(base)-\($0)" }).first { summary(for: $0) == nil } ?? base
        var row: [String: Any] = ["slug": slug, "title": title, "content": markdown, "updated_at": Date().formatted(.iso8601)]
        if full { row["notes"] = ["full": "1"] }
        _ = try await API.call("POST", "/rest/bookrank_summaries", json: row)
        await loadSummaries()
    }
}

#if os(iOS)
private extension UIImage { var cg: CGImage? { cgImage } }
#else
private extension NSImage { var cg: CGImage? { cgImage(forProposedRect: nil, context: nil, hints: nil) } }
#endif
