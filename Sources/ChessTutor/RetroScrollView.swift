#if canImport(SwiftUI)
import SwiftUI

/// Request to scroll a `RetroScrollView` to an anchor (the token makes repeated requests fire).
struct ScrollRequest: Equatable {
    let id: AnyHashable
    let token = UUID()
}

private struct ScrollSpaceKey: EnvironmentKey {
    static let defaultValue = "retro-scroll"
}

extension EnvironmentValues {
    var retroScrollSpace: String {
        get { self[ScrollSpaceKey.self] }
        set { self[ScrollSpaceKey.self] = newValue }
    }
}

private struct AnchorPositionsKey: PreferenceKey {
    static var defaultValue: [AnyHashable: CGFloat] = [:]
    static func reduce(value: inout [AnyHashable: CGFloat], nextValue: () -> [AnyHashable: CGFloat]) {
        value.merge(nextValue()) { $1 }
    }
}

private struct ContentFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

private struct ScrollAnchorModifier: ViewModifier {
    let id: AnyHashable
    @Environment(\.retroScrollSpace) private var space

    func body(content: Content) -> some View {
        content
            .id(id)
            .background(GeometryReader { g in
                Color.clear.preference(key: AnchorPositionsKey.self, value: [id: g.frame(in: .named(space)).minY])
            })
    }
}

extension View {
    /// Marks a stop for the scroll bar's arrows, track and thumb inside a `RetroScrollView`.
    func retroScrollAnchor<ID: Hashable>(_ id: ID) -> some View {
        modifier(ScrollAnchorModifier(id: AnyHashable(id)))
    }
}

/// A scroll view with a System 7 scroll bar: arrow boxes, a 50% gray track and a white thumb.
/// The arrows step between anchored items, clicking the track pages, and the thumb can be dragged.
struct RetroScrollView<Content: View>: View {
    var request: ScrollRequest? = nil
    var showsGrowBox = false
    @ViewBuilder var content: () -> Content

    @State private var space = "retro-scroll-" + UUID().uuidString
    @State private var contentFrame: CGRect = .zero
    @State private var viewportHeight: CGFloat = 0
    @State private var anchors: [AnyHashable: CGFloat] = [:]

    private let topID = "retro-scroll-top"
    private let bottomID = "retro-scroll-bottom"

