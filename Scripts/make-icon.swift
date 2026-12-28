// Draws the Tessera app icon → Mac (.icns set, .png), Android launcher images, Windows (.ico, .png)
// Run: swift Scripts/make-icon.swift && iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
import SwiftUI
import AppKit

func c(_ h: UInt32) -> Color {
    Color(.sRGB, red: Double((h >> 16) & 0xFF) / 255, green: Double((h >> 8) & 0xFF) / 255, blue: Double(h & 0xFF) / 255)
}
// blue and lime are the app's own (Design.swift); the plate runs from a little lighter to a little darker blue
let ink = c(0x121212), lime = c(0xD4F33C), blue = LinearGradient(colors: [c(0x3D74FF), c(0x1450F0)], startPoint: .top, endPoint: .bottom)

/// Home's vault card, 500 × 500, with the corner cut out for the round button.
struct VaultCard: Shape {
    func path(in r: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x, y: r.minY + y) }
        var s = Path()
        s.move(to: p(96, 0))
        s.addLine(to: p(250, 0)); s.addQuadCurve(to: p(310, 60), control: p(310, 0))
        s.addLine(to: p(310, 118)); s.addQuadCurve(to: p(382, 190), control: p(310, 190))
        s.addLine(to: p(440, 190)); s.addQuadCurve(to: p(500, 250), control: p(500, 190))
        s.addLine(to: p(500, 404)); s.addQuadCurve(to: p(404, 500), control: p(500, 500))
        s.addLine(to: p(96, 500)); s.addQuadCurve(to: p(0, 404), control: p(0, 500))
        s.addLine(to: p(0, 96)); s.addQuadCurve(to: p(96, 0), control: p(0, 0))
        return s
    }
}

struct Keyhole: Shape {   // 116 × 224
    func path(in r: CGRect) -> Path {
        var foot = Path()
        foot.move(to: CGPoint(x: r.midX - 27, y: r.minY + 93))
        foot.addLine(to: CGPoint(x: r.midX + 27, y: r.minY + 93))
        foot.addLine(to: CGPoint(x: r.midX + 47, y: r.maxY - 6))
        foot.addLine(to: CGPoint(x: r.midX - 47, y: r.maxY - 6))
        foot.closeSubpath()
        return foot.union(foot.strokedPath(StrokeStyle(lineWidth: 11, lineJoin: .round)))
            .union(Path(ellipseIn: CGRect(x: r.minX, y: r.minY, width: 116, height: 116)))
    }
}

/// The mark: the vault card, its lime button and a keyhole. `plain` is one colour with the keyhole cut through,
/// because Android's themed icons only look at what is see-through.
struct Mark: View {
    var plain = false
    var body: some View {
        ZStack(alignment: .topLeading) {
            VaultCard().fill(.white)
            Circle().fill(plain ? .white : lime).frame(width: 164, height: 164).offset(x: 338, y: -2)
            Keyhole().fill(ink).frame(width: 116, height: 224).offset(x: 142, y: 192).blendMode(plain ? .destinationOut : .normal)
        }
        .frame(width: 500, height: 500)
        .compositingGroup()
    }
}

/// macOS and Windows: the mark on a blue plate.
struct Icon: View {
    var body: some View {
        ZStack { blue; Mark() }
            .frame(width: 824, height: 824)
            .clipShape(RoundedRectangle(cornerRadius: 186, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: 18, y: 10)
            .frame(width: 1024, height: 1024)
    }
}

@MainActor func data(_ v: some View, _ px: CGFloat) -> Data {
    let r = ImageRenderer(content: v.frame(width: 1024, height: 1024)); r.scale = px / 1024
    return NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!
}
@MainActor func png(_ v: some View, _ px: CGFloat, _ url: URL) throws { try data(v, px).write(to: url) }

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

    // Android adaptive icon (432 px = 108 dp at xxxhdpi): full-bleed blue with the mark in the 66% safe zone,
    // a one-colour version for themed icons, and a legacy square.
    let res = URL(fileURLWithPath: "android/app/src/main/res/mipmap-xxxhdpi")
    try png(ZStack { blue; Mark().scaleEffect(0.86) }, 432, res.appendingPathComponent("ic_launcher_foreground.png"))
    try png(Mark(plain: true).scaleEffect(0.86), 432, res.appendingPathComponent("ic_launcher_monochrome.png"))
    try png(ZStack { blue; Mark().scaleEffect(1.2) }, 192, res.appendingPathComponent("ic_launcher.png"))

    // Windows: the window's .png, and an .ico holding the same 256 px picture (22-byte header, then the PNG)
    let win = data(Icon(), 256)
    try win.write(to: URL(fileURLWithPath: "windows/src/main/resources/icon.png"))
    var ico = Data([0, 0, 1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 32, 0])
    withUnsafeBytes(of: UInt32(win.count).littleEndian) { ico.append(contentsOf: $0) }
    withUnsafeBytes(of: UInt32(22).littleEndian) { ico.append(contentsOf: $0) }
    try (ico + win).write(to: URL(fileURLWithPath: "windows/icon.ico"))
}

MainActor.assumeIsolated { try! render() }
