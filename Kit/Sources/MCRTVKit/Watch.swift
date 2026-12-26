import Foundation

/// Keeps a picture playing unattended: which way to play it, when to give up
/// on a try and when to start the next one. It only decides; the app's
/// player carries it out. Times are seconds on any clock that only goes up.
public struct Watch: Equatable, Sendable {
    public enum Way: Equatable, Sendable {
        /// WebRTC, a fraction of a second behind.
        case live
        /// HLS, several seconds behind, for networks that block the other.
        case steady
    }

    public enum Showing: Equatable, Sendable {
        case connecting
        case playing(Way)
        /// The studio answers but isn't sending this screen.
        case waiting
        /// The studio doesn't answer.
        case lost
    }

    public enum Do: Equatable, Sendable {
        case start(Way)
        case stop
    }

    /// Why a try ended.
    public enum Trouble: Equatable, Sendable {
        case notSending
        case noAnswer
        case broke
    }

    /// No first picture within this long: the try failed.
    public static let firstPicture: [Way: Double] = [.live: 8, .steady: 25]
    /// Pictures stopped for this long: start again.
    public static let stalled: [Way: Double] = [.live: 4, .steady: 15]
    /// Failed low-delay tries in a row before the steady stream.
    public static let liveTries = 2
    /// While the steady stream plays, low delay is tried again after this
    /// long, only when the picture breaks by itself anyway.
    public static let liveAgain: Double = 10 * 60

    public private(set) var showing: Showing = .connecting
    public private(set) var way: Way = .live

    /// The first low-delay try takes only the quickest road (UDP), which
    /// drops a late picture instead of waiting for it. The next one may
    /// also use TCP, for networks that block UDP.
    public var anyRoad: Bool { liveFailures > 0 }

    private var running = false
    private var began: Double = 0
    private var lastPicture: Double?
    private var retryAt: Double?
    private var wait: Double = 1
    private var liveFailures = 0
    private var gaveUpLive: Double?

    public init() {}

    public mutating func begin(_ now: Double) -> [Do] {
        self = Watch()
        return start(now)
    }

    private mutating func start(_ now: Double) -> [Do] {
        if way == .steady, let at = gaveUpLive, now - at >= Self.liveAgain {
            way = .live
            liveFailures = 0
            gaveUpLive = nil
        }
        running = true
        began = now
        lastPicture = nil
        retryAt = nil
        return [.start(way)]
    }

    /// A picture was shown.
    public mutating func picture(_ now: Double) {
        guard running else { return }
        lastPicture = now
        showing = .playing(way)
        wait = 1
        if way == .live { liveFailures = 0 }
    }

    /// The try ended.
    public mutating func failed(_ why: Trouble, _ now: Double) -> [Do] {
        guard running else { return [] }
        let played = lastPicture != nil
        running = false
        lastPicture = nil
        switch why {
        case .notSending: showing = .waiting
        // Also a studio that's starting up and answers "not yet". The steady
        // stream wouldn't help there, and would leave the TV seconds behind.
        case .noAnswer: showing = .lost
        case .broke:
            showing = .connecting
            // Only a studio that's sending says anything about the network.
            if way == .live, !played {
                liveFailures += 1
                if liveFailures >= Self.liveTries {
                    way = .steady
                    gaveUpLive = now
                    wait = 1
                }
            }
        }
        retryAt = now + wait
        // Up to 5 s: a TV on the wall should come back quickly, and one
        // small question every 5 s is nothing to the studio.
        wait = min(wait * 2, 5)
        return [.stop]
    }

    /// Called about twice a second.
    public mutating func tick(_ now: Double) -> [Do] {
        if running {
            if let last = lastPicture {
                if now - last >= Self.stalled[way]! { return failed(.broke, now) }
            } else if now - began >= Self.firstPicture[way]! {
                return failed(.broke, now)
            }
            return []
        }
        if let at = retryAt, now >= at { return start(now) }
        return []
    }
}
