import AppKit
import SwiftUI

final class ClipPanelModel: ObservableObject {
    @Published var query = "" { didSet { selection = 0 } }
    @Published var pinnedOnly = false { didSet { selection = 0 } }
    /// Bundle id of the app to show clips from; nil shows every app.
    @Published var app: String? { didSet { selection = 0 } }
    @Published var selection = 0

    func visible(_ clips: [Clip]) -> [Clip] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return clips.filter {
            (!pinnedOnly || $0.pinned) && (app == nil || $0.app == app)
                && (q.isEmpty || $0.text.localizedCaseInsensitiveContains(q))
        }
    }
}

// MARK: - The window behind ⇧⌘V

final class ClipPanel {
    private let store: ClipStore
    private let model = ClipPanelModel()
    private var panel: PickerPanel?
    private var monitor: Any?

    init(store: ClipStore) { self.store = store }

    private var items: [Clip] { model.visible(store.clips) }
    private var current: Clip? { items.indices.contains(model.selection) ? items[model.selection] : nil }

    func toggle() { panel == nil ? show() : hide() }

    func show() {
        guard panel == nil else { return }
        AutoType.shared.close(); QuickSave.shared.close()
        model.query = ""; model.pinnedOnly = false; model.app = nil
        // Non-activating: the app you were in stays frontmost and receives the paste.
        let p = PickerPanel(contentRect: NSRect(x: 0, y: 0, width: 820, height: 640),
                            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.isMovableByWindowBackground = true
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.contentView = NSHostingView(rootView: ClipPanelView(store: store, model: model,
                                                              choose: { [weak self] in self?.choose($0, paste: $1) }))
        p.onResign = { [weak self] in self?.hide() }

        // Near the top of the screen the mouse is on, where your eyes already are.
        let mouse = NSEvent.mouseLocation
        if let f = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame {
            p.setFrameOrigin(NSPoint(x: f.midX - p.frame.width / 2, y: max(f.minY + 8, f.maxY - f.height * 0.12 - p.frame.height)))
        }
        p.alphaValue = 0
        p.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { $0.duration = 0.14; p.animator().alphaValue = 1 }
        DispatchQueue.main.async { p.invalidateShadow() }
        panel = p
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] in
            guard let self else { return $0 }
            return self.handle($0)
        }
    }

    func hide() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        panel?.onResign = nil
        panel?.close()
        panel = nil
    }

    private func handle(_ e: NSEvent) -> NSEvent? {
        guard e.window === panel else { return e }
        let cmd = e.modifierFlags.contains(.command)
        switch e.keyCode {
        case 53: hide()                                                 // esc
        case 125: move(1)                                               // ↓
        case 126: move(-1)                                              // ↑
        case 36, 76: current.map { choose($0, paste: !cmd) }            // ↩
        case 48: withAnimation(DS.spring) { model.pinnedOnly.toggle() } // ⇥
        case 51 where cmd: current.map(store.delete)                    // ⌘⌫
        default:
            guard cmd, let ch = e.charactersIgnoringModifiers?.lowercased() else { return e }
            if let n = Int(ch), (1...9).contains(n) { if items.indices.contains(n - 1) { choose(items[n - 1], paste: true) } }
            else if ch == "p" { current.map(store.togglePin) }
            else if ch == "," { AppDelegate.showSettings() }
            else { return e }
        }
        return nil
    }

    private func move(_ d: Int) { model.selection = max(0, min(items.count - 1, model.selection + d)) }

    private func choose(_ clip: Clip, paste: Bool) {
        store.copy(clip)
        hide()
        guard paste, UserDefaults.standard.bool(forKey: "autoPaste") else { return }
        if Paster.trusted {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { Paster.pressCmdV() }
        } else {
            Paster.requestAccess()
        }
    }
}

// MARK: - Its contents

struct ClipPanelView: View {
    @ObservedObject var store: ClipStore
    @ObservedObject var model: ClipPanelModel
    var choose: (_ clip: Clip, _ paste: Bool) -> Void
    @FocusState private var searchFocused: Bool

