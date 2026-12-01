import AppKit
import SwiftUI

/// Reserve the same gutter with and without overflow, independently of input devices.
struct PanelScrollView<Content: View>: NSViewRepresentable {
    @ViewBuilder let content: () -> Content

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.verticalScroller = PanelScroller()
        scroll.scrollerStyle = .legacy
        scroll.autohidesScrollers = false
        let document = NSHostingView(rootView: content())
        document.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = document
        document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor).isActive = true
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let document = scroll.documentView as? NSHostingView<Content> else { return }
        document.rootView = content()
    }
}
