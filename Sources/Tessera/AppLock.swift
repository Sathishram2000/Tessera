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
        if !open, AppDelegate.mainWindow != nil { unlock() }   // not when only Settings was opened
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
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "unlock your \(appName) vault") { ok, error in
            Task { @MainActor in
                self.asking = false
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { self.open = ok }
                self.failed = ok ? nil : (error as? LAError)?.code == .userCancel ? "Cancelled" : "Not recognised"
            }
        }
    }
}

/// Shown until Touch ID / the password lets you in. Always black, like the design's dark screen.
struct LockView: View {
    @ObservedObject var lock: AppLock

    var body: some View {
        VStack(spacing: 34) {
            VStack(spacing: 0) {
                Circle().fill(DS.blue).frame(width: 120, height: 120).overlay { Glyph("touchid", size: 64).foregroundStyle(.white) }
                    .padding(4).background(DS.lime, in: Circle()).pop(0.25)
                Text("Vault Locked").font(.ds(38, .bold)).padding(.top, 24)
                Text(lock.failed.map { "\($0). Try again, or use your Mac password." }
                     ?? "Touch the fingerprint sensor, or type your Mac password.")
                    .font(.ds(16)).foregroundStyle(Color(white: 0.79)).multilineTextAlignment(.center).padding(.top, 8)
            }
            .padding(.horizontal, 30).padding(.vertical, 42).frame(width: 460)
            .background(Silk(base: Color(white: 0.14)))
            .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .overlay(alignment: .topTrailing) { Star(size: 30).padding(30) }
            .enter(0.1, 0.7, y: 20, scale: 0.94)
            Button { lock.unlock() } label: { UnlockBar() }
                .buttonStyle(PressStyle(lift: 1.01))
                .keyboardShortcut(.defaultAction)
                .enter(0.3)
        }
        .foregroundStyle(DS.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DS.background)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .respectReduceMotion()
        // Opened by macOS at login: wait until someone actually looks at the window before asking.
        .onAppear { DispatchQueue.main.async { if NSApp.isActive { lock.unlock() } } }
    }
}

private struct UnlockBar: View {
    var body: some View {
        Text("Unlock").font(.ds(17, .semibold)).foregroundStyle(.white)
            .frame(width: 460, height: 78)
            .overlay(alignment: .trailing) {
                NudgeGlyph(name: "chevron.right", size: 26).frame(width: 66, height: 66).background(DS.lime, in: Circle()).pulse().padding(.trailing, 6)
            }
            .background(DS.control, in: Capsule(style: .circular)).clipShape(Capsule(style: .circular))
    }
}
