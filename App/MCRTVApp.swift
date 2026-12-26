import SwiftUI

@main
struct MCRTVApp: App {
    @StateObject private var model = Model()

    var body: some Scene {
        WindowGroup {
            Root()
                .environmentObject(model)
                .preferredColorScheme(.dark)
        }
    }
}

struct Root: View {
    @EnvironmentObject private var model: Model
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            Style.canvas.ignoresSafeArea()
            switch model.page {
            case .find: FindView()
            case .screens: ScreensView()
            case .play(let studio, let screen): PlayView(studio: studio, screen: screen).id(screen.id)
            }
        }
        .onChange(of: phase, initial: true) { _, now in
            // A TV that's showing the studio never goes to the screen saver.
            UIApplication.shared.isIdleTimerDisabled = now == .active
            model.active(now == .active)
        }
    }
}
