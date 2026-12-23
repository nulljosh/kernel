import AVFoundation
import SwiftUI
import Observation

/// Chapter player over AVSpeechSynthesizer. Mirrors listen.js. A whole book is read word for word; a summary is
/// read as written, or "Explain it" fetches a one-narrator script per chapter from /api/narrate.
/// The next chapter's script is fetched while the current one plays, the spoken line and
/// word are published for the transcript to highlight, and the resume point + scripts are
/// saved on the summary row so the web and the apps pick up at the same line.
@Observable
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    struct Chapter { let title: String; let text: String }
    static let shared = Speaker()
    private let synth = AVSpeechSynthesizer()

    private(set) var slug: String?
    private(set) var chapters: [Chapter] = [] { didSet { sizes = chapters.map(\.text.utf8.count) } }
    private(set) var sizes: [Int] = []
    /// The loaded book is the book itself (SummaryEntry.full), not a summary: read word for word, on the device.
    private(set) var full = false
    private(set) var ch = 0
    private(set) var line = 0
    private(set) var lines: [ListenState.Line] = []   // the chapter on screen
    private(set) var word: Range<Int>?                 // within lines[line].line
    private(set) var playing = false
    private(set) var paused = false
    private(set) var loading = false
    var barHeight: CGFloat = 0
    /// One narrator explains the chapter; on by default. The sample has no script, so it reads the notes.
    var explain: Bool = UserDefaults.standard.object(forKey: "bookrank.explain") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(explain, forKey: "bookrank.explain")
            // The narrator's script and the plain notes have different line counts, so keep the same place by fraction, not by index.
            let spot = lines.isEmpty ? 0 : Double(line) / Double(lines.count)
            if playing { Task { await play(from: 0, fraction: spot) } } else { Task { await showChapter() } }
        }
    }
    private var talks: Bool { explain && !full && !notes }
    /// ponytail: a whole book is about 500,000 characters, ten months of the shared natural voice budget, so books use the
    /// device voice. Lift this when a hosted voice costs little enough per book.
    var hosted: Bool { natural && !full }
    /// A chapter as spoken lines: a book's long paragraphs in passages, a summary's blocks as they are.
    private func read(_ i: Int) -> [ListenState.Line] { Self.read(chapters[i].text, full: full) }
    /// Where the last jump landed inside its line, until the voice says a word there: a second tap counts from it.
    @ObservationIgnored private var landed = (line: 0, at: 0)
    /// A search result opened the notes view; it lasts until another chapter or book is opened, and is never saved as your mode.
    private var notes = false
    /// Remembered per book (a dense text slows down, a story speeds up), falling back to the last speed you picked anywhere.
    var rate: Float = UserDefaults.standard.object(forKey: "bookrank.rate") as? Float ?? 1 {
        didSet {
            UserDefaults.standard.set(rate, forKey: "bookrank.rate")
            if let slug { UserDefaults.standard.set(rate, forKey: "bookrank.rate.\(slug)") }
            if playing { Task { await play(from: line, offset: word?.lowerBound ?? 0) } }
        }
    }
    /// The natural narrator, "A" (Alice) or "B" (George): remembered per book, falling back to your last pick. Same as the web.
    var narrator: String = UserDefaults.standard.string(forKey: "bookrank.narrator") ?? "A" {
        didSet {
            UserDefaults.standard.set(narrator, forKey: "bookrank.narrator")
            if let slug { UserDefaults.standard.set(narrator, forKey: "bookrank.narrator.\(slug)") }
            if playing { Task { await play(from: line) } }
        }
    }
    var status = ""
    /// There is a place to go back to: a saved position, or something already played. Opening a chapter is not one.
    private(set) var resumed = false
    /// Which voice is speaking right now, so the player can say so instead of quietly switching.
    private(set) var voice = ""
    /// Natural voices (ElevenLabs through /api/speak). Off, or any failed line, falls back to the device voice.
    var natural: Bool = UserDefaults.standard.object(forKey: "bookrank.natural") as? Bool ?? true {
        didSet { UserDefaults.standard.set(natural, forKey: "bookrank.natural"); if playing { Task { await play(from: line) } } }
    }
    private var player: AVAudioPlayer?
    /// The device voice you picked (Speaker.deviceVoice falls back to the best one installed).
    var voiceID: String = UserDefaults.standard.string(forKey: "kernel.voice") ?? "" {
        didSet { UserDefaults.standard.set(voiceID, forKey: "kernel.voice"); if playing { Task { await play(from: line, offset: word?.lowerBound ?? 0) } } }
    }
    private var scripts: [String: [ListenState.Line]] = [:]
    private var prefetch: [Int: Task<[ListenState.Line]?, Never>] = [:]
    private var updatedAt = ""
    private var save: ((ListenState) async -> [ListenState.Mark])?
    private var lineOf: [ObjectIdentifier: (line: Int, offset: Int)] = [:]
    private var lastUtterance: AVSpeechUtterance?
    private var token = 0
    @ObservationIgnored private var heard = 0

    override private init() {
        super.init(); synth.delegate = self
        // Weekly goal: five seconds counted for every five actually spoken.
        Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            guard let self, self.playing, !self.paused, !self.loading else { return }
            Goal.shared.add(5)
            self.heard += 5
            if self.heard >= 60 { self.heard = 0; self.persist() }   // an hour-long chapter keeps its place if the app is killed
        }
    }

    /// Bind to a summary. Restores the saved position when the content is unchanged.
    func load(slug: String, chapters: [Chapter], entry: SummaryEntry?, save: @escaping (ListenState) async -> [ListenState.Mark]) {
        if self.slug == slug { return }
        stop()
        full = entry?.full ?? false
        self.slug = slug; self.chapters = chapters; self.save = save; notes = false
        if let r = UserDefaults.standard.object(forKey: "bookrank.rate.\(slug)") as? Float { rate = r }
        if let v = UserDefaults.standard.string(forKey: "bookrank.narrator.\(slug)") { narrator = v }
        updatedAt = entry?.updatedAt ?? ""
        let st = entry?.listen.flatMap { $0.for == updatedAt ? $0 : nil }
        // Scripts cached before the one-narrator switch are two-host dialogue; drop them so they get rebuilt.
        scripts = (st?.chapters ?? [:]).filter { !$0.value.contains { $0.host == "B" } }; prefetch = [:]
        ch = min(st?.pos.ch ?? 0, max(0, chapters.count - 1)); line = st?.pos.line ?? 0
        status = st.map { _ in "Resume at \(chapters[ch].title)" } ?? ""
        resumed = ch > 0 || line > 0
        marks = entry?.listen?.marks ?? []   // kept even when listen.for is stale
        Task { await showChapter() }
    }

    @ObservationIgnored private var pausedAt = Date.now
    /// Play / pause. Pausing while a script is still loading cancels the load.
    func toggle() {
        if loading { stop(); return }
        if playing && !paused { if let p = player { p.pause() } else { synth.pauseSpeaking(at: .word) }; paused = true; pausedAt = .now; persist(); return }
        if paused, pausedAt.timeIntervalSinceNow < -60 { jump(-10); return }   // away a while: hear the last few words again
        if paused { if let p = player { p.play() } else { synth.continueSpeaking() }; paused = false; return }
        Task { await play(from: line) }
    }
    func skip(_ delta: Int) {
        guard !chapters.isEmpty, delta < 0 || ch + 1 < chapters.count else { return }   // no next chapter: play on
        ch = max(0, min(chapters.count - 1, ch + delta)); line = 0
        Task { await play(from: 0) }
    }
    /// Sleep timer: 0 off, -1 at the end of this chapter, otherwise minutes from when it was set.
    var sleep = 0 { didSet { sleepEnds = sleep > 0 ? .now + Double(sleep * 60) : nil; armSleep() } }
    /// When a timed sleep pauses; a shake pushes it ten minutes on.
    private(set) var sleepEnds: Date?
    /// The natural voice fades over the last 30 seconds. ponytail: the device voice queues a chapter at once, so it just pauses.
    private var fade: Float = 1 { didSet { player?.volume = fade } }
    private var sleepTask: Task<Void, Never>?
    private func armSleep() {
        sleepTask?.cancel(); sleepTask = nil; fade = 1
        guard sleepEnds != nil else { return }
        sleepTask = Task { @MainActor in
            while let end = sleepEnds, case let left = end.timeIntervalSinceNow, left > 0 {
                fade = Float(min(1, left / 30))
                try? await Task.sleep(for: .seconds(left > 31 ? left - 30 : 1))
                if Task.isCancelled { return }
            }
            if playing && !paused { toggle() }   // pause, so Play picks up the same line
            sleep = 0
        }
    }
    func addSleepTime() {
        guard let end = sleepEnds else { return }
        sleepEnds = end + 600; armSleep(); status = String(localized: "Ten more minutes.")
    }

    /// The last line of a chapter finished: on to the next, unless the sleep timer says stop here.
    private func chapterEnded() {
        let more = ch + 1 < chapters.count
        if more { ch += 1; line = 0 }
        if sleep == -1 { sleep = 0; stop(); status = "Stopped at the end of the chapter."; Task { await showChapter() }; return }
        if hosted { Task { @MainActor in ProOffer.shared.chapterHeard() } }
        if more { Task { await play(from: 0) } }
        else { line = 0; playing = false; word = nil; status = "Finished."; persist() }
    }

    /// Books whose voice lines are all on the device, and how far the current download is (0...1).
    var offline: Set<String> = Set((try? FileManager.default.contentsOfDirectory(atPath: URL.applicationSupportDirectory.appending(path: "voice").path)) ?? [])
        .filter { FileManager.default.fileExists(atPath: Narrator.offlineDir($0).appending(path: "done").path) }
    var downloading: Double?

    /// Highlights for the book that is loaded.
    private(set) var marks: [ListenState.Mark] = []
    func isMarked(_ l: ListenState.Line, in chapter: Int) -> Bool { marks.contains(.init(ch: chapter, text: l.line)) }
    func toggleMark(_ l: ListenState.Line) {
        let m = ListenState.Mark(ch: ch, text: l.line)
        if let k = marks.firstIndex(of: m) { marks.remove(at: k) } else { marks.append(m) }
        persist()
    }
    /// The library was fetched again while this book is loaded: take in what other devices changed, or the next
    /// save would read their new highlights as ones removed here.
    func rebase(from old: [ListenState.Mark], to new: [ListenState.Mark]) {
        marks = ListenState.merge(base: old, local: marks, server: new)
    }

    /// Back or forward by seconds in this chapter, at the current speed; past the end is the next chapter.
    /// The device voice lands on the word. ponytail: a natural clip starts at its line.
    func jump(_ seconds: Double) {
        guard !lines.isEmpty else { return }
        let to = Self.move(lines.map(\.line.utf16.count), line: line, at: word?.lowerBound ?? (landed.line == line ? landed.at : 0), by: Int(seconds * 1100 / 60 * Double(rate)))
        guard let to else { if ch + 1 < chapters.count { skip(1) }; return }
        // A jump inside one line would replay it from the top on a natural clip, so there it steps a whole line.
        let step = player != nil && to.line == line ? max(0, min(lines.count - 1, line + (seconds < 0 ? -1 : 1))) : to.line
        let at = step == to.line ? to.at : 0
        line = step; word = nil; landed = (step, at)
        if playing || paused { Task { await play(from: step, offset: at) } } else { persist() }
    }
    /// Screenshots only (UITEST_PLAYER): the bar as if paused on a chapter, with nothing spoken.
    func showPausedForScreenshot(chapters: [Chapter]) {
        full = true; self.chapters = chapters; slug = "sample"; ch = 0; lines = chapters.isEmpty ? [] : read(0); line = min(2, max(lines.count - 1, 0)); paused = true; status = ""
    }
    /// Show a chapter without speaking it.
    func open(_ chapter: Int) { stop(); if notes { notes = false; prefetch = [:] }; ch = chapter; line = 0; Task { await showChapter() } }
    /// A search result: the chapter's notes, at the line that matched. Play reads on from there. Same as listen.js find().
    func showNotes(_ chapter: Int, at l: Int) {
        guard chapters.indices.contains(chapter) else { return }
        stop(); notes = true; prefetch = [:]; resumed = true
        ch = chapter; lines = read(chapter); line = min(l, max(lines.count - 1, 0))
    }
    func go(to chapter: Int, line l: Int = 0) { ch = chapter; line = l; Task { await play(from: l) } }

    func stop() {
        token += 1
        let was = playing || loading
        synth.stopSpeaking(at: .immediate); player?.stop(); player = nil
        playing = false; paused = false; loading = false; lineOf = [:]; word = nil
        if was { persist() }
    }

    /// Forget the loaded book, so the next load reads its content again.
    func unload() { stop(); slug = nil }

    /// Reading with no audio saves the top line on screen once scrolling stops (and only past line one). As reading.js.
    @ObservationIgnored private var readSave: Task<Void, Never>?
    func seen(_ visible: [Int]) {
        guard !playing, !paused, let top = visible.min(), top > 0 else { return }
        readSave?.cancel()
        readSave = Task { try? await Task.sleep(for: .seconds(2)); guard !Task.isCancelled, !playing, top != line else { return }; line = top; persist() }
    }

    func persist() {
        Task { await Goal.shared.remind() }
        guard let save else { return }
        let st = ListenState(for: updatedAt, chapters: scripts, pos: .init(ch: ch, line: line, at: Date.now.timeIntervalSince1970 * 1000), marks: marks)
        Task { [slug] in
            let merged = await save(st)
            // Take another device's highlights, unless a toggle landed while this save was out.
            if self.slug == slug, marks == st.marks { marks = merged }
        }
    }

    func script(for i: Int) -> Task<[ListenState.Line]?, Never> {
        if let t = prefetch[i] { return t }
        let t = Task<[ListenState.Line]?, Never> { [talks = talks, full, chapters, slug] in
            guard i < chapters.count else { return nil }
            if !talks { return Self.read(chapters[i].text, full: full) }
            if let s = scripts["\(i)"] { return s }
            if let s = await Narrator.narrate(text: chapters[i].text, title: chapters[i].title, ch: i, total: chapters.count) {
                // A prefetch that lands after a book switch belongs to the old book. Saving it here
                // is how Adult Autism's chapter 2 ended up in The Optimist.
                if self.slug == slug { scripts["\(i)"] = s }
                return s
            }
            return nil
        }
        prefetch[i] = t
        return t
    }
    func invalidateScripts() { prefetch = [:] }


    /// Idle view: the current chapter's text, no audio.
    @MainActor
    private func showChapter() async {
        guard ch < chapters.count else { lines = []; return }
        lines = (talks ? scripts["\(ch)"] : nil) ?? read(ch)
    }

    @MainActor
    private func play(from: Int, fraction: Double? = nil, offset: Int = 0) async {
        // Screenshot runs are silent, whatever gets tapped: simulator audio plays out loud on Joshua's Mac.
        if CommandLine.flag("UITEST_PLAYER") || CommandLine.flag("UITEST_SNAPSHOT") { return }
        token += 1; let tok = token
        synth.stopSpeaking(at: .immediate); player?.stop(); player = nil; lineOf = [:]; paused = false; word = nil
        guard ch < chapters.count else { return }
        playing = true; loading = true; resumed = true
        var got = await script(for: ch).value
        guard tok == token else { return }
        loading = false
        if got == nil { ErrorLog.note("Narrate failed, chapter \(ch + 1)"); status = "Could not build the conversation; reading the notes."; got = read(ch) }
        guard let script = got, !script.isEmpty else { playing = false; return }
        lines = script
        if ch + 1 < chapters.count { _ = self.script(for: ch + 1); prefetchAudio(ch + 1) } // warm the next chapter
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        line = min(fraction.map { Int($0 * Double(script.count)) } ?? from, script.count - 1)
        let start = line; landed = (start, offset)
        if hosted {
            voice = "Natural voice"
            if await playNatural(script, from: line, tok: tok) { return }
            guard tok == token else { return }   // a line failed: keep going on the device voice from there
            status = ProOffer.shared.unlocked == false ? "Natural voices come with Kernel Pro. Using the device voice."
                : "Natural voice unavailable (\(Narrator.lastFailure ?? "unknown")). Using the device voice."
        }
        let reader = Self.deviceVoice(voiceID)
        voice = reader?.name ?? String(localized: "Device voice")
        for (k, l) in script[line...].enumerated() {
            let skip = k == 0 && line == start ? Self.wordStart(l.line, offset) : 0   // the natural voice may have moved on
            let u = AVSpeechUtterance(string: (l.line as NSString).substring(from: skip))
            u.voice = reader
            u.rate = Self.deviceRate(rate)
            lineOf[ObjectIdentifier(u)] = (line + k, skip)
            if line + k == script.count - 1 { lastUtterance = u }
            synth.speak(u)
        }
    }

    /// One line at a time: fetch the clip (the next one downloads while this one plays), play it, and
    /// light each word at the moment the server says it is spoken. True = handled to the end or stopped;
    /// false = a line could not be fetched or played, `line` is where the device voice should pick up.
    @MainActor
    private func playNatural(_ script: [ListenState.Line], from start: Int, tok: Int) async -> Bool {
        var next = Task { await Narrator.speak(script[start].line, host: narrator, ch: ch, slug: slug) }
        for i in start..<script.count {
            guard tok == token else { return true }
            let clip = await next.value
            guard tok == token else { return true }
            guard let clip, let p = try? AVAudioPlayer(data: clip.audio) else { line = i; return false }
            if i + 1 < script.count { let n = script[i + 1]; next = Task { await Narrator.speak(n.line, host: narrator, ch: ch, slug: slug) } }
            line = i; word = nil
            status = "\(chapters[ch].title) · \(i + 1)/\(lines.count)"
            player = p; p.volume = fade; p.enableRate = true; p.rate = rate; p.play()
            var w = 0
            while p.isPlaying || paused {
                guard tok == token else { p.stop(); return true }
                while w < clip.words.count, clip.words[w].t <= p.currentTime { let x = clip.words[w]; word = x.i ..< (x.i + x.n); w += 1 }
                try? await Task.sleep(for: .milliseconds(30))
            }
        }
        guard tok == token else { return true }
        player = nil
        chapterEnded()
        return true
    }

    func speechSynthesizer(_ s: AVSpeechSynthesizer, didStart u: AVSpeechUtterance) {
        if let i = lineOf[ObjectIdentifier(u)]?.line { line = i; word = nil; status = "\(chapters[ch].title) · \(i + 1)/\(lines.count)" }
    }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, willSpeakRangeOfSpeechString r: NSRange, utterance u: AVSpeechUtterance) {
        guard let at = lineOf[ObjectIdentifier(u)]?.offset else { return }
        word = at + r.location ..< (at + r.location + r.length)
    }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        guard u === lastUtterance, playing else { return }
        chapterEnded()
    }
}