    var body: some View {
        let items = model.visible(store.clips)
        let current = items.indices.contains(model.selection) ? items[model.selection] : nil
        VStack(spacing: 18) {
            topBar.rise(0)
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 0) {
                    HeroCard(caption: "Ready to Paste", label: "Paste (↩)", action: { current.map { choose($0, true) } }) {
                        Text(current?.preview ?? "Nothing selected")
                            .font(.ds(23, .semibold)).lineLimit(3).minimumScaleFactor(0.75)
                            .id(current?.id)
                            .transition(.asymmetric(insertion: .offset(y: 18).combined(with: .opacity),
                                                    removal: .offset(y: -18).combined(with: .opacity)))
                    }
                    .frame(height: 168)
                    .animation(DS.spring, value: current?.id)
                    .rise(1)
                    SectionTitle("Pinned Clips").padding(.top, 24).rise(2)
                    pinnedCards(current).rise(3)
                    SectionTitle("Copied From").padding(.bottom, 12).rise(4)
                    sources.rise(5)
                }
                .frame(width: 330)

                VStack(spacing: 0) {
                    SectionTitle(model.pinnedOnly ? "Pinned" : "Clip History", detail: "\(store.clips.count) of \(store.limit)").rise(1)
                    if let e = store.loadError { Text(e).font(.ds(12)).foregroundStyle(.orange).lineLimit(2) }
                    if items.isEmpty { emptyState } else { list(items) }
                    ActionBar(title: "Paste Now", leadingSymbol: "doc.on.doc", leadingLabel: "Copy without pasting (⌘↩)",
                              leadingAction: { current.map { choose($0, false) } },
                              action: { current.map { choose($0, true) } })
                        .disabled(current == nil)
                        .padding(.top, 10)
                        .rise(3)
                    Text("↩ paste   ⌘P pin   ⌘⌫ delete   ⇥ pinned").font(.ds(11)).foregroundStyle(DS.muted).padding(.top, 10)
                }
            }
        }
        .padding(24)
        .frame(width: 820, height: 640)
        .floatingWindow()
        .animation(DS.spring, value: items.map(\.id))
        .onChange(of: items.count) { _, n in model.selection = max(0, min(model.selection, n - 1)) }
        .onAppear { searchFocused = true }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            CircleButton(symbol: "circle.grid.cross.fill", label: "Open \(appName)") { AppDelegate.showMainWindow() }
            SearchField(prompt: "Search what you've copied", text: $model.query).focused($searchFocused)
            CircleButton(symbol: model.pinnedOnly ? "pin.fill" : "pin", label: model.pinnedOnly ? "Show all (⇥)" : "Show pinned only (⇥)",
                         tone: model.pinnedOnly ? .blue : .plain) {
                withAnimation(DS.spring) { model.pinnedOnly.toggle() }
            }
            .overlay(alignment: .topTrailing) {
                if store.clips.contains(where: \.pinned) {
                    Circle().fill(.red).frame(width: 7, height: 7).offset(x: -12, y: 12).transition(.scale).allowsHitTesting(false)
                }
            }
            CircleButton(symbol: "slider.horizontal.3", label: "Settings (⌘,)") { AppDelegate.showSettings() }
        }
    }

    private func pinnedCards(_ current: Clip?) -> some View {
        let pinned = store.clips.filter(\.pinned)
        return ScrollView(.horizontal) {
            HStack(spacing: 14) {
                if pinned.isEmpty {
                    FeatureCard(caption: "Nothing pinned yet", text: "Keep a clip here for good", button: "Pin Selected",
                                corner: "plus", cornerLabel: "Pin the selected clip",
                                action: { current.map(store.togglePin) }, cornerAction: { current.map(store.togglePin) })
                        .frame(width: 204, height: 168)
                }
                ForEach(pinned) { clip in
                    FeatureCard(caption: AppInfo.lookup(clip.app)?.name ?? "Pinned", text: clip.preview, button: "Paste Now",
                                corner: "pin.slash", cornerLabel: "Unpin", featured: clip.id == pinned.first?.id,
                                action: { choose(clip, true) }, cornerAction: { store.togglePin(clip) })
                        .frame(width: 204, height: 168)
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                }
            }
            .frame(height: 196)
            .animation(DS.spring, value: pinned.map(\.id))
        }
        .scrollIndicators(.never)
    }

    /// Chained app icons; click one to show only what was copied from it.
    private var sources: some View {
        var apps: [String] = []
        for case let id? in store.clips.map(\.app) where !apps.contains(id) && AppInfo.lookup(id) != nil {
            apps.append(id)
            if apps.count == 5 { break }
        }
        return HStack(spacing: 10) {
            CircleButton(symbol: "square.grid.2x2", label: "Show every app", tone: model.app == nil ? .blue : .plain, size: 52) {
                withAnimation(DS.spring) { model.app = nil }
            }
            HStack(spacing: -4) {
                ForEach(apps, id: \.self) { id in
                    let info = AppInfo.lookup(id)
                    Button { withAnimation(DS.spring) { model.app = model.app == id ? nil : id } } label: {
                        Circle().fill(model.app == id ? DS.lime : .white)
                            .overlay { info.map { Image(nsImage: $0.icon).resizable().padding(8) } }
                            .padding(3)
                            .background(DS.card, in: Circle())
                            .frame(width: 52, height: 52)
                    }
                    .buttonStyle(PressStyle(lift: 1.08))
                    .help("Show clips from \(info?.name ?? id)")
                    .accessibilityLabel("Show clips from \(info?.name ?? id)")
                    .accessibilityAddTraits(model.app == id ? .isSelected : [])
                }
            }
            .background { Rectangle().fill(DS.card).frame(height: 24).padding(.horizontal, 24) }   // links between the circles
        }
    }

    private func list(_ items: [Clip]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { i, clip in
                        let selected = i == model.selection
                        Button { choose(clip, true) } label: { ClipRow(clip: clip, selected: selected, index: i) }
                            .buttonStyle(PressStyle(lift: 1.015))
                            .contextMenu {
                                Button(clip.pinned ? "Unpin" : "Pin") { store.togglePin(clip) }
                                Button("Delete", role: .destructive) { store.delete(clip) }
                            }
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .rise(min(i, 6) + 1)
                            .zIndex(selected ? 1 : 0)
                            .transition(.scale(scale: 0.85).combined(with: .opacity))
                    }
                }
                .padding(.vertical, 16).padding(.horizontal, 4)
            }
            .scrollIndicators(.never)
            .onChange(of: model.selection) { _, sel in
                guard items.indices.contains(sel) else { return }
                withAnimation(.ease(0.35)) { proxy.scrollTo(items[sel].id) }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            CircleIcon(symbol: model.pinnedOnly ? "pin.slash" : "doc.on.clipboard", size: 72)
            Text(store.clips.isEmpty ? "Nothing copied yet" : "No matches").font(.ds(17, .medium))
            Text(store.clips.isEmpty ? "Copy anything and it lands here." : "Try another word, app or filter.")
                .font(.ds(13)).foregroundStyle(DS.muted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .rise(0)
    }
}
