import Foundation
import CryptoKit
import CommonCrypto
import CoreImage
import CoreImage.CIFilterBuiltins
import AppKit
import Vision
import AVFoundation

// MARK: - Sync with the phone, either way: the sender shows its vault, encrypted, as a loop of QR codes;
// the receiver reads them with its camera and takes only what is new to it (Vault.merging)
//
// Format (the Android app implements the same):
//   json   = Vault as JSON, dates in milliseconds since 1970
//   packed = raw DEFLATE(json)
//   key    = PBKDF2-HMAC-SHA256(code, salt, 200_000 rounds, 32 bytes)
//   blob   = salt(16) ‖ nonce(12) ‖ AES-GCM ciphertext ‖ tag(16)
//   frame  = "TSR1:<session>:<index>:<count>:<base64 slice of blob>"
// The 8-character code is shown on the sender and typed on the receiver; it is never inside a QR.
// Both are on the sender's screen though, so nobody else should be filming it.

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

    /// Collects one session's frames in any order; a frame from another session starts over.
    struct Assembler {
        private(set) var total = 0
        private var session = ""
        private var parts: [Int: Data] = [:]
        var received: Int { parts.count }
        var complete: Bool { total > 0 && parts.count == total }
        var blob: Data { (0..<total).reduce(Data()) { $0 + (parts[$1] ?? Data()) } }

        /// False if the text isn't one of our frames.
        mutating func add(_ text: String) -> Bool {
            let p = text.split(separator: ":", maxSplits: 4).map(String.init)
            guard p.count == 5, p[0] == "TSR1", let i = Int(p[2]), let n = Int(p[3]), n > 0, (0..<n).contains(i), let d = Data(base64Encoded: p[4]) else { return false }
            if p[1] != session || n != total { session = p[1]; total = n; parts = [:] }
            parts[i] = d
            return true
        }
    }

    static func vault(from frames: [String], code: String) throws -> Vault {
        var a = Assembler()
        guard frames.allSatisfy({ a.add($0) }), a.complete else { throw Failure.badFrames }
        return try open(a.blob, code: code)
    }

    static func open(_ blob: Data, code: String) throws -> Vault {
        guard blob.count > 16 + 28 else { throw Failure.corrupt }
        let salt = blob.prefix(16)
        guard let packed = try? AES.GCM.open(AES.GCM.SealedBox(combined: blob.dropFirst(16)), using: key(code: code, salt: Data(salt)))
        else { throw Failure.wrongCode }
        guard let json = try? (packed as NSData).decompressed(using: .zlib) as Data else { throw Failure.corrupt }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .millisecondsSince1970
        return try dec.decode(Vault.self, from: json)
    }

    /// The QR codes in a picture.
    static func read(_ image: CGImage) -> [String] { read(VNImageRequestHandler(cgImage: image)) }
    static func read(_ handler: VNImageRequestHandler) -> [String] {
        let r = VNDetectBarcodesRequest()
        r.symbologies = [.qr]
        try? handler.perform([r])
        return (r.results ?? []).compactMap(\.payloadStringValue)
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

// MARK: - Sync sheet

import SwiftUI

struct SyncSheet: View {
    @State private var receiving: Bool
    init(receiving: Bool = false) { _receiving = State(initialValue: receiving) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 28) {
                Text("Sync with Phone").font(.ds(30, .bold)).accessibilityAddTraits(.isHeader)
                Tabs(options: [(false, "Send to phone"), (true, "Get from phone")], pick: $receiving).frame(width: 380)
            }
            if receiving { ReceivePane() } else { SendPane() }
        }
        .foregroundStyle(DS.text)
        .padding(.horizontal, 24).padding(.bottom, 24).padding(.top, 4)
        .frame(width: 880, height: 580)
    }
}

private struct SyncStep: View {
    let n: Int, text: String
    init(_ n: Int, _ text: String) { self.n = n; self.text = text }
    var body: some View {
        HStack(spacing: 10) {
            Text("\(n)").font(.ds(12, .bold)).foregroundStyle(.white).frame(width: 24, height: 24).background(DS.blue, in: Circle())
            Text(text).font(.ds(15))
        }
    }
}

// MARK: Mac → phone: a looping QR, the one-time code beside it

