// Renders the Tessera app icon → Resources/AppIcon.icns
// Run: swift Scripts/make-icon.swift
import SwiftUI
import AppKit

func c(_ h: UInt32) -> Color {
    Color(.sRGB, red: Double((h >> 16) & 0xFF) / 255, green: Double((h >> 8) & 0xFF) / 255, blue: Double(h & 0xFF) / 255)
}

struct Keyhole: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let d = r.width * 0.42
        p.addEllipse(in: CGRect(x: r.midX - d / 2, y: r.minY + r.height * 0.12, width: d, height: d))
        let top = r.minY + r.height * 0.12 + d * 0.75
        p.move(to: CGPoint(x: r.midX - d * 0.2, y: top))
        p.addLine(to: CGPoint(x: r.midX + d * 0.2, y: top))
        p.addLine(to: CGPoint(x: r.midX + d * 0.34, y: r.maxY - r.height * 0.12))
        p.addLine(to: CGPoint(x: r.midX - d * 0.34, y: r.maxY - r.height * 0.12))
        p.closeSubpath()
        return p
    }
}

/// The mark: a single gradient tile (a tessera) on its point, with a white keyhole.
struct Mark: View {
    var body: some View {
        let tile = RoundedRectangle(cornerRadius: 92, style: .continuous)
        ZStack {
            tile.fill(LinearGradient(colors: [c(0xB28CFF), c(0x6A5BFF), c(0x3FC8FF)], startPoint: .topLeading, endPoint: .bottomTrailing))
            tile.fill(LinearGradient(colors: [.white.opacity(0.28), .clear], startPoint: .topLeading, endPoint: .center))
            Keyhole().fill(.white).frame(width: 210, height: 290).rotationEffect(.degrees(-45))
        }
        .frame(width: 420, height: 420)
        .rotationEffect(.degrees(45))
        .shadow(color: c(0x6A5BFF).opacity(0.3), radius: 28, y: 18)
    }
}

/// One bold mark on white, like the VS Code or MongoDB icons. Nothing else.
struct Icon: View {
    var body: some View {
        let plate = RoundedRectangle(cornerRadius: 186, style: .continuous)
        ZStack {
            plate.fill(LinearGradient(colors: [c(0xFFFFFF), c(0xEEEFF5)], startPoint: .top, endPoint: .bottom))
            Mark()
        }
        .frame(width: 824, height: 824)
        .clipShape(plate)
        .overlay(plate.strokeBorder(.black.opacity(0.06), lineWidth: 3))
        .shadow(color: .black.opacity(0.35), radius: 24, y: 14)
        .frame(width: 1024, height: 1024)
    }
}

/// Android adaptive-icon foreground: the mark alone on transparent, inside the 66% safe zone.
struct AndroidForeground: View {
    var body: some View { Mark().scaleEffect(1.0).frame(width: 1024, height: 1024) }
}

@MainActor func render() throws {
    let out = URL(fileURLWithPath: "Resources")
    let set = out.appendingPathComponent("AppIcon.iconset")
    try? FileManager.default.removeItem(at: set)
    try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
    for size in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let px = size * scale
            let r = ImageRenderer(content: Icon())
            r.scale = CGFloat(px) / 1024
            let rep = NSBitmapImageRep(cgImage: r.cgImage!)
            let name = scale == 1 ? "icon_\(size)x\(size).png" : "icon_\(size)x\(size)@2x.png"
            try rep.representation(using: .png, properties: [:])!.write(to: set.appendingPathComponent(name))
        }
    }
    let r = ImageRenderer(content: Icon()); r.scale = 1
    try NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent("AppIcon.png"))

    // Android: adaptive foreground (432 px = 108 dp at xxxhdpi) + legacy square icon
    let res = URL(fileURLWithPath: "android/app/src/main/res")
    let fg = ImageRenderer(content: AndroidForeground()); fg.scale = 432.0 / 1024
    try FileManager.default.createDirectory(at: res.appendingPathComponent("mipmap-xxxhdpi"), withIntermediateDirectories: true)
    try NSBitmapImageRep(cgImage: fg.cgImage!).representation(using: .png, properties: [:])!
        .write(to: res.appendingPathComponent("mipmap-xxxhdpi/ic_launcher_foreground.png"))
    let legacy = ImageRenderer(content: ZStack { Color.white; Mark().scaleEffect(1.15) }.frame(width: 1024, height: 1024)); legacy.scale = 192.0 / 1024
    try NSBitmapImageRep(cgImage: legacy.cgImage!).representation(using: .png, properties: [:])!
        .write(to: res.appendingPathComponent("mipmap-xxxhdpi/ic_launcher.png"))
}

MainActor.assumeIsolated { try! render() }
