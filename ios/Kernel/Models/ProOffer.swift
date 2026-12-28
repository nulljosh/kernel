import Foundation
import Observation
import StoreKit

/// The Kernel Pro offer. The server answers 402 when natural voices need a subscription. That alone opens nothing:
/// the device voice reads on, and the plans come up once a chapter has been heard to its end, at most once a day.
@MainActor @Observable final class ProOffer {
    static let shared = ProOffer()
    private static let unlockedKey = "kernel.naturalUnlocked", askedKey = "kernel.proAsked"

    var show = false
    /// Whether natural voices play for this person, by the server's last answer. Nil until a summary is first played.
    private(set) var unlocked: Bool?
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        unlocked = defaults.object(forKey: Self.unlockedKey) == nil ? nil : defaults.bool(forKey: Self.unlockedKey)
    }

    /// The status /api/speak gave for a line. Anything but a yes or a no (a limit, a dropped connection) changes nothing.
    func answered(_ code: Int) {
        if code == 402 { set(false) } else if code == 200 { set(true) }
    }

    /// A chapter of a summary was heard to its end.
    func chapterHeard(now: Date = .now) {
        guard unlocked == false, now.timeIntervalSince1970 - defaults.double(forKey: Self.askedKey) > 86_400 else { return }
        defaults.set(now.timeIntervalSince1970, forKey: Self.askedKey)
        show = true
    }

    /// Thrown when a new book would be one more than the free plan holds.
    struct Needed: LocalizedError {
        var message: String { String(localized: "The free plan holds 3 books. Kernel Pro has no limit.") }
        var errorDescription: String? { message }
    }

    /// A page was shared in with no room left. Shares the once-a-day limit with chapterHeard.
    func ask(now: Date = .now) {
        guard now.timeIntervalSince1970 - defaults.double(forKey: Self.askedKey) > 86_400 else { return }
        defaults.set(now.timeIntervalSince1970, forKey: Self.askedKey)
        show = true
    }

    /// A subscription is live: close the offer and move what is playing to the natural voice.
    func bought() {
        show = false
        Task { await Inbox.importAll(into: DataStore.shared) }   // shared pages that were waiting for room
        guard unlocked != true else { return }   // a renewal changes nothing
        set(true)
        Speaker.shared.natural = true   // its didSet replays the current line, now with the subscription header
    }

    /// Purchases that arrive outside the plans screen: Restore, a parent's approval, another device, a renewal.
    func watch() async {
        for await r in Transaction.updates {
            guard case .verified(let t) = r else { continue }
            await t.finish()
            if API.live(t) { bought() }
        }
    }

    private func set(_ on: Bool) {
        guard unlocked != on else { return }
        unlocked = on
        defaults.set(on, forKey: Self.unlockedKey)
    }
}