private struct SendPane: View {
    @EnvironmentObject private var store: Store
    @Environment(\.closeSheet) private var close
    @State private var code = Sync.newCode()
    @State private var images: [NSImage] = []
    @State private var failed = false

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            Panel(title: "Scan This", tone: .raised) {
                VStack(spacing: 12) {
                    TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
                        let i = images.isEmpty ? 0 : Int(ctx.date.timeIntervalSinceReferenceDate * 4) % images.count
                        VStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.white)
                                if images.indices.contains(i) {
                                    Image(nsImage: images[i]).interpolation(.none).resizable().scaledToFit().padding(20)
                                } else if failed {
                                    Text("Couldn't prepare the codes").font(.ds(15, .medium)).foregroundStyle(DS.ink)
                                } else {
                                    ProgressView()
                                }
                            }
                            .frame(width: 330, height: 330)
                            if images.count > 1 {
                                HStack(spacing: 4) {
                                    ForEach(images.indices, id: \.self) { k in
                                        Capsule(style: .circular).fill(k == i ? DS.blue : DS.muted.opacity(0.35)).frame(width: k == i ? 16 : 6, height: 6)
                                    }
                                }
                            }
                        }
                    }
                    Text(images.count > 1 ? "\(images.count) codes on a loop. Keep the phone pointed until it finishes."
                                          : "Point your phone's camera here")
                        .font(.ds(12)).foregroundStyle(DS.muted)
                }
                .frame(maxWidth: .infinity)
            }
            .frame(width: 380)

            VStack(alignment: .leading, spacing: 16) {
                Text("Your phone takes only what's new or changed later here. Nothing goes over a network, and your clipboard history stays on this Mac.")
                    .font(.ds(14)).foregroundStyle(DS.muted).fixedSize(horizontal: false, vertical: true)
                SyncStep(1, "On your phone, open Tessera › Sync › Get from Mac.")
                SyncStep(2, "Point it at the code until every part is collected.")
                SyncStep(3, "Type this one-time code on the phone:")
                Text(code.prefix(4) + " " + code.suffix(4))
                    .font(.system(size: 36, weight: .semibold, design: .monospaced)).tracking(3).foregroundStyle(DS.lime)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(DS.card, in: Capsule(style: .circular))
                Text("The QR codes can't be read without this code. A new one is made every time you open this.")
                    .font(.ds(12)).foregroundStyle(DS.muted).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    Button { prepare(fresh: true) } label: { GhostPill(title: "New Code") }.frame(width: 130)
                    Button { close() } label: { WidePill(title: "Done", tone: .blue) }.keyboardShortcut(.defaultAction)
                }
                .buttonStyle(PressStyle(lift: 1.01, down: 0.96))
            }
        }
        .onAppear { prepare(fresh: false) }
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

// MARK: Phone → Mac: this Mac's camera reads the phone's screen

