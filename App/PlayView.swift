import AVFoundation
import MCRTVKit
import SwiftUI

/// The picture, full screen, for as long as the TV is on. The remote's Back
/// button returns to the list.
struct PlayView: View {
    @EnvironmentObject private var model: Model
    @Environment(\.scenePhase) private var phase
    @StateObject private var player = Player()
    let studio: Studio
    let screen: Screen

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            PictureView(player: player).ignoresSafeArea().accessibilityLabel(screen.name)
            if let note {
                VStack(spacing: 20) {
                    Text(screen.name).font(.system(size: 57, weight: .semibold)).foregroundStyle(Style.text)
                    Text(note).font(.system(size: 30)).foregroundStyle(Style.muted)
                }
            }
        }
        // Something has to hold the focus, or Back leaves the app.
        .focusable()
        .focusEffectDisabled()
        .onExitCommand { model.leave() }
        .onAppear { player.start(studio, screen.id, tv: model.tv) }
        .onDisappear { player.stop() }
        .onChange(of: model.moves) { player.start(studio, screen.id, tv: model.tv) }
        .onChange(of: phase) { _, now in
            if now == .active { player.start(studio, screen.id, tv: model.tv) }
            if now == .background { player.stop() }
        }
    }

    /// Never a frozen picture passed off as live: the picture is hidden
    /// whenever this says something.
    private var note: String? {
        switch player.showing {
        case .playing: nil
        case .connecting: "Connecting…"
        case .waiting: "Waiting for the studio to send this screen"
        case .lost: "The studio isn't answering. It starts again by itself."
        }
    }
}

private struct PictureView: UIViewRepresentable {
    let player: Player
    func makeUIView(context: Context) -> UIView { player.view }
    func updateUIView(_ view: UIView, context: Context) {}
}
