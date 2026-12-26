import MCRTVKit
import SwiftUI

struct ScreensView: View {
    @EnvironmentObject private var model: Model

    var body: some View {
        Page(
            title: model.studioName,
            detail: "Pick what this TV shows. It starts by itself the next time the app opens."
        ) {
            if model.lost {
                Text("The studio isn't answering. Still trying.\nIf it moved to another network, choose Another studio.")
                    .font(.system(size: 28)).foregroundStyle(Style.warning)
                    .padding(24).frame(maxWidth: .infinity, alignment: .leading).background(Style.warningWell)
            }
            if let list = model.list {
                if list.screens.isEmpty {
                    Text("No screens yet. In MCR | Omni, add an output: Screens on the network.")
                        .font(.system(size: 30)).foregroundStyle(Style.muted).frame(minHeight: 92)
                }
                ForEach(list.screens) { s in
                    Button { model.play(s) } label: {
                        HStack(spacing: 24) {
                            Circle().fill(s.on ? Style.ready : Style.idle).frame(width: 18, height: 18).accessibilityHidden(true)
                            Text(s.name).lineLimit(1)
                            Spacer()
                            Text(s.on ? "Sending" : "Nothing sent yet").font(.system(size: 26)).foregroundStyle(Style.muted)
                        }
                    }
                    .buttonStyle(RowStyle())
                }
            } else if !model.lost {
                ProgressView().frame(minHeight: 92)
            }
            // Only once there's something above it: the first row there is gets
            // the focus, and that should be a screen.
            if model.list != nil || model.lost {
                Button("Another studio") { model.changeStudio() }.buttonStyle(RowStyle()).padding(.top, 36)
            }
        }
    }
}
