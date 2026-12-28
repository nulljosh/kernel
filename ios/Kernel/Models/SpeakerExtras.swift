import AVFoundation
import Observation
#if os(iOS)
import UIKit

/// Shake the phone while the sleep timer runs to give it ten more minutes.
extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake { Speaker.shared.addSleepTime() }
        super.motionEnded(motion, with: event)
    }
}
#endif

/// The parts of the player that need no state of their own: the notes split into lines, and the next chapter fetched ahead.
extension Speaker {
    /// Under the sleep menu while a timer runs: when it pauses, and on iPhone how to push it back.
    var sleepNote: String? {
        guard let end = sleepEnds else { return nil }
        let at = "Pauses at \(end.formatted(date: .omitted, time: .shortened))."
        #if os(iOS)
        return at + " Shake for ten more minutes."
        #else
        return at
        #endif
    }
    /// 0...1 across the book, by length, so a long chapter counts for more than a short one.
    var progress: Double {
        let total = sizes.reduce(0, +)
        guard total > 0, sizes.indices.contains(ch) else { return 0 }
        let within = lines.isEmpty ? 0 : Double(min(line, lines.count)) / Double(lines.count)
        return min(1, (Double(sizes[..<ch].reduce(0, +)) + within * Double(sizes[ch])) / Double(total))
    }
    /// Listening time left in the book, at the speed it is playing.
    var minutesLeft: Int { max(0, Int((Double(sizes.reduce(0, +)) * (1 - progress) / 1100 / Double(rate)).rounded())) }
    /// A chapter as spoken lines: a book's long paragraphs in passages, a summary's blocks as they are.
    static func read(_ md: String, full: Bool) -> [ListenState.Line] { full ? passages(md) : blocks(md) }
    // ponytail: same block rule as listen.js blocks(): paragraphs join, list items and
    // headings stand alone, rules drop. `line` is spoken, `md` is rendered.
    static func blocks(_ md: String) -> [ListenState.Line] {
        var out: [String] = []
        var open = false
        for raw in md.components(separatedBy: "\n") {
            let t = raw.trimmingCharacters(in: .whitespaces)
            if t.isEmpty || t.allSatisfy({ $0 == "-" }) { open = false; continue }
            let special = t.hasPrefix("- ") || t.hasPrefix("* ") || t.hasPrefix("#") || t.range(of: "^\\d+\\. ", options: .regularExpression) != nil
            if special || !open { out.append(t); open = !special } else { out[out.count - 1] += " " + t }
        }
        return out.map { .init(host: "A", line: plain($0), md: $0) }
    }
    /// A whole book's lines: the same blocks, with a long paragraph cut at the ends of sentences into passages of 300
    /// characters or so, so the place, a jump and a highlight are never a page wide. Same as passages() in listen.js.
    static func passages(_ md: String) -> [ListenState.Line] {
        blocks(md).flatMap { b -> [ListenState.Line] in
            guard b.line.utf16.count > 500, let md = b.md else { return [b] }
            var out = [""]
            for w in md.split(separator: " ") {
                out[out.count - 1] += (out[out.count - 1].isEmpty ? "" : " ") + w
                let end = w.last(where: { !"\"'\u{201D}\u{2019})]".contains($0) })
                if out[out.count - 1].utf16.count >= 300, let end, ".!?".contains(end) { out.append("") }
            }
            return out.filter { !$0.isEmpty }.map { .init(host: "A", line: plain($0), md: $0) }
        }
    }
    /// The start of the word at or before `at` (UTF-16), so a jump never begins mid-word.
    static func wordStart(_ s: String, _ at: Int) -> Int {
        let s = s as NSString
        guard at > 0, at < s.length else { return 0 }
        let r = s.range(of: " ", options: .backwards, range: NSRange(location: 0, length: at))
        return r.location == NSNotFound ? 0 : r.location + 1
    }

