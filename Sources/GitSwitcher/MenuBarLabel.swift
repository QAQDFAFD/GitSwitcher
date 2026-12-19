import AppKit
import SwiftUI

/// 把图标和文字画成一张模板图片再交给菜单栏。
/// 直接用 Label 时，菜单栏会把图标和文字分开排版，两者在垂直方向上对不齐。
@MainActor
struct MenuBarLabel: View {
    private struct CacheKey: Equatable {
        let title: String
        let icon: String
        let scale: CGFloat
    }

    private static var cached: (key: CacheKey, image: NSImage)?

    let title: String
    let icon: String

    var body: some View {
        Image(nsImage: rendered)
            .accessibilityLabel(title)
    }

    private var rendered: NSImage {
        let scale = NSScreen.screens.map(\.backingScaleFactor).max() ?? 2
        let key = CacheKey(title: title, icon: icon, scale: scale)
        if let cached = Self.cached, cached.key == key {
            return cached.image
        }

        let content = HStack(spacing: 4) {
            Image(systemName: icon)
            Text(title)
        }
        .font(Font(NSFont.menuBarFont(ofSize: 0) as CTFont))
        .foregroundStyle(.black)

        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        let image = renderer.nsImage ?? NSImage()
        image.isTemplate = true
        Self.cached = (key, image)
        return image
    }
}
