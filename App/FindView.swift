import MCRTVKit
import SwiftUI

struct FindView: View {
    @EnvironmentObject private var model: Model
    @State private var address = ""

    var body: some View {
        Page(
            title: "Find your studio",
            detail: "On the studio computer, open MCR | Omni, click the screen this TV should show, then press Let TVs find this studio."
        ) {
            if model.found.isEmpty {
                HStack(spacing: 24) {
                    ProgressView()
                    Text("Looking for studios on this network…").font(.system(size: 30)).foregroundStyle(Style.muted)
                }
                .frame(minHeight: 92)
            }
            ForEach(model.found) { s in
                Button(s.name) { model.pick(s) }.buttonStyle(RowStyle())
            }
            Text("Or type the address").font(.system(size: 28, weight: .medium)).foregroundStyle(Style.muted).padding(.top, 36)
            TextField("192.168.1.10", text: $address)
                .keyboardType(.numbersAndPunctuation)
                .autocorrectionDisabled()
                .onSubmit { Task { await model.typed(address) } }
            if model.checking {
                ProgressView()
            } else if let problem = model.typedProblem {
                Text(problem).font(.system(size: 28)).foregroundStyle(Style.warning)
                    .padding(24).frame(maxWidth: .infinity, alignment: .leading).background(Style.warningWell)
            }
        }
        .onExitCommand(perform: model.remembered.studio == nil ? nil : { model.backToScreens() })
    }
}