    /// "Samantha (Enhanced)" is the better download of "Samantha": the name without the quality the system adds.
    static func voiceName(_ s: String) -> String { s.components(separatedBy: " (")[0] }
    private static func sameVoice(_ a: AVSpeechSynthesisVoice, _ b: AVSpeechSynthesisVoice) -> Bool {
        a.language == b.language && voiceName(a.name) == voiceName(b.name)
    }
    /// Voices on this device in your language, best first, joke voices left out, only the best copy of each.
    static func deviceVoices() -> [AVSpeechSynthesisVoice] {
        let here = Locale.current.identifier.replacingOccurrences(of: "_", with: "-"), lang = here.prefix(2)
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix(lang) && !$0.voiceTraits.contains(.isNoveltyVoice) && !$0.identifier.contains("eloquence") }
            .sorted { ($0.quality.rawValue, $0.language == here ? 1 : 0, $1.name) > ($1.quality.rawValue, $1.language == here ? 1 : 0, $0.name) }
            .reduce(into: [AVSpeechSynthesisVoice]()) { out, v in if !out.contains(where: { sameVoice($0, v) }) { out.append(v) } }
    }
    /// The voice you picked (its better copy, once downloaded), else a Premium or Enhanced one, else the system's own choice.
    static func deviceVoice(_ id: String) -> AVSpeechSynthesisVoice? {
        if let v = AVSpeechSynthesisVoice(identifier: id) { return deviceVoices().first { sameVoice($0, v) } ?? v }
        if let best = deviceVoices().first, best.quality != .default { return best }
        return AVSpeechSynthesisVoice(language: Locale.current.identifier) ?? AVSpeechSynthesisVoice(language: "en-US")
    }

    static func plain(_ md: String) -> String {
        md.replacingOccurrences(of: "^([-*]|\\d+\\.) ", with: "", options: .regularExpression)
          .replacingOccurrences(of: "[#*_`>\\[\\]()]", with: " ", options: .regularExpression)
          .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
          .trimmingCharacters(in: .whitespaces)
    }

    /// On Wi-Fi, the next chapter's natural voice is fetched while this one plays and kept on the device,
    /// so a tunnel or a plane does not stop the book at the chapter break. Never on cellular or Low Data Mode.
    /// ponytail: one chapter ahead, kept with the book's other lines; the Storage screen is where they go away.
    func prefetchAudio(_ i: Int) {
        guard hosted, let slug, slug != "sample", Net.shared.wifi else { return }
        let host = narrator, task = script(for: i)
        Task.detached(priority: .background) {
            guard let lines = await task.value else { return }
            try? FileManager.default.createDirectory(at: Narrator.offlineDir(slug), withIntermediateDirectories: true)
            for l in lines { guard Speaker.shared.slug == slug, Net.shared.wifi else { return }; _ = await Narrator.speak(l.line, host: host, ch: i, slug: slug) }
        }
    }
}

import SwiftUI

extension View {
    /// Reading with no audio saves your place: the top line at least a third on screen, via Speaker.seen.
    /// iOS 18 and macOS 15 report which lines are visible; earlier systems save only while playing.
    @ViewBuilder func readingPlace(_ speaker: Speaker) -> some View {
        if #available(iOS 18, macOS 15, *) {
            onScrollTargetVisibilityChange(idType: Int.self, threshold: 0.33) { ids in speaker.seen(ids) }.modifier(Paper()).pencilHighlights(speaker)
        } else { modifier(Paper()).pencilHighlights(speaker) }
    }

    /// Apple Pencil: a double tap or a squeeze highlights the line you are on (or removes its highlight), the
    /// same as Highlight in the line's menu. iPad with iPadOS 17.5 or later.
    @ViewBuilder func pencilHighlights(_ speaker: Speaker) -> some View {
        #if os(iOS)
        if #available(iOS 17.5, *) {
            let mark = { if speaker.lines.indices.contains(speaker.line) { speaker.toggleMark(speaker.lines[speaker.line]) } }
            onPencilDoubleTap { _ in mark() }.onPencilSqueeze { phase in if case .ended = phase { mark() } }
        } else { self }
        #else
        self
        #endif
    }
}

/// Account > Appearance: Sepia puts the reader on warm paper in light mode (the web's sepia colours); Black puts it
/// on true black in dark mode, so an OLED screen lights only the words.
private struct Paper: ViewModifier {
    @AppStorage("spine-theme") private var theme = "system"
    func body(content: Content) -> some View {
        if theme == "black" {
            content.background(Color.black.ignoresSafeArea())
        } else if theme == "sepia" {
            content.background(Color(red: 0.957, green: 0.925, blue: 0.847).ignoresSafeArea())
                .foregroundStyle(Color(red: 0.231, green: 0.184, blue: 0.125))
        } else { content }
    }
}