    var body: some View {
        ScrollViewReader { proxy in
            HStack(spacing: 0) {
                GeometryReader { geo in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 0) {
                            Color.clear.frame(height: 0).id(topID)
                            content()
                            Color.clear.frame(height: 0).id(bottomID)
                        }
                        .environment(\.retroScrollSpace, space)
                        .background(GeometryReader { g in
                            Color.clear.preference(key: ContentFrameKey.self, value: g.frame(in: .named(space)))
                        })
                    }
                    .coordinateSpace(name: space)
                    .onAppear { viewportHeight = geo.size.height }
                    .onChange(of: geo.size.height) { viewportHeight = $0 }
                }
                Rectangle().fill(Retro.ink).frame(width: 1)
                VStack(spacing: 0) {
                    RetroScrollBar(
                        position: position,
                        isScrollable: isScrollable,
                        onLine: { step(proxy, $0) },
                        onPage: { page(proxy, $0) },
                        onDrag: { jump(proxy, to: $0) }
                    )
                    if showsGrowBox {
                        Rectangle().fill(Retro.ink).frame(height: 1)
                        ZStack {
                            Retro.paper
                            PixelIcon(rows: Icons.growBox, pixel: 1)
                        }
                        .frame(height: 15)
                    }
                }
                .frame(width: 15)
            }
            .onPreferenceChange(ContentFrameKey.self) { contentFrame = $0 }
            .onPreferenceChange(AnchorPositionsKey.self) { anchors = $0 }
            .onChange(of: request) { req in
                guard let req else { return }
                withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(req.id, anchor: .top) }
            }
        }
    }

    private var isScrollable: Bool { contentFrame.height > viewportHeight + 1 }

    private var position: CGFloat {
        let range = contentFrame.height - viewportHeight
        guard range > 0 else { return 0 }
        return min(1, max(0, -contentFrame.minY / range))
    }

    private var sortedAnchors: [(id: AnyHashable, y: CGFloat)] {
        anchors.map { ($0.key, $0.value) }.sorted { $0.y < $1.y }
    }

    /// Arrow boxes: move to the previous / next anchored item.
    private func step(_ proxy: ScrollViewProxy, _ direction: Int) {
        let list = sortedAnchors
        let target: AnyHashable
        if direction < 0 {
            target = list.last(where: { $0.y < -2 })?.id ?? AnyHashable(topID)
        } else {
            target = list.first(where: { $0.y > 2 })?.id ?? AnyHashable(bottomID)
        }
        withAnimation(.easeOut(duration: 0.15)) {
            proxy.scrollTo(target, anchor: direction < 0 ? .top : (target == AnyHashable(bottomID) ? .bottom : .top))
        }
    }

    /// Track clicks: move about one screenful.
    private func page(_ proxy: ScrollViewProxy, _ direction: Int) {
        let list = sortedAnchors
        let h = max(40, viewportHeight * 0.85)
        let target: AnyHashable
        if direction < 0 {
            target = list.first(where: { $0.y >= -h })?.id ?? AnyHashable(topID)
            withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(target, anchor: .top) }
        } else {
            if let t = list.last(where: { $0.y <= h && $0.y > 2 })?.id {
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(t, anchor: .top) }
            } else {
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(bottomID, anchor: .bottom) }
            }
        }
    }

    /// Thumb drag: jump to the anchor nearest the matching place in the content.
    private func jump(_ proxy: ScrollViewProxy, to fraction: CGFloat) {
        if fraction <= 0.02 { proxy.scrollTo(topID, anchor: .top); return }
        if fraction >= 0.98 { proxy.scrollTo(bottomID, anchor: .bottom); return }
        let goal = fraction * max(0, contentFrame.height - viewportHeight)
        let best = sortedAnchors.min { abs(($0.y - contentFrame.minY) - goal) < abs(($1.y - contentFrame.minY) - goal) }
        if let best { proxy.scrollTo(best.id, anchor: .top) }
    }
}

struct RetroScrollBar: View {
    let position: CGFloat
    let isScrollable: Bool
    let onLine: (Int) -> Void
    let onPage: (Int) -> Void
    let onDrag: (CGFloat) -> Void

    @State private var trackSpace = "track-" + UUID().uuidString
    private let box: CGFloat = 15

    var body: some View {
        GeometryReader { geo in
            let trackHeight = max(0, geo.size.height - 2 * box - 2)
            let travel = max(1, trackHeight - box)
            VStack(spacing: 0) {
                arrowBox(Icons.arrowUp) { onLine(-1) }
                Rectangle().fill(Retro.ink).frame(height: 1)
                ZStack(alignment: .top) {
                    if isScrollable {
                        PatternFill(pattern: .gray50)
                            .contentShape(Rectangle())
                            .onTapGesture(coordinateSpace: .named(trackSpace)) { point in
                                let thumbTop = position * travel
                                onPage(point.y < thumbTop ? -1 : 1)
                            }
                        Rectangle()
                            .fill(Retro.paper)
                            .overlay(Rectangle().strokeBorder(Retro.ink, lineWidth: 1))
                            .frame(height: box)
                            .padding(.horizontal, -1)
                            .offset(y: position * travel)
                            .gesture(
                                DragGesture(minimumDistance: 0, coordinateSpace: .named(trackSpace))
                                    .onChanged { v in onDrag(min(1, max(0, (v.location.y - box / 2) / travel))) }
                            )
                    } else {
                        Retro.paper
                    }
                }
                .frame(height: trackHeight)
                .clipped()
                .coordinateSpace(name: trackSpace)
                Rectangle().fill(Retro.ink).frame(height: 1)
                arrowBox(Icons.arrowDown) { onLine(1) }
            }
        }
    }

    private func arrowBox(_ icon: [String], action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Retro.paper
                PixelIcon(rows: icon, pixel: 1)
                    .opacity(isScrollable ? 1 : 0.35)
            }
            .frame(width: box, height: box)
        }
        .buttonStyle(.plain)
        .disabled(!isScrollable)
    }
}
#endif
