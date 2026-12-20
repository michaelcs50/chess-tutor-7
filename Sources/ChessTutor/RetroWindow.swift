#if canImport(SwiftUI)
import SwiftUI

enum WindowID: Hashable {
    case board, tutor, moves, glossary, openings, rules
}

/// System 7 title bar. The active window shows pinstripes plus close and zoom boxes;
/// inactive windows get a plain bar with a dimmed title.
struct RetroTitleBar: View {
    let title: String
    var isActive = true
    var onClose: (() -> Void)? = nil
    var onZoom: (() -> Void)? = nil

    var body: some View {
        ZStack {
            if isActive {
                VStack(spacing: 1) {
                    ForEach(0..<6, id: \.self) { _ in
                        Rectangle().fill(Retro.ink).frame(height: 1)
                    }
                }
                .padding(.horizontal, 1)
            }
            HStack(spacing: 0) {
                if isActive, let onClose {
                    Button(action: onClose) { WindowBox() }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 2)
                        .background(Retro.paper)
                }
                Spacer(minLength: 0)
                if isActive, let onZoom {
                    Button(action: onZoom) { WindowBox(zoom: true) }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 2)
                        .background(Retro.paper)
                }
            }
            .padding(.horizontal, 7)
            Text(title)
                .font(Retro.chicago(12))
                .foregroundColor(isActive ? Retro.ink : Retro.dimInk)
                .lineLimit(1)
                .padding(.horizontal, 6)
                .background(Retro.paper)
        }
        .frame(height: 19)
        .background(Retro.paper)
        .contentShape(Rectangle())
    }
}

/// The close box (plain square) or zoom box (square with a smaller square inside).
struct WindowBox: View {
    var zoom = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(Retro.paper)
            Rectangle().strokeBorder(Retro.ink, lineWidth: 1)
            if zoom {
                Rectangle().strokeBorder(Retro.ink, lineWidth: 1).frame(width: 7, height: 7)
            }
        }
        .frame(width: 11, height: 11)
    }
}

/// A System 7 document window: 1-pixel frame, 1-pixel drop shadow, striped title bar.
/// If `offset` is given, the window can be dragged by its title bar; like the real
/// Finder, a dotted outline follows the mouse and the window jumps there on release.
struct RetroWindow<Content: View>: View {
    let title: String
    var isActive = true
    var onClose: (() -> Void)? = nil
    var onZoom: (() -> Void)? = nil
    var onActivate: (() -> Void)? = nil
    var offset: Binding<CGSize>? = nil
    @ViewBuilder var content: () -> Content

    @State private var dragTranslation: CGSize? = nil

    var body: some View {
        VStack(spacing: 0) {
            RetroTitleBar(title: title, isActive: isActive, onClose: onClose, onZoom: onZoom)
                .gesture(drag, including: offset == nil ? .none : .all)
            Rectangle().fill(Retro.ink).frame(height: 1)
            content()
        }
        .background(Retro.paper)
        .overlay(Rectangle().strokeBorder(Retro.ink, lineWidth: 1))
        .background(Rectangle().fill(Retro.ink).offset(x: 1, y: 1))
        .overlay {
            if let t = dragTranslation {
                Rectangle()
                    .strokeBorder(Retro.ink, style: StrokeStyle(lineWidth: 1, dash: [1, 1]))
                    .offset(t)
                    .allowsHitTesting(false)
            }
        }
        .offset(offset?.wrappedValue ?? .zero)
        .simultaneousGesture(TapGesture().onEnded { onActivate?() })
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .onChanged { value in
                dragTranslation = value.translation
                onActivate?()
            }
            .onEnded { value in
                if let offset {
                    offset.wrappedValue.width += value.translation.width
                    offset.wrappedValue.height += value.translation.height
                }
                dragTranslation = nil
            }
    }
}
#endif