/// The Kernel Pro offer. The server answers 402 when natural voices need a subscription.
@MainActor @Observable final class ProOffer {
    static let shared = ProOffer()
    var show = false
    /// The same offer over the library: something shared to Kernel is waiting for room.
    var waiting = false

    /// At most once a day, so Listen never nags. The device voice keeps playing meanwhile.
    func ask() { if due("kernel.proAsked") { show = true } }
    func askForRoom() { if due("kernel.proAskedRoom") { waiting = true } }
    private func due(_ key: String) -> Bool {
        let now = Date.now.timeIntervalSince1970
        guard now - UserDefaults.standard.double(forKey: key) > 86_400 else { return false }
        UserDefaults.standard.set(now, forKey: key)
        return true
    }

    /// A subscription just went through: close the offer, add what was waiting and move this chapter to the natural voice.
    func bought() {
        show = false; waiting = false
        Task { await Inbox.importAll(into: DataStore.shared) }
        // Setting natural re-plays the current line (its didSet), now with the subscription header.
        let s = Speaker.shared
        if s.playing { s.natural = s.natural }
    }
}

/// Thrown when a new book would go past the free ones.
struct NeedsPro: LocalizedError {
    var errorDescription: String? { String(localized: "Three books are free. Kernel Pro has no limit.") }
}

extension DataStore {
    static let freeBooks = 3
    static func hasRoom(_ count: Int, pro: Bool) -> Bool { pro || count < freeBooks }

    /// Asked before a new book is saved. Only adding is held back: whoever has more than three already keeps them all.
    func needRoom() async throws {
        if await API.pro() { return }
        if summaryIndex.isEmpty { await loadSummaries() }   // a new device, or Siri with the app closed
        guard Self.hasRoom(summaryIndex.count, pro: false) else { throw NeedsPro() }
    }
}

extension Speaker {
    /// Something is playing, paused or on its way, so the player bar is up.
    var active: Bool { playing || paused || loading }
}

extension Speaker {
    /// Steps people actually use, from a slow read to a fast skim. 2x is the ceiling both the device voice and the player allow.
    /// AVSpeech's scale is not linear: the raw max (1.0) is about three times normal speech. This maps 1x to the default and 2x
    /// to a brisk 0.65, so a 2x on the device voice sounds like 2x.
    static func deviceRate(_ r: Float) -> Float {
        let d = AVSpeechUtteranceDefaultSpeechRate
        return r <= 1 ? d * r : min(AVSpeechUtteranceMaximumSpeechRate, d + (r - 1) * 0.15)
    }
    static let speeds: [Float] = [0.75, 0.9, 1, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.75, 2]

    /// `by` characters from a place: the line and the offset in it, the start of the chapter at worst, nil past its end.
    static func move(_ sizes: [Int], line: Int, at: Int, by: Int) -> (line: Int, at: Int)? {
        var left = sizes.prefix(line).reduce(0, +) + at + by
        if left <= 0 { return (0, 0) }
        for (i, n) in sizes.enumerated() { if left < n { return (i, left) }; left -= n }
        return nil
    }

    /// Fetch every line of the loaded book in the natural voice and keep it, so it plays with no connection.
    /// ponytail: keeps the lines of the current mode (Explain it or the notes); the other mode still needs the network.
    @MainActor
    func download() async {
        guard let slug, downloading == nil else { return }
        let dir = Narrator.offlineDir(slug)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        downloading = 0
        defer { downloading = nil }
        for i in chapters.indices {
            guard self.slug == slug, let s = await script(for: i).value else { status = "Download stopped. Try again with a connection."; return }
            for (k, l) in s.enumerated() {
                if await Narrator.speak(l.line, host: narrator, ch: i, slug: slug) == nil {
                    status = "Download stopped (\(Narrator.lastFailure ?? "unknown")). Try again later."; return
                }
                downloading = (Double(i) + Double(k + 1) / Double(s.count)) / Double(chapters.count)
            }
            downloading = Double(i + 1) / Double(chapters.count)
        }
        FileManager.default.createFile(atPath: dir.appending(path: "done").path, contents: nil)
        offline.insert(slug)
        persist()   // the scripts fetched on the way are what the lines were made from
    }
    func removeDownload(_ book: String? = nil) {   // this book, or any book (the Storage screen)
        guard let slug = book ?? slug else { return }
        try? FileManager.default.removeItem(at: Narrator.offlineDir(slug))
        offline.remove(slug)
    }
}
