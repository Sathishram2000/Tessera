import ServiceManagement
import SwiftUI

/// Always black, like the design's dark screen.
struct SettingsView: View {
    @ObservedObject var store: ClipStore
    var onShortcutChange: (Shortcut) -> Void
    var openPanel: () -> Void
    var close: () -> Void
    @AppStorage("autoPaste") private var autoPaste = true
    // Drafts: what the sliders show while dragging. Saved on release, so passing over "5" never trims history.
    @State private var limit: Int
    @State private var shortcut = Shortcut.current
    @State private var paste = UserDefaults.standard.object(forKey: "autoPaste") as? Bool ?? true
    @State private var login = SMAppService.mainApp.status == .enabled
    @State private var trusted = Paster.trusted
    @State private var confirmClear = false

    private static let limits = [5, 10, 20, 30, 50, 75, 100, 150, 200, 300, 500, 750, 1000, 1500, 2000]

    init(store: ClipStore, onShortcutChange: @escaping (Shortcut) -> Void, openPanel: @escaping () -> Void, close: @escaping () -> Void) {
        self.store = store
        self.onShortcutChange = onShortcutChange
        self.openPanel = openPanel
        self.close = close
        _limit = State(initialValue: store.limit)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                RingButton(symbol: "chevron.left", label: "Close", action: close)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Text("Settings").font(.ds(20, .bold)).accessibilityAddTraits(.isHeader)
                Spacer()
                CircleButton(symbol: "doc.on.clipboard", label: "Open clipboard", action: openPanel)
            }
            .rise(0)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Clipboard Memory").font(.ds(18)).foregroundStyle(DS.muted)
                    Text("\(limit) clips")
                        .font(.ds(46, .bold)).monospacedDigit()
                        .contentTransition(.numericText(value: Double(limit)))
                        .animation(DS.spring, value: limit)
                }
                Spacer()
                Star(size: 30).padding(.top, 18).padding(.trailing, 18)
            }
            .padding(.top, 26)
            .rise(1)

            pasteStatus.padding(.top, 12).rise(2)

            HStack(spacing: 8) {
                SliderColumn(title: "History", symbol: "square.stack.3d.up", value: "\(limit)", count: Self.limits.count,
                             index: Binding(get: { Self.limits.lastIndex { $0 <= limit } ?? 0 }, set: { limit = Self.limits[$0] })) {
                    if store.limit != limit { store.limit = limit }
                }
                .help("Pinned clips are kept forever and don't count")
                SliderColumn(title: "Shortcut", symbol: "command", value: shortcut.label, count: Shortcut.allCases.count,
                             index: Binding(get: { Shortcut.allCases.firstIndex(of: shortcut)! }, set: { shortcut = Shortcut.allCases[$0] })) {
                    UserDefaults.standard.set(shortcut.rawValue, forKey: "shortcut")
                    onShortcutChange(shortcut)
                }
                SliderColumn(title: "Auto Paste", symbol: "arrow.down.doc", value: paste ? "On" : "Off", count: 2, index: flag($paste)) {
                    autoPaste = paste
                }
                .help("Paste straight into the app you're in")
                SliderColumn(title: "At Login", symbol: "power", value: login ? "On" : "Off", count: 2, index: flag($login)) {
                    try? login ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                    login = SMAppService.mainApp.status == .enabled  // spring back if macOS refused
                }
                .help("Launch at login")
            }
            .padding(.top, 28)
            .rise(3)

            ActionBar(title: "Clear Clipboard", leadingSymbol: "checkmark", leadingLabel: "Done", leadingAction: close) { confirmClear = true }
                .confirmationDialog("Clear all unpinned clips?", isPresented: $confirmClear) {
                    Button("Clear", role: .destructive) { store.clear() }
                }
                .padding(.top, 30)
                .rise(4)
        }
        .foregroundStyle(DS.text)
        .padding(24)
        .frame(width: 420)
        .background(DS.background)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .respectReduceMotion()
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in trusted = Paster.trusted }
    }

    private var pasteStatus: some View {
        let blocked = paste && !trusted
        return HStack(spacing: 14) {
            Capsule(style: .circular)
                .fill(LinearGradient(colors: blocked ? [.orange, .red] : [DS.blue, DS.lime], startPoint: .leading, endPoint: .trailing))
                .frame(width: 84, height: 38)
                .overlay {
                    Image(systemName: blocked ? "exclamationmark" : paste ? "bolt.fill" : "doc.on.doc.fill")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                        .contentTransition(.symbolEffect(.replace))
                }
            Text(blocked ? "Needs access" : paste ? "Direct Paste" : "Copy Only").font(.ds(22, .semibold))
            Spacer()
            if blocked {
                Button { Paster.requestAccess() } label: {
                    Text("Grant…").font(.ds(13, .medium)).foregroundStyle(DS.ink)
                        .padding(.horizontal, 14).frame(height: 32).background(DS.lime, in: Capsule(style: .circular))
                }
                .buttonStyle(PressStyle())
                .help("Allow Accessibility access so clips can be pasted for you. Without it they are only copied.")
                .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(height: 38)
        .animation(DS.spring, value: blocked)
        .animation(DS.spring, value: paste)
    }

    private func flag(_ b: Binding<Bool>) -> Binding<Int> {
        Binding(get: { b.wrappedValue ? 1 : 0 }, set: { b.wrappedValue = $0 == 1 })
    }
}

/// Tall capsule whose white fill is dragged by a lime handle. Two-step columns act as switches.
private struct SliderColumn: View {
    let title: String
    let symbol: String
    let value: String
    let count: Int
    @Binding var index: Int
    let commit: () -> Void
    @State private var dragging = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 14) {
            Text(title).font(.ds(13, .semibold)).lineLimit(1)
            ColumnTrack(symbol: symbol, value: value, fraction: Double(index) / Double(count - 1), grabbed: dragging, focused: focused)
            .contentShape(Capsule(style: .circular))
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { g in
                    dragging = true
                    if abs(g.translation.height) > 3 { index = step(at: g.location.y) }
                }
                .onEnded { g in
                    dragging = false
                    if abs(g.translation.height) <= 3 { index = count == 2 ? 1 - index : step(at: g.location.y) }
                    commit()
                })
        }
        .frame(maxWidth: .infinity)
        .animation(DS.spring, value: index)
        .animation(DS.spring, value: dragging)
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onMoveCommand { move($0 == .down || $0 == .right ? 1 : -1) }
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityAdjustableAction { move($0 == .increment ? 1 : -1) }
    }

    private func step(at y: Double) -> Int {
        let low = ColumnTrack.shortest(circle: 74), high = ColumnTrack.longest(height: 262)
        let f = (y - low) / (high - low)
        return Int((max(0, min(1, f)) * Double(count - 1)).rounded())
    }

    private func move(_ d: Int) {
        let next = max(0, min(count - 1, index + d))
        guard next != index else { return }
        index = next
        commit()
    }
}
