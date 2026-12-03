// Renders the Tessera app icon (comic style) → Resources/AppIcon.icns + Android launcher mipmaps
// Run: swift Scripts/make-icon.swift && iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
import SwiftUI
import AppKit

func c(_ h: UInt32) -> Color {
    Color(.sRGB, red: Double((h >> 16) & 0xFF) / 255, green: Double((h >> 8) & 0xFF) / 255, blue: Double(h & 0xFF) / 255)
}
let ink = c(0x121114), yellow = c(0xFFD23F), pink = c(0xF0457A), rays = c(0xF46A95)

struct Keyhole: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let d = r.width * 0.62
        p.addEllipse(in: CGRect(x: r.midX - d / 2, y: r.minY, width: d, height: d))
        let top = r.minY + d * 0.7
        p.move(to: CGPoint(x: r.midX - d * 0.22, y: top))
        p.addLine(to: CGPoint(x: r.midX + d * 0.22, y: top))
        p.addLine(to: CGPoint(x: r.midX + d * 0.4, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX - d * 0.4, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// Pink comic sunburst, rays fanning from just left of centre.
struct Burst: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(pink))
            let o = CGPoint(x: size.width * 0.42, y: size.height * 0.55), r = size.width * 1.5
            for i in stride(from: 0, to: 32, by: 2) {
                let a0 = Double(i) * .pi / 16, a1 = Double(i + 1) * .pi / 16
                var p = Path()
                p.move(to: o)
                p.addLine(to: CGPoint(x: o.x + r * cos(a0), y: o.y + r * sin(a0)))
                p.addLine(to: CGPoint(x: o.x + r * cos(a1), y: o.y + r * sin(a1)))
                p.closeSubpath()
                ctx.fill(p, with: .color(rays))
            }
        }
    }
}

/// The mark: a yellow tile (a tessera), ink-outlined with a hard shadow, tilted, with an ink keyhole.
struct Mark: View {
    var plain = false
    var body: some View {
        let tile = RoundedRectangle(cornerRadius: 46, style: .continuous)
        ZStack {
            if !plain { tile.fill(ink).offset(x: 30, y: 30) }
            tile.fill(plain ? .white : yellow)
            if !plain { tile.strokeBorder(ink, lineWidth: 26) }
            Keyhole().fill(plain ? .black : ink).frame(width: 170, height: 250)
        }
        .frame(width: 430, height: 430)
        .rotationEffect(.degrees(-8))
    }
}

/// macOS plate: sunburst inside a thick ink frame.
struct Icon: View {
    var body: some View {
        let plate = RoundedRectangle(cornerRadius: 186, style: .continuous)
        ZStack { Burst(); Mark().offset(x: -10, y: -10) }
            .frame(width: 824, height: 824)
            .clipShape(plate)
            .overlay(plate.strokeBorder(ink, lineWidth: 30))
            .shadow(color: .black.opacity(0.3), radius: 20, y: 12)
            .frame(width: 1024, height: 1024)
    }
}

@MainActor func png(_ v: some View, _ px: CGFloat, _ url: URL) throws {
    let r = ImageRenderer(content: v.frame(width: 1024, height: 1024)); r.scale = px / 1024
    try NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: url)
}

@MainActor func render() throws {
    let out = URL(fileURLWithPath: "Resources")
    let set = out.appendingPathComponent("AppIcon.iconset")
    try? FileManager.default.removeItem(at: set)
    try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
    for size in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            try png(Icon(), CGFloat(size * scale), set.appendingPathComponent(scale == 1 ? "icon_\(size)x\(size).png" : "icon_\(size)x\(size)@2x.png"))
        }
    }
    try png(Icon(), 1024, out.appendingPathComponent("AppIcon.png"))

    // Android adaptive icon (432 px = 108 dp at xxxhdpi): full-bleed sunburst foreground with the mark in the 66% safe zone,
    // a plain silhouette for themed (monochrome) icons, and a legacy square.
    let res = URL(fileURLWithPath: "android/app/src/main/res/mipmap-xxxhdpi")
    try FileManager.default.createDirectory(at: res, withIntermediateDirectories: true)
    try png(ZStack { Burst(); Mark().scaleEffect(1.05) }, 432, res.appendingPathComponent("ic_launcher_foreground.png"))
    try png(Mark(plain: true).scaleEffect(1.05), 432, res.appendingPathComponent("ic_launcher_monochrome.png"))
    try png(ZStack { Burst(); Mark().scaleEffect(1.25) }, 192, res.appendingPathComponent("ic_launcher.png"))
}

MainActor.assumeIsolated { try! render() }
