import AppKit
import CoreText
import SwiftUI

struct ConnectionBadge: View {
    @ObservedObject var store: PanelStore

    var body: some View {
        Label(store.text(store.status), systemImage: store.status == "live" ? "checkmark.circle" : store.status == "loading" ? "clock" : "exclamationmark.triangle")
            .font(.caption).foregroundStyle(store.status == "live" ? PanelStyle.accent : .secondary)
            .accessibilityIdentifier("connection-status")
    }
}
