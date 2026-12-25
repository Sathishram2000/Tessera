import SwiftUI

// What lies over a page: bottom sheets and the delete dialog, with the page blurred and dimmed behind.

private struct CloseSheetKey: EnvironmentKey { static let defaultValue: () -> Void = {} }
extension EnvironmentValues {
    var closeSheet: () -> Void {
        get { self[CloseSheetKey.self] }
        set { self[CloseSheetKey.self] = newValue }
    }
}

private struct Scrim: View {
    let close: () -> Void
    var body: some View {
        Color(red: 0.04, green: 0.04, blue: 0.055).opacity(0.55).contentShape(Rectangle())
            .onTapGesture(perform: close).accessibilityHidden(true).transition(.opacity)
    }
}

/// Slides a sheet up from the bottom; drag its top down, click outside or press Esc to dismiss.
struct SheetHost<Content: View>: View {
    let item: Sheet?
    let close: () -> Void
    @ViewBuilder let content: (Sheet) -> Content
    @State private var drag: CGFloat = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            if let item {
                Scrim(close: close)
                VStack(spacing: 0) {
                    Capsule().fill(DS.muted.opacity(0.45)).frame(width: 44, height: 5).padding(.top, 10).padding(.bottom, 6)
                        .frame(maxWidth: .infinity).contentShape(Rectangle())
                        .gesture(DragGesture(coordinateSpace: .global)
                            .onChanged { drag = max(0, $0.translation.height) }
                            .onEnded { if $0.translation.height > 80 { close() } else { withAnimation(DS.spring) { drag = 0 } } })
                    content(item)
                }
                .fixedSize()
                .background(DS.sheet, in: UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    Button(action: close) { Glyph("xmark", size: 17).frame(width: 42, height: 42).background(DS.muted.opacity(0.18), in: Circle()) }
                        .buttonStyle(PressStyle(lift: 1.05, down: 0.9)).keyboardShortcut(.cancelAction)
                        .accessibilityLabel("Close").padding(20)
                }
                .foregroundStyle(DS.text)
                .offset(y: drag)
                .environment(\.closeSheet, close)
                .id(item.id)
                .transition(.move(edge: .bottom))
                .onAppear { drag = 0 }
                .accessibilityAddTraits(.isModal)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .animation(.ease(0.5), value: item?.id)
    }
}

/// Springs in to ask before something is deleted.
struct ConfirmHost: View {
    @Binding var confirm: Confirm?

    var body: some View {
        ZStack {
            if let c = confirm {
                Scrim { confirm = nil }
                VStack(spacing: 0) {
                    Glyph("trash", size: 26).foregroundStyle(DS.pink).frame(width: 60, height: 60).background(Color(hex: "#FFE3EA")!, in: Circle())
                    Text(c.title).font(.ds(21, .bold)).padding(.top, 14)
                    Text(c.message).font(.ds(15)).foregroundStyle(DS.muted).multilineTextAlignment(.center).lineLimit(4).padding(.top, 6)
                    HStack(spacing: 10) {
                        Button { confirm = nil } label: { GhostPill(title: "Cancel") }.keyboardShortcut(.cancelAction)
                        Button { confirm = nil; c.action() } label: { WidePill(title: c.button, tone: .danger) }.keyboardShortcut(.defaultAction)
                    }
                    .buttonStyle(PressStyle(down: 0.96)).padding(.top, 22)
                }
                .foregroundStyle(DS.text)
                .padding(24).frame(width: 360)
                .background(DS.sheet, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                .transition(.scale(scale: 0.85).combined(with: .offset(y: 20)).combined(with: .opacity))
                .accessibilityAddTraits(.isModal)
            }
        }
        .animation(DS.spring, value: confirm != nil)
    }
}

/// Full-width outlined capsule label.
struct GhostPill: View {
    let title: String
    var body: some View {
        Text(title).font(.ds(16, .semibold)).lineLimit(1)
            .frame(maxWidth: .infinity).frame(height: 44)
            .overlay { Capsule(style: .circular).strokeBorder(DS.text, lineWidth: 1.5) }
            .contentShape(Capsule(style: .circular))
    }
}
