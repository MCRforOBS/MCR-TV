import AVFoundation
import MCRTVKit
import UIKit

/// Carries out what `Watch` decides: plays the low-delay picture, or the
/// steady stream where the network blocks it, and starts again by itself.
@MainActor
final class Player: ObservableObject {
    @Published private(set) var showing: Watch.Showing = .connecting
    let view = UIView()

    private var watch = Watch()
    private var way: (any Way)?
    private var studio: Studio?
    private var screen = ""
    private var tv = ""
    private var beat: Task<Void, Never>?
    /// Goes up with every try, so late news from an old one is ignored.
    private var attempt = 0

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    func start(_ studio: Studio, _ screen: String, tv: String) {
        stop()
        (self.studio, self.screen, self.tv) = (studio, screen, tv)
        view.backgroundColor = .black
        // Plays with the TV's volume and never records.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
        run(watch.begin(now))
        beat = Task { [weak self] in
            var n = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard let self, !Task.isCancelled else { return }
                self.run(self.watch.tick(self.now))
                n += 1
                // Core counts screens that pinged in the last 30 s.
                if n % 20 == 2, case .playing = self.showing {
                    let (studio, screen, tv) = (studio, screen, tv)
                    Task { await Door.ping(studio, screen, tv: tv) }
                }
            }
        }
    }

    func stop() {
        beat?.cancel()
        beat = nil
        attempt += 1
        way?.stop()
        way = nil
    }

    private func run(_ todo: [Watch.Do]) {
        for d in todo {
            attempt += 1
            way?.stop()
            way = nil
            if case .start(let which) = d, let studio {
                let mine = attempt
                let next: any Way = which == .live ? LiveWay(anyRoad: watch.anyRoad) : SteadyWay()
                next.picture = { [weak self] in
                    guard let self, self.attempt == mine else { return }
                    self.watch.picture(self.now)
                    self.tell()
                }
                next.failed = { [weak self] why in
                    guard let self, self.attempt == mine else { return }
                    self.run(self.watch.failed(why, self.now))
                }
                way = next
                next.start(studio, screen, in: view)
            }
        }
        tell()
    }

    private func tell() {
        if showing != watch.showing { showing = watch.showing }
        if case .playing = watch.showing { view.alpha = 1 } else { view.alpha = 0 }
    }
}

/// One way of playing, for one try. Both callbacks come on the main thread.
@MainActor
protocol Way: AnyObject {
    var picture: (() -> Void)? { get set }
    var failed: ((Watch.Trouble) -> Void)? { get set }
    func start(_ studio: Studio, _ screen: String, in view: UIView)
    func stop()
}

extension UIView {
    func fill(with child: UIView) {
        child.frame = bounds
        child.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(child)
    }
}
