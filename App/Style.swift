import SwiftUI

/// MCR's component system (MCR-Manager `src/app.css`): dark canvas, square
/// corners, pale focus. Red is only for the mark and for on air.
enum Style {
    static let canvas = Color(hex: 0x10151B)
    static let panel = Color(hex: 0x161D25)
    static let raised = Color(hex: 0x1D2631)
    static let border = Color(hex: 0x344150)
    static let text = Color.white
    static let muted = Color(hex: 0xDCE4EF)
    static let focus = Color(hex: 0x8DBBFF)
    static let ready = Color(hex: 0x6FDC95)
    static let idle = Color(hex: 0x5B6B7F)
    static let warning = Color(hex: 0xFFF1CE)
    static let warningWell = Color(hex: 0x352D20)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// A full-width row picked with the remote.
struct RowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Row(configuration: configuration)
    }

    private struct Row: View {
        let configuration: ButtonStyle.Configuration
        @Environment(\.isFocused) private var focused

        var body: some View {
            configuration.label
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(Style.text)
                .padding(.horizontal, 32)
                .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
                .background(focused ? Style.raised : Style.panel)
                .overlay(Rectangle().strokeBorder(focused ? Style.focus : Style.border, lineWidth: focused ? 5 : 1.25))
                .opacity(configuration.isPressed ? 0.75 : 1)
        }
    }
}

/// The left side of a page: the mark, what to do, and why.
struct Page<Content: View>: View {
    let title: String
    let detail: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 90) {
            VStack(alignment: .leading, spacing: 28) {
                Image("Mark").resizable().scaledToFit().frame(height: 120).accessibilityHidden(true)
                Text(title).font(.system(size: 57, weight: .semibold)).foregroundStyle(Style.text)
                Text(detail).font(.system(size: 30)).foregroundStyle(Style.muted).lineSpacing(6)
                Spacer()
            }
            .frame(width: 620, alignment: .leading)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) { content }.padding(8)
            }
            .focusSection()
        }
        .padding(.top, 40)
    }
}
