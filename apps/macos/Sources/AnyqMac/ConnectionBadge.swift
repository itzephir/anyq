import SwiftUI

struct ConnectionBadge: View {
    @ObservedObject var store: PanelStore

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(store.status == "live" ? PanelStyle.good : store.status == "loading" ? PanelStyle.muted : PanelStyle.warning)
                .frame(width: 6, height: 6)
            Text(store.text(store.status)).font(PanelStyle.small).foregroundStyle(PanelStyle.muted).lineLimit(1)
        }.fixedSize().accessibilityElement(children: .combine).accessibilityIdentifier("connection-status")
    }
}
