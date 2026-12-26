import LiveKitWebRTC
import MCRTVKit
import UIKit

/// WebRTC, straight from the studio: a fraction of a second behind.
@MainActor
final class LiveWay: NSObject, Way {
    var picture: (() -> Void)?
    var failed: ((Watch.Trouble) -> Void)?

    /// One for the life of the app. It only plays: no microphone, no voice
    /// processing, and the sound session is the app's own (`Player`).
    private static let factory: LKRTCPeerConnectionFactory = {
        LKRTCInitializeSSL()
        return LKRTCPeerConnectionFactory(
            audioDeviceModuleType: .audioEngine,
            bypassVoiceProcessing: true,
            encoderFactory: nil,
            decoderFactory: LKRTCDefaultVideoDecoderFactory(),
            audioProcessingModule: nil
        )
    }()

    private let surface = LKRTCMTLVideoView(frame: .zero)
    private let frames = FrameWatch()
    private var connection: LKRTCPeerConnection?
    private var track: LKRTCVideoTrack?
    private var gathered: CheckedContinuation<Void, Never>?
    private var stopped = false
    private let anyRoad: Bool

    init(anyRoad: Bool) {
        self.anyRoad = anyRoad
        super.init()
    }

    func start(_ studio: Studio, _ screen: String, in view: UIView) {
        surface.videoContentMode = .scaleAspectFit
        view.fill(with: surface)
        frames.arrived = { [weak self] in
            Task { @MainActor in
                guard let self, !self.stopped else { return }
                self.picture?()
            }
        }

        let c = LKRTCConfiguration()
        c.sdpSemantics = .unifiedPlan
        c.bundlePolicy = .maxBundle
        // The studio is on this network: no outside servers are asked.
        c.iceServers = []
        c.tcpCandidatePolicy = anyRoad ? .enabled : .disabled
        let none = LKRTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        guard let pc = Self.factory.peerConnection(with: c, constraints: none, delegate: self) else {
            return fail(.broke)
        }
        connection = pc
        let receive = LKRTCRtpTransceiverInit()
        receive.direction = .recvOnly
        pc.addTransceiver(of: .video, init: receive)
        pc.addTransceiver(of: .audio, init: receive)
        Task { [weak self] in await self?.connect(pc, none, studio, screen) }
    }

    private func connect(_ pc: LKRTCPeerConnection, _ constraints: LKRTCMediaConstraints, _ studio: Studio, _ screen: String) async {
        let made: String? = await withCheckedContinuation { done in
            pc.offer(for: constraints) { sdp, _ in done.resume(returning: sdp?.sdp) }
        }
        guard !stopped, let made else { return fail(.broke) }
        let local = LKRTCSessionDescription(type: .offer, sdp: Offer.stereo(made))
        guard await Self.set({ pc.setLocalDescription(local, completionHandler: $0) }), !stopped else {
            return fail(.broke)
        }
        await gather(pc)
        guard !stopped, let sdp = pc.localDescription?.sdp else { return fail(.broke) }
        switch await Door.offer(sdp, studio, screen) {
        case .trouble(let why): fail(why)
        case .sdp(let answer):
            guard !stopped else { return }
            let remote = LKRTCSessionDescription(type: .answer, sdp: answer)
            guard await Self.set({ pc.setRemoteDescription(remote, completionHandler: $0) }) else {
                return fail(.broke)
            }
            guard !stopped else { return }
            for t in pc.transceivers where t.mediaType == .video {
                guard let video = t.receiver.track as? LKRTCVideoTrack else { continue }
                video.add(surface)
                video.add(frames)
                track = video
            }
        }
    }

    private static func set(_ go: (@escaping @Sendable (Error?) -> Void) -> Void) async -> Bool {
        await withCheckedContinuation { done in go { error in done.resume(returning: error == nil) } }
    }

    /// Waits for this TV's own addresses, at most a second.
    private func gather(_ pc: LKRTCPeerConnection) async {
        guard pc.iceGatheringState != .complete else { return }
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            gathered = done
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(1))
                self?.gatheringDone()
            }
        }
    }

    private func gatheringDone() {
        gathered?.resume()
        gathered = nil
    }

    private func fail(_ why: Watch.Trouble) {
        guard !stopped else { return }
        failed?(why)
    }

    func stop() {
        stopped = true
        frames.arrived = nil
        gatheringDone()
        track?.remove(surface)
        track?.remove(frames)
        track = nil
        connection?.delegate = nil
        connection?.close()
        connection = nil
        surface.removeFromSuperview()
    }
}

/// Called on WebRTC's own threads.
extension LiveWay: LKRTCPeerConnectionDelegate {
    nonisolated func peerConnection(_: LKRTCPeerConnection, didChange state: LKRTCPeerConnectionState) {
        guard state == .failed else { return }
        Task { @MainActor in self.fail(.broke) }
    }

    nonisolated func peerConnection(_: LKRTCPeerConnection, didChange state: LKRTCIceGatheringState) {
        guard state == .complete else { return }
        Task { @MainActor in self.gatheringDone() }
    }

    nonisolated func peerConnection(_: LKRTCPeerConnection, didChange _: LKRTCSignalingState) {}
    nonisolated func peerConnection(_: LKRTCPeerConnection, didChange _: LKRTCIceConnectionState) {}
    nonisolated func peerConnection(_: LKRTCPeerConnection, didAdd _: LKRTCMediaStream) {}
    nonisolated func peerConnection(_: LKRTCPeerConnection, didRemove _: LKRTCMediaStream) {}
    nonisolated func peerConnection(_: LKRTCPeerConnection, didGenerate _: LKRTCIceCandidate) {}
    nonisolated func peerConnection(_: LKRTCPeerConnection, didRemove _: [LKRTCIceCandidate]) {}
    nonisolated func peerConnection(_: LKRTCPeerConnection, didOpen _: LKRTCDataChannel) {}
    nonisolated func peerConnectionShouldNegotiate(_: LKRTCPeerConnection) {}
}

/// Says that pictures are arriving, at most five times a second.
private final class FrameWatch: NSObject, LKRTCVideoRenderer, @unchecked Sendable {
    private let lock = NSLock()
    private var last: TimeInterval = 0
    private var tell: (@Sendable () -> Void)?

    var arrived: (@Sendable () -> Void)? {
        get { lock.withLock { tell } }
        set { lock.withLock { tell = newValue } }
    }

    func setSize(_: CGSize) {}

    func renderFrame(_ frame: LKRTCVideoFrame?) {
        guard frame != nil else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let go: (@Sendable () -> Void)? = lock.withLock {
            guard now - last >= 0.2 else { return nil }
            last = now
            return tell
        }
        go?()
    }
}
