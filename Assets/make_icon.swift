// 图案全部用自定义形状绘制。SF Symbols 的许可不允许用在应用图标里，所以这里不用。
import AppKit
import SwiftUI

struct AppIcon: View {
    private let warm = LinearGradient(
        colors: [Color(red: 1.00, green: 0.58, blue: 0.26), Color(red: 0.93, green: 0.25, blue: 0.35)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    var body: some View {
        ZStack {
            // 按 Apple 模板：主体 824 × 824，四周留 100 的边距给阴影
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(warm)
                .overlay(
                    RoundedRectangle(cornerRadius: 185, style: .continuous)
                        .fill(LinearGradient(colors: [.white.opacity(0.22), .clear], startPoint: .top, endPoint: .center))
                )
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.28), radius: 14, y: 12)

            Capsule()
                .fill(.black.opacity(0.16))
                .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 8))
                .frame(width: 620, height: 304)

            BranchGlyph()
                .stroke(.white, style: StrokeStyle(lineWidth: 22, lineCap: .round, lineJoin: .round))
                .frame(width: 1024, height: 1024)
            ForEach(Array(BranchGlyph.nodes.enumerated()), id: \.offset) { _, point in
                Circle()
                    .fill(.white)
                    .frame(width: 64, height: 64)
                    .position(point)
            }

            ZStack {
                Circle().fill(.white)
                Avatar().fill(warm)
            }
            .frame(width: 256, height: 256)
            .clipShape(Circle())
            .shadow(color: .black.opacity(0.3), radius: 16, y: 8)
            .position(x: 664, y: 512)
        }
        .frame(width: 1024, height: 1024)
    }
}

struct BranchGlyph: Shape {
    static let nodes = [CGPoint(x: 340, y: 612), CGPoint(x: 340, y: 412), CGPoint(x: 452, y: 448)]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: Self.nodes[0])
        path.addLine(to: Self.nodes[1])
        path.move(to: CGPoint(x: 340, y: 572))
        path.addCurve(to: Self.nodes[2], control1: CGPoint(x: 340, y: 500), control2: CGPoint(x: 452, y: 530))
        return path
    }
}

struct Avatar: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 256
        let sy = rect.height / 256
        var path = Path()
        path.addEllipse(in: CGRect(x: rect.minX + 78 * sx, y: rect.minY + 52 * sy, width: 100 * sx, height: 100 * sy))
        path.addEllipse(in: CGRect(x: rect.minX + 36 * sx, y: rect.minY + 168 * sy, width: 184 * sx, height: 150 * sy))
        return path
    }
}

@MainActor
func renderPNG(pixels: Int) -> Data {
    let renderer = ImageRenderer(content: AppIcon())
    renderer.scale = CGFloat(pixels) / 1024
    guard let cgImage = renderer.cgImage else { fatalError("渲染失败：\(pixels)px") }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    guard let data = rep.representation(using: .png, properties: [:]) else { fatalError("编码 PNG 失败") }
    return data
}

func generateIcons() throws {
    let assets = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
    try? FileManager.default.removeItem(at: iconset)
    try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: iconset) }

    try MainActor.assumeIsolated {
        var rendered: [Int: Data] = [:]
        @MainActor func png(pixels: Int) -> Data {
            if let cached = rendered[pixels] { return cached }
            let data = renderPNG(pixels: pixels)
            rendered[pixels] = data
            return data
        }

        try png(pixels: 1024).write(to: assets.appendingPathComponent("AppIcon.png"))
        for size in [16, 32, 128, 256, 512] {
            try png(pixels: size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
            try png(pixels: size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
        }
    }

    let iconutil = Process()
    iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    iconutil.arguments = ["-c", "icns", iconset.path, "-o", assets.appendingPathComponent("AppIcon.icns").path]
    try iconutil.run()
    iconutil.waitUntilExit()
    guard iconutil.terminationStatus == 0 else { fatalError("iconutil 失败") }
    print("✅ 已生成 \(assets.path)/AppIcon.png 和 AppIcon.icns")
}

try generateIcons()
