import AppKit
import CoreText
import SwiftUI

enum PanelStyle {
    static func registerFonts() {
        for name in ["ibm-plex-sans", "ibm-plex-mono"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }

    // Same semantic palettes and type scale as apps/desktop/ui/panel.css.
    static let background = color(light: 0xfafbfc, dark: 0x1b1d20)
    static let sidebar = color(light: 0xeff1f3, dark: 0x15171a)
    static let panel = color(light: 0xffffff, dark: 0x23262a)
    static let raised = color(light: 0xe8ecf0, dark: 0x2c3035)
    static let line = color(light: 0xd4dae0, dark: 0x383d43)
    static let text = color(light: 0x252b32, dark: 0xeef0f2)
    static let muted = color(light: 0x5e6b79, dark: 0xa9afb7)
    static let accent = color(light: 0x486987, dark: 0xadbed0)
    static let selected = color(light: 0xe2ebf3, dark: 0x2c3743)
    static let good = color(light: 0x346b57, dark: 0xa8c3b6)
    static let goodBackground = color(light: 0xe6efe9, dark: 0x293930)
    static let warning = color(light: 0x8b601c, dark: 0xd3b57e)
    static let warningBackground = color(light: 0xf5ecda, dark: 0x3a3326)

    static let body = sans(14)
    static let small = sans(12)
    static let heading = sans(15, medium: true)
    static let mono = Font.custom("IBMPlexMono-Regular", size: 12)
    static let metadata = Font.custom("IBMPlexMono-Regular", size: 11)
    static var divider: some View { Rectangle().fill(line).frame(height: 1) }

    static func sans(_ size: CGFloat, medium: Bool = false) -> Font {
        .custom(medium ? "IBMPlexSans-Medium" : "IBMPlexSans-Regular", size: size)
    }

    private static func color(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: Double((rgb >> 16) & 255) / 255,
                           green: Double((rgb >> 8) & 255) / 255,
                           blue: Double(rgb & 255) / 255, alpha: 1)
        })
    }

    static func appearance(_ theme: String) -> NSAppearance? {
        theme == "dark" ? NSAppearance(named: .darkAqua) : theme == "light" ? NSAppearance(named: .aqua) : nil
    }
}

