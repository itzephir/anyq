import SwiftUI

struct TaskDetails: View {
    @ObservedObject var store: PanelStore
    let task: QueueTask

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(store.text("details")).font(PanelStyle.heading)
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 8) {
                    Text(store.displayName(task.name)).font(PanelStyle.mono).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    TaskBadge(title: store.text(task.state), running: task.state == "running")
                }
                Grid(alignment: .topLeading, horizontalSpacing: 20, verticalSpacing: 16) {
                    GridRow {
                        field(store.text("membership"), task.topics.map(store.displayName).joined(separator: " · "), mono: true)
                        field(store.text("order"), "#\(task.sequence)", mono: true)
                    }
                    GridRow {
                        field(store.text("autostart"), store.text(task.autostartDefault ? "yes" : "no"))
                        field(store.text("stopped"), store.text(task.stopped ? "yes" : "no"))
                    }
                }
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(PanelStyle.panel, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(PanelStyle.line))
        }.accessibilityIdentifier("task-details")
    }

    private func field(_ label: String, _ value: String, mono: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(PanelStyle.small).foregroundStyle(PanelStyle.muted)
            Text(value).font(mono ? PanelStyle.mono : PanelStyle.small).textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
