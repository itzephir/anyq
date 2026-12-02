import SwiftUI

struct PanelMenu<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        Menu(content: content) { Text(title).font(PanelStyle.body) }
            .menuStyle(.borderlessButton).menuIndicator(.visible)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).frame(height: 36)
            .background(PanelStyle.panel, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(PanelStyle.line))
            .foregroundStyle(PanelStyle.text).tint(PanelStyle.text)
    }
}
