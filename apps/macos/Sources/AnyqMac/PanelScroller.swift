import AppKit

/// Native scrolling and accessibility, with the panel's fixed ten-point gutter.
/// A non-overlay scroller subclass prevents AppKit from switching layout metrics.
final class PanelScroller: NSScroller {
    override class func scrollerWidth(for controlSize: NSControl.ControlSize, scrollerStyle: NSScroller.Style) -> CGFloat { 10 }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard isEnabled, knobProportion < 1 else { return }
        let knob = rect(for: .knob)
        let thumb = NSRect(x: (bounds.width - 4) / 2, y: knob.minY + 2, width: 4, height: max(0, knob.height - 4))
        NSColor(PanelStyle.muted).setFill()
        NSBezierPath(roundedRect: thumb, xRadius: 2, yRadius: 2).fill()
    }
}
