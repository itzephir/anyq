import SwiftUI

struct CompactView: View {
    @ObservedObject var store: PanelStore
    let open: () -> Void
    let settings: () -> Void
    let quit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                BrandMark(size: 25)
                Text("anyq").font(PanelStyle.sans(17, medium: true))
                Spacer(minLength: 0)
                ConnectionBadge(store: store)
            }.padding(.bottom, 16)
            HStack(spacing: 20) {
                count(store.text("running"), store.state?.snapshot?.running)
                count(store.text("queued"), store.state?.snapshot?.queued)
                Spacer(minLength: 0)
            }.padding(.bottom, 14)
            PanelStyle.divider
            if store.status == "error" || store.status == "stale" {
                Text(store.text(store.disconnected ? "service_error" : store.state?.errorKind ?? "unavailable"))
                    .font(PanelStyle.small).foregroundStyle(PanelStyle.warning)
                    .fixedSize(horizontal: false, vertical: true).padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(PanelStyle.warningBackground, in: RoundedRectangle(cornerRadius: 8))
                    .padding(.top, 10)
            }
            VStack(alignment: .leading, spacing: 0) {
                if store.state?.snapshot?.topics.isEmpty ?? true {
                    Text(store.text(store.status == "loading" ? "loading" : "no_topics"))
                        .font(PanelStyle.small).foregroundStyle(PanelStyle.muted).padding(.vertical, 12)
                } else {
                    ForEach(Array((store.state?.snapshot?.topics ?? []).prefix(4))) { topic in
                        HStack(spacing: 8) {
                            Text(store.displayName(topic.name)).font(PanelStyle.metadata).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 8)
                            Text("\(topic.running)/\(topic.capacity) · \(topic.queued)")
                                .font(PanelStyle.metadata).foregroundStyle(PanelStyle.muted).fixedSize()
                        }.frame(height: 34).contentShape(Rectangle())
                            .accessibilityElement(children: .combine).accessibilityIdentifier("compact-topic-\(topic.name)")
                    }
                }
            }.padding(.vertical, 6)
            PanelStyle.divider
            HStack(spacing: 6) {
                Button(action: open) { Text(store.text("open")).frame(maxWidth: .infinity) }
                    .buttonStyle(PanelButtonStyle(primary: true))
                    .frame(maxWidth: .infinity).accessibilityIdentifier("compact-open-window")
                Button(action: settings) { Image(systemName: "gearshape").font(.system(size: 15)) }
                    .buttonStyle(PanelButtonStyle(icon: true)).accessibilityLabel(store.text("settings"))
                Button { store.refresh() } label: { Image(systemName: "arrow.clockwise").font(.system(size: 15)) }
                    .buttonStyle(PanelButtonStyle(icon: true)).accessibilityLabel(store.text("refresh"))
                    .accessibilityIdentifier("compact-refresh")
                Button(action: quit) { Image(systemName: "power").font(.system(size: 15)) }
                    .buttonStyle(PanelButtonStyle(icon: true)).accessibilityLabel(store.text("quit"))
                    .help(store.text("quit")).accessibilityIdentifier("compact-quit")
            }.padding(.top, 12)
        }.padding(.horizontal, 18).padding(.top, 17).padding(.bottom, 14)
            .frame(width: 320).fixedSize(horizontal: false, vertical: true)
            .font(PanelStyle.body).foregroundStyle(PanelStyle.text)
            .background(PanelStyle.background).tint(PanelStyle.accent)
            .accessibilityElement(children: .contain)
    }

    private func count(_ label: String, _ value: Int?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(value.map(String.init) ?? "—").font(PanelStyle.sans(20)).monospacedDigit()
            Text(label).font(PanelStyle.small).foregroundStyle(PanelStyle.muted)
        }
    }
}
