import SwiftUI

struct QueueView: View {
    @ObservedObject var store: PanelStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Text(store.selectedTopic ?? store.text("all_topics")).font(.custom("IBMPlexSans-Medium", size: 24))
                    .lineLimit(1).textSelection(.enabled)
                HStack(spacing: 24) {
                    summary(store.text("running"), store.topic?.running ?? store.state?.snapshot?.running)
                    summary(store.text("queued"), store.topic?.queued ?? store.state?.snapshot?.queued)
                    if let topic = store.topic {
                        summary(store.text("capacity"), topic.capacity)
                    }
                    Spacer()
                }
                if store.status == "stale" || store.status == "error" {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(store.text(store.status), systemImage: "exclamationmark.triangle").font(.headline)
                        Text(store.text(store.disconnected ? "service_error" : store.state?.errorKind ?? "unavailable"))
                        if let updated = store.state?.lastSuccess {
                            Text(store.text("updated") + ": " + Date(timeIntervalSince1970: Double(updated) / 1000).formatted(.dateTime.hour().minute().second().locale(Locale(identifier: store.preferences.language))))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
                }
                TextField(store.text("search_tasks"), text: $store.taskSearch)
                    .textFieldStyle(.roundedBorder).accessibilityIdentifier("task-search")
            }.padding(20)
            Divider()
            if store.tasks.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "tray").font(.system(size: 28)).foregroundStyle(.secondary)
                    Text(store.text(store.status == "loading" ? "loading" : store.state?.snapshot == nil ? "error" : store.taskSearch.isEmpty ? "empty" : "no_results")).font(.headline)
                    if store.state?.snapshot != nil {
                        Text(store.text("empty_hint")).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(24)
            } else {
                List(selection: $store.selectedTask) {
                    ForEach(store.tasks) { task in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(task.name).lineLimit(1).font(.custom("IBMPlexSans-Medium", size: 14))
                                Spacer()
                                Label(store.text(task.state), systemImage: task.state == "running" ? "circle.inset.filled" : "clock")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Text(task.topics.joined(separator: " · ")).font(PanelStyle.mono).foregroundStyle(.secondary)
                                .lineLimit(1)
                            if store.selectedTask == task.id {
                                TaskDetails(store: store, task: task)
                            }
                        }.padding(.vertical, 8).tag(task.id)
                            .accessibilityIdentifier("task-\(task.id)")
                    }
                }.listStyle(.inset).accessibilityIdentifier("task-list")
            }
            Text(store.text("ownership")).font(.caption).foregroundStyle(.secondary).padding(16)
        }
    }

    private func summary(_ title: String, _ value: Int?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value.map(String.init) ?? "—").font(.custom("IBMPlexSans-Medium", size: 24)).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }
}

