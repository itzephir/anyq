import SwiftUI

struct TaskDetails: View {
    @ObservedObject var store: PanelStore
    let task: QueueTask

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            Text(store.text("details")).font(.headline)
            Text(task.name).font(PanelStyle.mono).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            Text(store.text("membership") + ": " + task.topics.joined(separator: ", "))
                .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            Text(store.text("order") + ": \(task.sequence)")
            Text(store.text("autostart") + ": " + store.text(task.autostartDefault ? "yes" : "no"))
            Text(store.text("stopped") + ": " + store.text(task.stopped ? "yes" : "no"))
        }.font(.caption).accessibilityIdentifier("task-details")
    }
}
