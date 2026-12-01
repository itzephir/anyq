import SwiftUI

struct PanelRowStyle: ButtonStyle {
    var selected = false
    var cornerRadius: CGFloat = 8
    @Environment(\.isFocused) private var focused
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(PanelStyle.text)
            .background(selected ? PanelStyle.selected : hovered || configuration.isPressed ? PanelStyle.raised : .clear)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(focused ? PanelStyle.accent : selected && cornerRadius > 0 ? PanelStyle.line : .clear, lineWidth: focused ? 2 : 1))
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
    }
}
