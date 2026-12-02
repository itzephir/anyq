import SwiftUI

struct TopicSidebar: View {
    @ObservedObject var store: PanelStore
    @FocusState private var focused: TopicSelection?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                BrandMark(size: 28)
                Text("anyq").font(PanelStyle.sans(19, medium: true))
                Spacer(minLength: 0)
                Text("\(store.state?.snapshot?.topics.count ?? 0)")
                    .font(PanelStyle.small).foregroundStyle(PanelStyle.muted)
            }.padding(.horizontal, 6).padding(.bottom, 24)
            Text(store.text("topics")).font(PanelStyle.heading).padding(.horizontal, 6).padding(.bottom, 12)
            TextField(store.text("search_topics"), text: $store.topicSearch)
                .modifier(PanelFieldStyle()).accessibilityIdentifier("topic-search").padding(.bottom, 12)
            PanelScrollView {
                VStack(spacing: 4) {
                    Button { store.selectedTopic = nil } label: {
                        HStack {
                            Image(systemName: "square.grid.2x2").font(.system(size: 13))
                            Text(store.text("all_topics")).font(PanelStyle.small)
                            Spacer()
                        }.padding(12)
                    }.buttonStyle(PanelRowStyle(selected: store.selectedTopic == nil))
                        .accessibilityAddTraits(store.selectedTopic == nil ? .isSelected : [])
                        .focused($focused, equals: .all).onMoveCommand(perform: move)
                        .accessibilityIdentifier("all-topics")
                    ForEach(store.topics) { topic in
                        Button { store.selectedTopic = topic.id } label: {
                            VStack(spacing: 10) {
                                HStack(spacing: 8) {
                                    Text(store.displayName(topic.name)).font(PanelStyle.mono).lineLimit(1).truncationMode(.middle)
                                    Spacer(minLength: 4)
                                    Text("\(topic.running)/\(topic.capacity)").font(PanelStyle.metadata).foregroundStyle(PanelStyle.muted)
                                }
                                HStack(spacing: 10) {
                                    GeometryReader { geometry in
                                        Capsule().fill(PanelStyle.line)
                                        Capsule().fill(PanelStyle.accent)
                                            .frame(width: geometry.size.width * min(1, CGFloat(topic.running) / CGFloat(max(1, topic.capacity))))
                                    }.frame(height: 4)
                                    Text("\(topic.queued) " + store.text("queued")).font(PanelStyle.sans(11))
                                        .foregroundStyle(PanelStyle.muted).fixedSize()
                                }
                            }.padding(12).frame(maxWidth: .infinity)
                        }.buttonStyle(PanelRowStyle(selected: store.selectedTopic == topic.id))
                            .accessibilityAddTraits(store.selectedTopic == topic.id ? .isSelected : [])
                            .focused($focused, equals: .topic(topic.id)).onMoveCommand(perform: move)
                            .accessibilityIdentifier("topic-" + topic.name)
                    }
                    if store.topics.isEmpty {
                        Text(store.text(store.topicSearch.isEmpty ? "no_topics" : "no_topic_results"))
                            .foregroundStyle(PanelStyle.muted).font(PanelStyle.small).padding(12)
                    }
                }.padding(.trailing, 6).padding(.bottom, 12)
            }.accessibilityIdentifier("topic-list")
        }.padding(.horizontal, 16).padding(.top, 24).background(PanelStyle.sidebar)
    }

    private func move(_ direction: MoveCommandDirection) {
        guard direction == .up || direction == .down else { return }
        let choices: [TopicSelection] = [.all] + store.topics.map { .topic($0.id) }
        let current = choices.firstIndex(of: focused ?? .all) ?? 0
        let next = choices[min(choices.count - 1, max(0, current + (direction == .down ? 1 : -1)))]
        focused = next
        if case .topic(let id) = next { store.selectedTopic = id } else { store.selectedTopic = nil }
    }
}
