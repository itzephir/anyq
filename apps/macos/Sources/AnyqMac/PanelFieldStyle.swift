import SwiftUI

struct PanelFieldStyle: ViewModifier {
    var font = PanelStyle.body
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content.textFieldStyle(.plain)
            .font(font)
            .foregroundStyle(PanelStyle.text)
            .padding(.horizontal, 11)
            .frame(height: 36)
            .background(PanelStyle.panel, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(focused ? PanelStyle.accent : PanelStyle.line, lineWidth: focused ? 2 : 1))
            .focused($focused)
    }
}
