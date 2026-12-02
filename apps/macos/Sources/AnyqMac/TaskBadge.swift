import SwiftUI

struct TaskBadge: View {
    let title: String
    let running: Bool

    var body: some View {
        HStack(spacing: 5) {
            if running { Circle().frame(width: 5, height: 5) }
            Text(title)
        }
        .font(PanelStyle.small)
        .foregroundStyle(running ? PanelStyle.good : PanelStyle.muted)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(running ? PanelStyle.goodBackground : PanelStyle.sidebar, in: RoundedRectangle(cornerRadius: 6))
        .fixedSize()
    }
}
