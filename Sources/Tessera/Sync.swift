import Foundation
import CryptoKit
import CommonCrypto
import CoreImage
import CoreImage.CIFilterBuiltins
import AppKit

// MARK: - Sync to phone: the whole vault, encrypted, shown as a loop of QR codes
//
// Format (the Android app implements the same):
//   json   = Vault as JSON, dates in milliseconds since 1970
//   packed = raw DEFLATE(json)
//   key    = PBKDF2-HMAC-SHA256(code, salt, 200_000 rounds, 32 bytes)
//   blob   = salt(16) ‖ nonce(12) ‖ AES-GCM ciphertext ‖ tag(16)
//   frame  = "TSR1:<session>:<index>:<count>:<base64 slice of blob>"
// The 8-character code is shown on the Mac and typed on the phone; it is never inside a QR,
// so a photo of the screen alone cannot open the vault.

enum Sync {
    static let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")   // no 0/O, 1/I
    static let rounds: UInt32 = 200_000
    static let slice = 450                                           // blob bytes per QR

    enum Failure: Error { case badFrames, wrongCode, corrupt }

    static func newCode() -> String { String((0..<8).map { _ in alphabet.randomElement()! }) }

    static func normalize(_ code: String) -> String { code.uppercased().filter { alphabet.contains($0) } }

    static func key(code: String, salt: Data) -> SymmetricKey {
        let pass = Array(normalize(code).utf8).map { Int8(bitPattern: $0) }
        var out = [UInt8](repeating: 0, count: 32)
        salt.withUnsafeBytes { s in
            _ = CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), pass, pass.count,
                                     s.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds, &out, out.count)
        }
        return SymmetricKey(data: out)
    }

    static func frames(for vault: Vault, code: String) throws -> [String] {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .millisecondsSince1970
        let json = try enc.encode(vault)
        guard let packed = try? (json as NSData).compressed(using: .zlib) as Data else { throw Failure.corrupt }
        var salt = Data(count: 16)
        _ = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        let blob = salt + (try AES.GCM.seal(packed, using: key(code: code, salt: salt)).combined ?? Data())
        let session = String(format: "%08x", UInt32.random(in: .min ... .max))
        let parts = stride(from: 0, to: blob.count, by: slice).map { blob[$0 ..< min($0 + slice, blob.count)] }
        return parts.enumerated().map { "TSR1:\(session):\($0.offset):\(parts.count):\(Data($0.element).base64EncodedString())" }
    }

    /// Reassembles and opens frames (used by the self-test; the phone does the same).
    static func vault(from frames: [String], code: String) throws -> Vault {
        var parts: [Int: Data] = [:]
        var count = 0
        for f in frames {
            let p = f.split(separator: ":", maxSplits: 4).map(String.init)
            guard p.count == 5, p[0] == "TSR1", let i = Int(p[2]), let n = Int(p[3]), let d = Data(base64Encoded: p[4]) else { throw Failure.badFrames }
            parts[i] = d; count = n
        }
        guard count > 0, parts.count == count else { throw Failure.badFrames }
        let blob = (0..<count).reduce(Data()) { $0 + parts[$1]! }
        guard blob.count > 16 + 28 else { throw Failure.corrupt }
        let salt = blob.prefix(16)
        guard let packed = try? AES.GCM.open(AES.GCM.SealedBox(combined: blob.dropFirst(16)), using: key(code: code, salt: Data(salt)))
        else { throw Failure.wrongCode }
        guard let json = try? (packed as NSData).decompressed(using: .zlib) as Data else { throw Failure.corrupt }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .millisecondsSince1970
        return try dec.decode(Vault.self, from: json)
    }

    static func qr(_ text: String) -> NSImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        f.correctionLevel = "L"
        guard let img = f.outputImage,
              let cg = CIContext().createCGImage(img, from: img.extent) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: img.extent.width, height: img.extent.height))
    }

    /// Writes a fixed sample vault's frames and code, for the Android unit test to decode.
    static func writeVector(to path: String) {
        var v = Vault()
        v.notes = [Note(title: "Groceries", body: "Milk, eggs ✓\nBread", updated: Date(timeIntervalSince1970: 1_700_000_000))]
        v.cards = [Card(nickname: "Travel", holder: "SAMPLE USER", number: "4242 4242 4242 4242", expiry: "12/29", cvv: "123", style: 2)]
        v.logins = [Login(site: "github.com", username: "me@example.com", password: "Tr0ub4dor&3", updated: Date(timeIntervalSince1970: 1_700_000_500))]
        v.otps = [OTPAccount(issuer: "GitHub", account: "me@example.com", secret: "JBSWY3DPEHPK3PXP")]
        let code = "K7QFM2XR"
        let frames = try! Sync.frames(for: v, code: code)
        try! ([code] + frames).joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
        // First frame as a greyscale PGM (8 px per module, white quiet zone) so the phone's QR decoder is tested too.
        if let img = qr(frames[0]), let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            let rep = NSBitmapImageRep(cgImage: cg)
            let n = rep.pixelsWide, scale = 8, quiet = 4, side = (n + quiet * 2) * scale
            var px = [UInt8](repeating: 255, count: side * side)
            for y in 0..<n { for x in 0..<n where (rep.colorAt(x: x, y: y)?.brightnessComponent ?? 1) < 0.5 {
                for dy in 0..<scale { for dx in 0..<scale { px[((y + quiet) * scale + dy) * side + (x + quiet) * scale + dx] = 0 } }
            } }
            try? (Data("P5\n\(side) \(side)\n255\n".utf8) + Data(px)).write(to: URL(fileURLWithPath: path + ".pgm"))
        }
        print("wrote \(frames.count) frame(s) to \(path)")
    }
}

