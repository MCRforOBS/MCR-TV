import AVFoundation
import MCRTVKit
import UIKit

/// HLS through the TV's own player: several seconds behind, but it works on
/// networks that block the low-delay picture.
@MainActor
final class SteadyWay: Way {
    var picture: (() -> Void)?
    var failed: ((Watch.Trouble) -> Void)?

    private let surface = PlayerSurface()
    private var player: AVPlayer?
    private var clock: Any?
    private var status: NSKeyValueObservation?
    private var ended: NSObjectProtocol?
    private var last: Double?
    private var stopped = false

    func start(_ studio: Studio, _ screen: String, in view: UIView) {
        view.fill(with: surface)
        guard let url = studio.steadyURL(screen) else { return fail(.noAnswer) }
        Task { [weak self] in
            let trouble = await Door.steady(url)
            guard let self, !self.stopped else { return }
            if let trouble { return self.fail(trouble) }
            self.play(url)
        }
    }

    private func play(_ url: URL) {
        let item = AVPlayerItem(url: url)
        let p = AVPlayer(playerItem: item)
        p.preventsDisplaySleepDuringVideoPlayback = true
        surface.layer.player = p
        surface.layer.videoGravity = .resizeAspect
        status = item.observe(\.status) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in self?.fail(.broke) }
        }
        ended = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.fail(.broke) }
        }
        // Called while the time moves on, and once when it jumps or stops.
        clock = p.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 2), queue: .main) { [weak self] time in
            MainActor.assumeIsolated { self?.moved(to: time.seconds) }
        }
        player = p
        p.play()
    }

    private func moved(to time: Double) {
        if let last, time > last { picture?() }
        last = time
    }

    private func fail(_ why: Watch.Trouble) {
        guard !stopped else { return }
        failed?(why)
    }

    func stop() {
        stopped = true
        status?.invalidate()
        if let ended { NotificationCenter.default.removeObserver(ended) }
        if let clock { player?.removeTimeObserver(clock) }
        player?.pause()
        player = nil
        surface.layer.player = nil
        surface.removeFromSuperview()
    }
}

private final class PlayerSurface: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    override var layer: AVPlayerLayer { super.layer as! AVPlayerLayer }
}