private struct ReceivePane: View {
    private enum Stage { case scan, code, working, done(Merged, sent: Int) }
    @EnvironmentObject private var store: Store
    @Environment(\.closeSheet) private var close
    @State private var stage = Stage.scan
    @State private var frames = Sync.Assembler()
    @State private var code = ""
    @State private var error: String?
    @State private var camera = AVCaptureDevice.authorizationStatus(for: .video)
    @FocusState private var typing: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            Panel(title: panelTitle, tone: .raised) {
                VStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous).fill(DS.ink)
                        picture
                    }
                    .frame(width: 330, height: 330).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    Text(frames.total == 0 ? "Looking for the phone's code…" : "\(frames.received) of \(frames.total) parts")
                        .font(.ds(14, .semibold)).monospacedDigit().foregroundStyle(DS.muted)
                }
                .frame(maxWidth: .infinity)
            }
            .frame(width: 380)

            VStack(alignment: .leading, spacing: 16) { side; Spacer(minLength: 0); buttons }
        }
        .task {
            if camera == .notDetermined, Bundle.main.bundleIdentifier != nil {   // not while drawing screenshots from the command line
                _ = await AVCaptureDevice.requestAccess(for: .video); camera = AVCaptureDevice.authorizationStatus(for: .video) }
        }
        // back from System Settings
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in camera = AVCaptureDevice.authorizationStatus(for: .video) }
    }

    private var panelTitle: String { if case .scan = stage { "Show the Phone Here" } else { "All Parts In" } }

    @ViewBuilder private var picture: some View {
        if case .scan = stage {
            if camera == .authorized, AVCaptureDevice.default(for: .video) != nil {
                QRCamera { text in
                    if case .scan = stage, frames.add(text), frames.complete { withAnimation(.ease(0.35)) { stage = .code }; typing = true }
                }
            } else if camera == .denied || camera == .restricted {
                problem("Tessara can't use the camera. Allow it in System Settings.") {
                    Button("Open Settings") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!) }.buttonStyle(.pill(.lime, height: 40))
                }
            } else if camera == .authorized {
                problem("This Mac has no camera connected.") { EmptyView() }
            } else { ProgressView().colorScheme(.dark) }
        } else {
            CircleIcon(symbol: "checkmark", tone: .lime, size: 110).pop().pulse(DS.lime, reach: 20)
        }
    }

    private func problem(_ text: String, @ViewBuilder action: () -> some View) -> some View {
        VStack(spacing: 14) { Text(text).font(.ds(15, .semibold)).foregroundStyle(.white).multilineTextAlignment(.center); action() }.padding(30)
    }

    @ViewBuilder private var side: some View {
        switch stage {
        case .scan:
            Text("This Mac takes only what's new or changed later on your phone. Nothing here is deleted, and nothing goes over a network.")
                .font(.ds(14)).foregroundStyle(DS.muted).fixedSize(horizontal: false, vertical: true)
            SyncStep(1, "On your phone, open Tessera › Sync › Send to Mac.")
            SyncStep(2, "Hold its screen up to this Mac's camera.")
            SyncStep(3, "Keep it still until every part is in.")
        case .code, .working:
            Text("Now type the 8-character code shown on your phone.").font(.ds(16)).fixedSize(horizontal: false, vertical: true)
            TextField("", text: $code, prompt: Text("ABCD2345"))
                .textFieldStyle(.plain).font(.system(size: 34, weight: .semibold, design: .monospaced)).tracking(4).multilineTextAlignment(.center)
                .focused($typing).onSubmit(open).accessibilityLabel("Code from your phone")
                .onChange(of: code) { error = nil }   // kept as typed: rewriting it would fight fast typing
                .padding(.vertical, 14).background(DS.raised, in: Capsule(style: .circular))
                .overlay { Capsule(style: .circular).strokeBorder(DS.blue, lineWidth: 2) }
            if let error { Text(error).font(.ds(14, .semibold)).foregroundStyle(DS.danger).fixedSize(horizontal: false, vertical: true) }
        case .done(let m, let sent):
            Text(m.added + m.updated == 0 ? "Already up to date" : "This Mac is up to date").font(.ds(26, .bold))
            VStack(spacing: 10) {
                row("New items added", m.added); row("Items updated", m.updated); row("Nothing newer", sent - m.added - m.updated)
                row("In your vault now", store.count(.home))
            }
        }
    }

    private func row(_ title: String, _ n: Int) -> some View {
        HStack { Text(title).font(.ds(15)); Spacer(); Text("\(n)").font(.ds(20, .bold)).monospacedDigit() }
            .padding(.horizontal, 20).frame(height: 50).background(DS.raised, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder private var buttons: some View {
        Group {
            switch stage {
            case .scan: Button { close() } label: { GhostPill(title: "Cancel") }
            case .code, .working:
                Button(action: open) { WidePill(title: isWorking ? "Opening…" : "Unlock and Add", tone: .blue) }
                    .keyboardShortcut(.defaultAction).disabled(Sync.normalize(code).count != 8 || isWorking)
            case .done: Button { close() } label: { WidePill(title: "Done", tone: .blue) }.keyboardShortcut(.defaultAction)
            }
        }
        .buttonStyle(PressStyle(lift: 1.01, down: 0.96))
    }

    private var isWorking: Bool { if case .working = stage { true } else { false } }

    private func open() {
        guard case .code = stage, Sync.normalize(code).count == 8 else { return }
        stage = .working; error = nil
        let blob = frames.blob, code = code
        DispatchQueue.global(qos: .userInitiated).async {   // PBKDF2 takes a moment
            let result = Result { try Sync.open(blob, code: code) }
            DispatchQueue.main.async {
                switch result {
                case .success(let v):
                    if let m = store.merge(v) { withAnimation(.ease(0.35)) { stage = .done(m, sent: v.notes.count + v.cards.count + v.logins.count + v.otps.count) } }
                    else { error = "This Mac's own vault couldn't be opened, so nothing was added."; stage = .code }
                case .failure(let e):
                    if case Sync.Failure.wrongCode = e { error = "That code doesn't match. Check it on your phone." }
                    else { error = "Couldn't read the data. Start sending again on your phone." }
                    stage = .code; typing = true
                }
            }
        }
    }
}

/// Live camera picture that reports every QR code it sees. Frames are read on this Mac and never kept.
private struct QRCamera: NSViewRepresentable {
    let onText: (String) -> Void

    final class Reader: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
        let session = AVCaptureSession()
        let queue = DispatchQueue(label: "tessera.qr")
        var onText: (String) -> Void = { _ in }

        func start() {
            queue.async { [self] in
                guard configure() else { return }
                session.startRunning()
            }
        }
        /// Connects the camera without turning it on.
        func configure() -> Bool {
            guard let device = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: device) else { return false }
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            guard session.canAddInput(input) else { return false }
            session.addInput(input)
            // only once the camera is in: a 720p camera can't join a session already set to 1080p, and trying crashes the app
            session.sessionPreset = session.canSetSessionPreset(.hd1920x1080) ? .hd1920x1080 : .high
            let out = AVCaptureVideoDataOutput()
            out.alwaysDiscardsLateVideoFrames = true
            out.setSampleBufferDelegate(self, queue: queue)
            guard session.canAddOutput(out) else { return false }
            session.addOutput(out)
            return true
        }
        func stop() { queue.async { [session] in session.stopRunning() } }

        func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
            guard let image = CMSampleBufferGetImageBuffer(sample) else { return }
            let texts = Sync.read(VNImageRequestHandler(cvPixelBuffer: image))
            if !texts.isEmpty { DispatchQueue.main.async { [self] in texts.forEach(onText) } }
        }
    }

    func makeCoordinator() -> Reader { Reader() }
    func makeNSView(context: Context) -> NSView {
        let v = NSView(), layer = AVCaptureVideoPreviewLayer(session: context.coordinator.session)
        layer.videoGravity = .resizeAspectFill
        v.layer = layer; v.wantsLayer = true
        context.coordinator.start()
        return v
    }
    func updateNSView(_ v: NSView, context: Context) { context.coordinator.onText = onText }
    static func dismantleNSView(_ v: NSView, coordinator: Reader) { coordinator.stop() }
}