// MARK: - Sync sheet: a looping QR on paper-white, the one-time code beside it

import SwiftUI

struct SyncSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var code = Sync.newCode()
    @State private var images: [NSImage] = []
    @State private var failed = false

    var body: some View {
        HStack(spacing: 0) {
            // QR loop
            VStack(spacing: 14) {
                TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
                    let i = images.isEmpty ? 0 : Int(ctx.date.timeIntervalSinceReferenceDate * 4) % images.count
                    ZStack {
                        RoundedRectangle(cornerRadius: 28, style: .continuous).fill(.white)
                        if let img = images.indices.contains(i) ? images[i] : nil {
                            Image(nsImage: img).interpolation(.none).resizable().scaledToFit().padding(22)
                        } else if failed {
                            Label("Couldn't prepare the codes", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                        } else {
                            ProgressView()
                        }
                    }
                    .frame(width: 360, height: 360)
                    .shadow(color: .black.opacity(0.25), radius: 24, y: 12)
                    .overlay(alignment: .bottom) {
                        if images.count > 1 {
                            HStack(spacing: 4) {
                                ForEach(images.indices, id: \.self) { k in
                                    Capsule().fill(k == i ? Route.codes.tint : Color.black.opacity(0.15))
                                        .frame(width: k == i ? 14 : 5, height: 5)
                                }
                            }
                            .padding(.bottom, 8)
                        }
                    }
                }
                Text(images.count > 1 ? "\(images.count) codes on a loop — keep the phone pointed until it finishes"
                                      : "Point your phone's camera here")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            .frame(width: 420)
            .frame(maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sync to phone").font(.system(size: 26, weight: .bold))
                    Text("Copies all \(store.count(.home)) items to Tessera on Android. Nothing goes over a network.")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                }
                step(1, "On your phone, open Tessera › Sync › Scan.")
                step(2, "Point it at the code until every part is collected.")
                step(3, "Type this one-time code on the phone:")
                Text(code.prefix(4) + " " + code.suffix(4))
                    .font(.system(size: 40, weight: .bold, design: .monospaced)).tracking(4)
                    .textSelection(.enabled)
                    .padding(.horizontal, 22).padding(.vertical, 12)
                    .glassEffect(.regular.tint(Route.codes.tint.opacity(0.2)), in: .rect(cornerRadius: 18))
                Label("The QR alone can't be read without this code. A new code is made every time you open this.",
                      systemImage: "lock.shield.fill")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                HStack {
                    Button("New code", systemImage: "arrow.clockwise") { prepare(fresh: true) }.buttonStyle(.glass)
                    Spacer()
                    Button("Done") { dismiss() }.keyboardShortcut(.defaultAction).buttonStyle(.glassProminent)
                }
                .controlSize(.large)
            }
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .glassEffect(.regular, in: .rect(cornerRadius: 26))
            .padding(14)
        }
        .frame(width: 860, height: 500)
        .background(LivingBackground(route: .home))
        .onAppear { prepare(fresh: false) }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(n)").font(.system(size: 12, weight: .bold)).frame(width: 22, height: 22)
                .background(Route.codes.tint.opacity(0.3), in: .circle)
            Text(text).font(.system(size: 14))
        }
    }

    private func prepare(fresh: Bool) {
        if fresh { code = Sync.newCode() }
        let vault = store.vault, code = code
        images = []; failed = false
        DispatchQueue.global(qos: .userInitiated).async {   // PBKDF2 takes a moment
            let imgs = (try? Sync.frames(for: vault, code: code))?.compactMap(Sync.qr) ?? []
            DispatchQueue.main.async { images = imgs; failed = imgs.isEmpty }
        }
    }
}
