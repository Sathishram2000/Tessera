import SwiftUI
import AppKit

// Bill Lense's line icons, plus the vault's own drawn the same way: 24 grid, 2 px round strokes.
// Keyed by the SF Symbol each one stands in for; a name without a drawing here falls back to that symbol.

struct Glyph: View {
    let name: String
    var size: CGFloat
    init(_ name: String, size: CGFloat) { self.name = name; self.size = size }

    var body: some View {
        if let image = Self.image(name, size) {
            Image(nsImage: image).renderingMode(.template)
        } else {
            Image(systemName: name).font(.system(size: size * 0.8, weight: .semibold)).frame(width: size, height: size)
        }
    }

    private static var cache: [String: NSImage] = [:]
    static func image(_ name: String, _ size: CGFloat) -> NSImage? {
        let key = "\(name)-\(size)"
        if let hit = cache[key] { return hit }
        guard let body = art[name] else { return nil }
        let svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"#000\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\(body)</svg>"
        guard let image = NSImage(data: Data(svg.utf8)) else { return nil }
        image.size = NSSize(width: size, height: size)
        image.isTemplate = true
        cache[key] = image
        return image
    }

    private static let art: [String: String] = {
        let copy = #"<rect x="9" y="9" width="11" height="11" rx="3"/><path d="M15 5.5A2.5 2.5 0 0 0 12.5 4h-6A2.5 2.5 0 0 0 4 6.5v6A2.5 2.5 0 0 0 5.5 15"/>"#
        let key = #"<circle cx="8" cy="15.5" r="4.5"/><path d="M11.2 12.3 20 3.5M16 7.5l3 3M13.5 10l2 2"/>"#
        let eye = #"<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>"#
        let pin = #"<path d="M9 4h6l-1 6 3.5 3.5h-11L10 10z"/><path d="M12 13.5V21"/>"#
        let x = #"<path d="M6 6l12 12M18 6 6 18" stroke-width="2.4"/>"#
        return [
            "circle.grid.cross.fill": ##"<g fill="#000" stroke="none"><circle cx="12" cy="5" r="2.6"/><circle cx="5" cy="12" r="2.6"/><circle cx="19" cy="12" r="2.6"/><circle cx="12" cy="19" r="2.6"/></g>"##,
            "magnifyingglass": #"<circle cx="11" cy="11" r="7.5"/><path d="m20.5 20.5-4-4"/>"#,
            "chevron.left": #"<path d="m15 18-6-6 6-6"/>"#,
            "chevron.right": #"<path d="m9 6 6 6-6 6"/>"#,
            "chevron.up.chevron.down": #"<path d="m8 9 4-4 4 4M8 15l4 4 4-4"/>"#,
            "xmark": x, "xmark.circle.fill": x,
            "plus": #"<path d="M12 5v14M5 12h14" stroke-width="2.6"/>"#,
            "checkmark": #"<path d="M5 12.5 9.5 17 19 7.5"/>"#, "checkmark.circle.fill": #"<path d="M5 12.5 9.5 17 19 7.5"/>"#,
            "arrow.up.right": #"<path d="M7 17 17 7M8 7h9v9"/>"#,
            "arrow.right": #"<path d="M5 12h14M13 6l6 6-6 6"/>"#,
            "trash": #"<path d="M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3"/>"#,
            "eye": eye, "eye.slash": eye + #"<path d="M4 20 20 4"/>"#,
            "bell": #"<path d="M6 8a6 6 0 1 1 12 0c0 7 3 8 3 8H3s3-1 3-8"/><path d="M10.3 20a1.9 1.9 0 0 0 3.4 0"/>"#,
            "slider.horizontal.3": #"<circle cx="6" cy="8" r="2"/><path d="M12 8h8"/><circle cx="18" cy="16" r="2"/><path d="M4 16h8"/>"#,
            "sparkle": ##"<path fill="#000" stroke="none" d="M12 0c.6 6.6 5.4 11.4 12 12-6.6.6-11.4 5.4-12 12-.6-6.6-5.4-11.4-12-12C6.6 11.4 11.4 6.6 12 0z"/>"##,
            "note.text": #"<path d="M6 3h12a2 2 0 0 1 2 2v9l-6 7H6a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z"/><path d="M14 21v-5a2 2 0 0 1 2-2h4M8 8h8M8 12h4"/>"#,
            "creditcard": #"<rect x="2.5" y="5" width="19" height="14" rx="3"/><path d="M2.5 10h19M6.5 15h4"/>"#,
            "key": key, "key.fill": key,
            "lock.rotation": #"<rect x="4" y="4" width="16" height="16" rx="5"/><path d="M12 8v4l2.5 1.5"/>"#,
            "doc.on.doc": copy,
            "doc.on.clipboard": #"<rect x="5" y="4.5" width="14" height="16.5" rx="3"/><path d="M9 4.5V4a1.5 1.5 0 0 1 1.5-1.5h3A1.5 1.5 0 0 1 15 4v.5zM9 11h6M9 15h4"/>"#,
            "pencil": #"<path d="m4 20 1-4.5L16.5 4A2.1 2.1 0 0 1 20 7.5L8.5 19zM14 6.5l3.5 3.5"/>"#,
            "qrcode": #"<path d="M4 8V6a2 2 0 0 1 2-2h2M16 4h2a2 2 0 0 1 2 2v2M20 16v2a2 2 0 0 1-2 2h-2M8 20H6a2 2 0 0 1-2-2v-2"/><rect x="8.5" y="8.5" width="7" height="7" rx="1.5"/>"#,
            "arrow.triangle.2.circlepath": #"<path d="M4 11a8 8 0 0 1 14-4.5L20 9M20 4v5h-5M20 13a8 8 0 0 1-14 4.5L4 15M4 20v-5h5"/>"#,
            "lock.shield": #"<path d="m12 3 8 3v6c0 5-3.5 8-8 9.5C7.5 20 4 17 4 12V6z"/><path d="m8.5 12 2.5 2.5 4.5-5"/>"#,
            "touchid": #"<g stroke-width="1.6"><path d="M12 11v2.5c0 2.5-.6 4.7-1.8 6.8"/><path d="M8.5 18.5c.7-1.6 1-3.3 1-5V11a2.5 2.5 0 0 1 5 0v2.5c0 2.3-.4 4.5-1.2 6.5"/><path d="M5.5 16c.4-1.1.5-2 .5-3v-2a6 6 0 0 1 12 0v2.5c0 1.6-.2 3.1-.6 4.5"/><path d="M4 7a9.5 9.5 0 0 1 16.5.5"/></g>"#,
            "lock.open": #"<rect x="4.5" y="10.5" width="15" height="10.5" rx="3"/><path d="M8 10.5V7a4 4 0 0 1 7.7-1.5M12 15v2"/>"#,
            "pin": pin, "pin.fill": pin.replacingOccurrences(of: "<path d=\"M9", with: "<path fill=\"#000\" d=\"M9"), "pin.slash": pin + #"<path d="M4 4l16 16"/>"#,
            "square.grid.2x2": #"<rect x="4" y="4" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="2"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="2"/>"#,
            "square.stack.3d.up": #"<path d="m12 3 9 5-9 5-9-5zM3 12.5l9 5 9-5"/>"#,
            "command": #"<path d="M9 9h6v6H9zM9 9H6.5A2.5 2.5 0 1 1 9 6.5zM15 9V6.5A2.5 2.5 0 1 1 17.5 9zM15 15h2.5a2.5 2.5 0 1 1-2.5 2.5zM9 15v2.5A2.5 2.5 0 1 1 6.5 15z"/>"#,
            "arrow.down.doc": #"<path d="M12 4v11M7 10.5l5 5 5-5M5 20h14"/>"#,
            "power": #"<path d="M12 3v8M6.8 6.5a8 8 0 1 0 10.4 0"/>"#,
            "link": #"<path d="M10 14a4.5 4.5 0 0 0 6.5 0l3-3A4.6 4.6 0 0 0 13 4.5L11.5 6"/><path d="M14 10a4.5 4.5 0 0 0-6.5 0l-3 3A4.6 4.6 0 0 0 11 19.5l1.5-1.5"/>"#,
            "chevron.left.forwardslash.chevron.right": #"<path d="m7 8-4 4 4 4M17 8l4 4-4 4M14 5l-4 14"/>"#,
            "number": #"<path d="M9 4 7 20M17 4l-2 16M4 9h16.5M3.5 15H20"/>"#,
            "text.alignleft": #"<path d="M4 6h16M4 12h11M4 18h14"/>"#,
            "paintpalette": #"<path d="M12 3c4 4.4 6 7.5 6 10.5a6 6 0 0 1-12 0C6 10.5 8 7.4 12 3z"/>"#,
        ]
    }()
}
