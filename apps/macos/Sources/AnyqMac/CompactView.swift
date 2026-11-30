import SwiftUI

struct CompactView: View {
    @ObservedObject var store: PanelStore
    let open: (String?) -> Void
    let settings: () -> Void
    let quit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                BrandMark(size: 24)
                Text("anyq").font(.custom("IBMPlexSans-Medium", size: 18))
                Spacer()
                ConnectionBadge(store: store)
                Button { store.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .accessibilityLabel(store.text("refresh"))
            }
            HStack(spacing: 32) {
                count(store.text("running"), store.state?.snapshot?.running ?? 0)
                count(store.text("queued"), store.state?.snapshot?.queued ?? 0)
                Spacer()
            }
            Divider()
            if store.status == "error" || store.status == "stale" {
                Text(store.text(store.disconnected ? "service_error" : store.state?.errorKind ?? "unavailable"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if store.state?.snapshot?.topics.isEmpty ?? true {
                Text(store.text(store.status == "loading" ? "loading" : "no_topics")).foregroundStyle(.secondary)
            } else {
                ForEach(Array((store.state?.snapshot?.topics ?? []).prefix(4))) { topic in
                    Button { open(topic.name) } label: {
                        HStack {
                            Text(topic.name).lineLimit(1)
                            Spacer()
                            Text("\(topic.running)/\(topic.capacity)").font(PanelStyle.mono)
                            Text("· \(topic.queued)").font(PanelStyle.mono).foregroundStyle(.secondary)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("compact-topic-\(topic.name)")
                }
            }
            Divider()
            HStack {
                Button(store.text("open")) { open(nil) }.keyboardShortcut(.return, modifiers: [])
                Spacer()
                Button(action: settings) { Image(systemName: "gearshape") }.accessibilityLabel(store.text("settings"))
                Button(action: quit) { Image(systemName: "power") }.accessibilityLabel(store.text("quit"))
            }
        }.padding(20).frame(width: 360).font(PanelStyle.body).tint(PanelStyle.accent)
            .accessibilityIdentifier("compact-content")
    }

    private func count(_ label: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(value)").font(.custom("IBMPlexSans-Medium", size: 28)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }
}
