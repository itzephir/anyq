import SwiftUI

struct TopicSidebar: View {
    @ObservedObject var store: PanelStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(store.text("topics")).font(.headline).padding(.top, 16)
            TextField(store.text("search_topics"), text: $store.topicSearch)
                .textFieldStyle(.roundedBorder).accessibilityIdentifier("topic-search")
            List(selection: $store.selectedTopic) {
                Text(store.text("all_topics")).tag(nil as String?)
                ForEach(store.topics) { topic in
                    HStack {
                        Text(topic.name).lineLimit(1)
                        Spacer()
                        Text("\(topic.running)/\(topic.capacity)").font(PanelStyle.mono).foregroundStyle(.secondary)
                    }.tag(Optional(topic.name)).help("\(store.text("queued")): \(topic.queued)")
                }
            }.listStyle(.sidebar).accessibilityIdentifier("topic-list")
            if store.topics.isEmpty {
                Text(store.text(store.topicSearch.isEmpty ? "no_topics" : "no_topic_results"))
                    .foregroundStyle(.secondary).font(.caption).padding(.bottom, 16)
            }
        }.padding(.horizontal, 12)
    }
}

