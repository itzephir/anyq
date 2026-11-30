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

    static let body = Font.custom("IBMPlexSans-Regular", size: 14)
    static let mono = Font.custom("IBMPlexMono-Regular", size: 12)
    static let accent = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.678, green: 0.745, blue: 0.816, alpha: 1)
            : NSColor(srgbRed: 0.282, green: 0.412, blue: 0.529, alpha: 1)
    })

    static func appearance(_ theme: String) -> NSAppearance? {
        theme == "dark" ? NSAppearance(named: .darkAqua) : theme == "light" ? NSAppearance(named: .aqua) : nil
    }
}

