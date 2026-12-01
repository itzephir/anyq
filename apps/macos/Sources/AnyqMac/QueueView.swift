import SwiftUI

struct QueueView: View {
    @ObservedObject var store: PanelStore
    let showSettings: () -> Void
    var narrow = false
    @FocusState private var focusedTask: UInt64?

    var body: some View {
        PanelScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(store.topic.map { store.displayName($0.name) } ?? store.text("all_topics"))
                            .font(store.topic == nil ? PanelStyle.sans(22, medium: true) : .custom("IBMPlexMono-Regular", size: 23))
                            .lineLimit(1).textSelection(.enabled)
                        Text(store.topic.map { store.text("topic_autostart") + ": " + store.text($0.autostart.map { $0 ? "yes" : "no" } ?? "inherited") } ?? store.text("queue"))
                            .font(PanelStyle.small).foregroundStyle(PanelStyle.muted)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 4) {
                        Button { store.refresh() } label: { Image(systemName: "arrow.clockwise").font(.system(size: 15)) }
                            .buttonStyle(PanelButtonStyle(icon: true))
                            .help(store.text(store.disconnected ? "reconnect" : "refresh"))
                            .accessibilityLabel(store.text("refresh")).accessibilityIdentifier("refresh")
                        Button(action: showSettings) { Image(systemName: "gearshape").font(.system(size: 15)) }
                            .buttonStyle(PanelButtonStyle(icon: true))
                            .help(store.text("settings")).accessibilityLabel(store.text("settings")).accessibilityIdentifier("settings")
                    }
                }
                if store.status == "stale" || store.status == "error" { warning }
                HStack(spacing: 12) {
                    summary(store.text("running"), store.topic?.running ?? store.state?.snapshot?.running,
                            capacity: store.topic?.capacity)
                    summary(store.text("queued"), store.topic?.queued ?? store.state?.snapshot?.queued)
                }
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Text(store.text("tasks")).font(PanelStyle.heading)
                        Text("\(store.tasks.count)").font(PanelStyle.metadata).foregroundStyle(PanelStyle.muted)
                            .padding(.horizontal, 7).padding(.vertical, 4)
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(PanelStyle.line))
                        Spacer(minLength: 0)
                        if !narrow { search.frame(width: 160) }
                    }
                    if narrow { search }
                    if store.tasks.isEmpty { empty } else { table }
                }
                if let task = store.tasks.first(where: { $0.id == store.selectedTask }) {
                    TaskDetails(store: store, task: task)
                }
                Text(store.text("ownership")).font(PanelStyle.small).foregroundStyle(PanelStyle.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }.padding(narrow ? 16 : 28).frame(maxWidth: .infinity, alignment: .topLeading)
                .font(PanelStyle.body).foregroundStyle(PanelStyle.text)
        }
    }

    private var search: some View {
        TextField(store.text("search_tasks"), text: $store.taskSearch)
            .modifier(PanelFieldStyle()).accessibilityIdentifier("task-search")
    }

    private var table: some View {
        VStack(spacing: 0) {
            ForEach(store.tasks) { task in
                if task.id != store.tasks.first?.id { PanelStyle.divider }
                Button { store.selectedTask = task.id } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "doc.text").font(.system(size: 15)).foregroundStyle(PanelStyle.muted).frame(width: 20)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(store.displayName(task.name)).font(PanelStyle.mono).lineLimit(1).truncationMode(.middle)
                            Text(task.topics.map(store.displayName).joined(separator: " · ")).font(PanelStyle.sans(11)).foregroundStyle(PanelStyle.muted).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        TaskBadge(title: store.text(task.state), running: task.state == "running")
                    }.padding(.horizontal, 14).padding(.vertical, 12).frame(minHeight: 64)
                        .overlay(alignment: .leading) {
                            if store.selectedTask == task.id { Rectangle().fill(PanelStyle.accent).frame(width: 2) }
                        }
                }.buttonStyle(PanelRowStyle(selected: store.selectedTask == task.id, cornerRadius: 0))
                    .accessibilityAddTraits(store.selectedTask == task.id ? .isSelected : [])
                    .focused($focusedTask, equals: task.id).onMoveCommand(perform: move)
                    .accessibilityIdentifier("task-\(task.id)")
            }
        }.background(PanelStyle.panel).clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(PanelStyle.line))
    }

    private var empty: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray").font(.system(size: 28)).foregroundStyle(PanelStyle.muted).padding(.bottom, 4)
            Text(store.text(store.status == "loading" ? "loading" : store.state?.snapshot == nil ? "error" : store.taskSearch.isEmpty ? "empty" : "no_results"))
                .font(PanelStyle.sans(17, medium: true))
            if store.state?.snapshot != nil {
                Text(store.text("empty_hint")).font(PanelStyle.body).foregroundStyle(PanelStyle.muted)
            }
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 200).padding(16)
    }

    private func move(_ direction: MoveCommandDirection) {
        guard direction == .up || direction == .down, !store.tasks.isEmpty else { return }
        let current = store.tasks.firstIndex { $0.id == focusedTask } ?? 0
        let next = min(store.tasks.count - 1, max(0, current + (direction == .down ? 1 : -1)))
        focusedTask = store.tasks[next].id
        store.selectedTask = focusedTask
    }

    private var warning: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle").padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                Text(store.text(store.disconnected ? "service_error" : store.state?.errorKind ?? "unavailable"))
                if let updated = store.state?.lastSuccess {
                    Text(store.text("updated") + ": " + Date(timeIntervalSince1970: Double(updated) / 1000).formatted(.dateTime.hour().minute().second().locale(Locale(identifier: store.preferences.language))))
                }
            }
        }.font(PanelStyle.small).foregroundStyle(PanelStyle.warning).padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PanelStyle.warningBackground, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(PanelStyle.line))
    }

    private func summary(_ title: String, _ value: Int?, capacity: Int? = nil) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(PanelStyle.small).foregroundStyle(PanelStyle.muted)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value.map(String.init) ?? "—").font(PanelStyle.sans(26)).monospacedDigit()
                if let capacity {
                    Text("/ \(capacity)").font(PanelStyle.sans(18)).foregroundStyle(PanelStyle.muted)
                    Text(store.text("slots")).font(PanelStyle.small).foregroundStyle(PanelStyle.muted)
                }
            }
        }.padding(.horizontal, 16).padding(.vertical, 14).frame(maxWidth: .infinity, alignment: .leading)
            .background(PanelStyle.panel, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(PanelStyle.line))
    }
}
