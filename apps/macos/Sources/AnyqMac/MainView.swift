import SwiftUI

struct MainView: View {
    @ObservedObject var store: PanelStore
    let showSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                BrandMark()
                VStack(alignment: .leading, spacing: 0) {
                    Text("anyq").font(.custom("IBMPlexSans-Medium", size: 18))
                    Text(store.text("queue")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                ConnectionBadge(store: store)
                Button { store.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .help(store.text(store.disconnected ? "reconnect" : "refresh"))
                    .accessibilityLabel(store.text("refresh")).accessibilityIdentifier("refresh")
                Button(action: showSettings) { Image(systemName: "gearshape") }
                    .help(store.text("settings")).accessibilityLabel(store.text("settings"))
                    .accessibilityIdentifier("settings")
            }.padding(16)
            Divider()
            GeometryReader { geometry in
                if geometry.size.width >= 650 {
                    HSplitView {
                        TopicSidebar(store: store).frame(minWidth: 200, idealWidth: 228, maxWidth: 300)
                        QueueView(store: store).frame(minWidth: 360)
                    }
                } else {
                    VStack(spacing: 0) {
                        VStack(spacing: 8) {
                            TextField(store.text("search_topics"), text: $store.topicSearch)
                                .textFieldStyle(.roundedBorder).accessibilityIdentifier("topic-search")
                            Picker(store.text("topics"), selection: $store.selectedTopic) {
                                Text(store.text("all_topics")).tag(nil as String?)
                                ForEach(store.topics) { topic in
                                    Text(topic.name).tag(Optional(topic.name))
                                }
                            }.accessibilityElement(children: .contain).accessibilityIdentifier("topic-picker")
                        }.padding(12)
                        Divider()
                        QueueView(store: store)
                    }
                }
            }
            Divider()
            HStack {
                Text(store.state?.path ?? "").font(PanelStyle.mono).lineLimit(1).truncationMode(.middle)
                    .textSelection(.enabled).help(store.state?.path ?? "")
                Spacer(minLength: 8)
                Text(store.text("source_" + (store.state?.source ?? "default"))).font(.caption)
            }.foregroundStyle(.secondary).padding(.horizontal, 16).padding(.vertical, 8)
        }
        .font(PanelStyle.body).tint(PanelStyle.accent)
        .onChange(of: store.selectedTopic) {
            if let selected = store.selectedTask, !store.tasks.contains(where: { $0.id == selected }) { store.selectedTask = nil }
        }
        .accessibilityIdentifier("main-content")
    }
}

