import SwiftUI

struct PanelButtonStyle: ButtonStyle {
    var primary = false
    var icon = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(PanelStyle.sans(13, medium: primary))
            .foregroundStyle(PanelStyle.text)
            .frame(minWidth: icon ? 32 : nil, minHeight: 32)
            .padding(.horizontal, icon ? 0 : 12)
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(configuration.isPressed || hovered ? PanelStyle.raised : primary ? PanelStyle.selected : icon ? .clear : PanelStyle.panel)
                    .overlay(RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(focused || primary ? PanelStyle.accent : icon && !hovered ? .clear : PanelStyle.line, lineWidth: focused ? 2 : 1))
                    .drawingGroup(colorMode: .nonLinear)
            }
            .contentShape(RoundedRectangle(cornerRadius: 8))
            .opacity(enabled ? 1 : 0.5)
            .onHover { hovered = $0 }
    }
}
