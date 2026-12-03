import SwiftUI
import AppKit
import LocalAuthentication

/// Touch ID gate in front of the vault. `.deviceOwnerAuthentication` asks for a fingerprint and falls back to the
/// Mac's login password when there's no Touch ID or the finger isn't recognised.
@MainActor
final class AppLock: ObservableObject {
    static let shared = AppLock()
    @Published var open = false
    @Published var failed: String?
    private var awaySince: Date?
    private var asking = false
    /// Away longer than this (app in the background, Mac asleep) and the vault locks again.
    static let grace: TimeInterval = 60

    init() {
        let nc = NotificationCenter.default
        nc.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.awaySince = .now }
        }
        nc.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.cameBack() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.open = false }
        }
    }

    private func cameBack() {
        if let t = awaySince, Date.now.timeIntervalSince(t) > Self.grace { open = false }
        awaySince = nil
        if !open { unlock() }
    }

    func unlock() {
        guard !open, !asking else { return }
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
            // no password or Touch ID set up on this Mac at all: nothing to check against
            open = true; return
        }
        asking = true
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "unlock your Tessera vault") { ok, error in
            Task { @MainActor in
                self.asking = false
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { self.open = ok }
                self.failed = ok ? nil : (error as? LAError)?.code == .userCancel ? "Cancelled" : "Not recognised"
            }
        }
    }
}

/// Comic lock screen shown until Touch ID / the password lets you in.
struct LockView: View {
    @ObservedObject var lock: AppLock

    var body: some View {
        ZStack {
            Halftone()
            VStack(spacing: 26) {
                Logo()
                ZStack {
                    RoundedRectangle(cornerRadius: 22).fill(Ink.ink).offset(x: 6, y: 6)
                    RoundedRectangle(cornerRadius: 22).fill(Ink.yellow)
                    RoundedRectangle(cornerRadius: 22).strokeBorder(Ink.ink, lineWidth: 4)
                    Image(systemName: "touchid").font(.system(size: 64, weight: .bold)).foregroundStyle(Ink.ink)
                }
                .frame(width: 130, height: 130)
                .rotationEffect(.degrees(-4))
                Text("VAULT LOCKED").font(.display(44)).foregroundStyle(Ink.text)
                Bubble(text: lock.failed.map { "\($0) — try again. No Touch ID? Use your Mac password." }
                       ?? "Touch the fingerprint sensor, or type your Mac password.")
                    .frame(maxWidth: 380)
                Button("Unlock") { lock.unlock() }
                    .buttonStyle(.comic(Ink.pink, size: 22, height: 52)).frame(width: 220)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .ignoresSafeArea()
        .onAppear { lock.unlock() }
    }
}
