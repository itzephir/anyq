import AppKit
import CoreText
import SwiftUI

struct BrandMark: View {
    @Environment(\.colorScheme) private var scheme
    var size: CGFloat = 28

    var body: some View {
        if let path = Bundle.main.url(forResource: scheme == .dark ? "anyq-dark" : "anyq-light", withExtension: "svg"),
           let image = NSImage(contentsOf: path) {
            Image(nsImage: image).resizable().frame(width: size, height: size).accessibilityLabel("anyq")
        }
    }
}

