import SwiftUI

struct CompactView: View {
    @ObservedObject var store: PanelStore
    let open: (String?) -> Void
    let settings: () -> Void
    let quit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                BrandMark(size: 20)
                Text("anyq").font(.custom("IBMPlexSans-Medium", size: 15))
                Spacer()
                ConnectionBadge(store: store)
                Button { store.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless).accessibilityLabel(store.text("refresh"))
            }
            HStack(spacing: 20) {
                count(store.text("running"), store.state?.snapshot?.running)
                count(store.text("queued"), store.state?.snapshot?.queued)
                Spacer(minLength: 0)
            }
            Divider()
            if store.status == "error" || store.status == "stale" {
                Text(store.text(store.disconnected ? "service_error" : store.state?.errorKind ?? "unavailable"))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 4) {
                if store.state?.snapshot?.topics.isEmpty ?? true {
                    Text(store.text(store.status == "loading" ? "loading" : "no_topics")).foregroundStyle(.secondary)
                } else {
                    ForEach(Array((store.state?.snapshot?.topics ?? []).prefix(4))) { topic in
                        Button { open(topic.name) } label: {
                            HStack(spacing: 8) {
                                Text(topic.name).lineLimit(1)
                                Spacer()
                                Text("\(topic.running)/\(topic.capacity)").font(PanelStyle.mono)
                                Text("· \(topic.queued)").font(PanelStyle.mono).foregroundStyle(.secondary)
                            }.frame(minHeight: 24).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("compact-topic-\(topic.name)")
                    }
                }
            }
            Divider()
            HStack(spacing: 12) {
                Button(store.text("open")) { open(nil) }.keyboardShortcut(.return, modifiers: [])
                    .accessibilityIdentifier("compact-open-window")
                Spacer()
                Button(action: settings) { Image(systemName: "gearshape") }
                    .buttonStyle(.borderless).accessibilityLabel(store.text("settings"))
                Button(action: quit) { Image(systemName: "power") }
                    .buttonStyle(.borderless).accessibilityLabel(store.text("quit"))
            }
        }.padding(12).frame(width: 320).fixedSize(horizontal: false, vertical: true)
            .font(.custom("IBMPlexSans-Regular", size: 13)).controlSize(.small).tint(PanelStyle.accent)
            .accessibilityElement(children: .contain)
    }

    private func count(_ label: String, _ value: Int?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(value.map(String.init) ?? "—").font(.custom("IBMPlexSans-Medium", size: 18)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }
}
