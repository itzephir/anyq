import SwiftUI

struct MainView: View {
    @ObservedObject var store: PanelStore
    let showSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geometry in
                if geometry.size.width >= 650 {
                    HStack(spacing: 0) {
                        TopicSidebar(store: store).frame(width: 236)
                        Rectangle().fill(PanelStyle.line).frame(width: 1)
                            .ignoresSafeArea(edges: .top)
                        QueueView(store: store, showSettings: showSettings)
                    }
                } else {
                    VStack(spacing: 0) {
                        VStack(spacing: 0) {
                            HStack(spacing: 10) {
                                BrandMark(size: 24)
                                Text("anyq").font(PanelStyle.sans(18, medium: true))
                                Spacer()
                                ConnectionBadge(store: store)
                            }.padding(.bottom, 12)
                            TextField(store.text("search_topics"), text: $store.topicSearch)
                                .modifier(PanelFieldStyle()).accessibilityIdentifier("topic-search")
                            PanelMenu(title: store.topic.map { store.displayName($0.name) } ?? store.text("all_topics")) {
                                Button(store.text("all_topics")) { store.selectedTopic = nil }
                                ForEach(store.topics) { topic in
                                    Button(store.displayName(topic.name)) { store.selectedTopic = topic.id }
                                }
                            }.padding(.top, 8).accessibilityLabel(store.text("topics"))
                                .accessibilityIdentifier("topic-picker")
                        }.padding(16).background(PanelStyle.sidebar)
                        PanelStyle.divider
                        QueueView(store: store, showSettings: showSettings, narrow: true)
                    }
                }
            }
            PanelStyle.divider
            HStack(spacing: 12) {
                ConnectionBadge(store: store)
                Text(store.state?.path ?? "").font(PanelStyle.metadata).lineLimit(1).truncationMode(.middle)
                    .textSelection(.enabled).help(store.state?.path ?? "")
                Spacer(minLength: 0)
                Text(store.text("source_" + (store.state?.source ?? "default"))).font(PanelStyle.small).lineLimit(1)
            }.foregroundStyle(PanelStyle.muted).padding(.horizontal, 16).frame(height: 38)
                .background(PanelStyle.panel)
        }
        .font(PanelStyle.body).foregroundStyle(PanelStyle.text)
        .background(PanelStyle.background).tint(PanelStyle.accent)
        .onChange(of: store.selectedTopic) {
            if let selected = store.selectedTask, !store.tasks.contains(where: { $0.id == selected }) { store.selectedTask = nil }
        }
    }
}
