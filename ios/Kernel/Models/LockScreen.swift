import AVFoundation
import MediaPlayer

/// The lock screen, Control Center, headphones and the car: the book, its chapter and cover, play or pause, back 15 and
/// forward 30 seconds, and the next chapter. `watch` follows the player itself, not a window, so it is right with every window closed.
@MainActor enum LockScreen {
    private static var ready = false
    private static var art: (slug: String, image: MPMediaItemArtwork)?

    /// Update now, and again whenever anything `update` read has changed.
    static func watch() {
        withObservationTracking { update() } onChange: { Task { @MainActor in watch() } }
    }
    private static var cut = false   // a call or Siri paused the book, so it may start it again

    static func update() {
        guard !CommandLine.flag("UITEST_SNAPSHOT"), !CommandLine.flag("UITEST_PLAYER") else { return }
        let s = Speaker.shared, center = MPNowPlayingInfoCenter.default()
        guard s.playing || s.paused, let slug = s.slug, s.chapters.indices.contains(s.ch) else {
            center.nowPlayingInfo = nil; center.playbackState = .stopped; return
        }
        listen()
        let sizes = s.lines.map(\.line.utf8.count), perSecond = 1100.0 / 60
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: s.chapters[s.ch].title,
            MPMediaItemPropertyAlbumTitle: DataStore.shared.summary(for: slug)?.title ?? "Kernel",
            MPMediaItemPropertyPlaybackDuration: Double(sizes.reduce(0, +)) / perSecond,   // at 1x; the rate does the rest
            MPNowPlayingInfoPropertyElapsedPlaybackTime: Double(sizes.prefix(s.line).reduce(0, +)) / perSecond,
            MPNowPlayingInfoPropertyPlaybackRate: s.paused || s.loading ? 0 : Double(s.rate),
            MPNowPlayingInfoPropertyChapterNumber: s.ch, MPNowPlayingInfoPropertyChapterCount: s.chapters.count,
        ]
        if let art, art.slug == slug { info[MPMediaItemPropertyArtwork] = art.image } else { cover(slug) }
        center.nowPlayingInfo = info
        center.playbackState = s.paused ? .paused : .playing
    }

    private static func cover(_ slug: String) {
        guard art?.slug != slug, let e = DataStore.shared.summary(for: slug), let url = DataStore.shared.cover(for: e) else { return }
        Task {
            guard let img = await CoverCache.load(url), Speaker.shared.slug == slug else { return }
            // The system asks for the picture off the main thread, so this closure must not belong to it.
            let give: @Sendable (CGSize) -> PlatformImage = { _ in img }
            art = (slug, MPMediaItemArtwork(boundsSize: img.size, requestHandler: give)); update()
        }
    }

    private static func listen() {
        guard !ready else { return }
        ready = true
        let c = MPRemoteCommandCenter.shared(), s = Speaker.shared
        c.skipBackwardCommand.preferredIntervals = [15]; c.skipForwardCommand.preferredIntervals = [30]
        let on = { (cmd: MPRemoteCommand, act: @escaping @MainActor () -> Void) in
            _ = cmd.addTarget { _ in Task { @MainActor in act() }; return .success }
        }
        on(c.togglePlayPauseCommand) { s.toggle() }
        on(c.playCommand) { if !s.playing || s.paused { s.toggle() } }
        on(c.pauseCommand) { if s.playing && !s.paused { s.toggle() } }
        on(c.skipBackwardCommand) { s.jump(-15) }
        on(c.skipForwardCommand) { s.jump(30) }
        on(c.nextTrackCommand) { s.skip(1) }
        on(c.previousTrackCommand) { s.skip(-1) }
        #if os(iOS)
        // A phone call or Siri pauses the book and hands it back; pulled headphones pause it.
        let n = NotificationCenter.default
        n.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { note in
            let began = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue
            let resume = (note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt).map { AVAudioSession.InterruptionOptions(rawValue: $0).contains(.shouldResume) } ?? false
            MainActor.assumeIsolated { if began { if s.playing && !s.paused { s.toggle(); cut = true } } else { if resume, cut, s.paused { s.toggle() }; cut = false } }
        }
        n.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { note in
            guard note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            MainActor.assumeIsolated { if s.playing && !s.paused { s.toggle() } }
        }
        #endif
    }
}
