#if canImport(SwiftUI)
import SwiftUI

struct RetroMenuItem: Identifiable {
    let id = UUID()
    var title: String = ""
    var shortcut: String? = nil
    var isEnabled = true
    var isChecked = false
    var isSeparator = false
    var action: () -> Void = {}

    static var separator: RetroMenuItem { RetroMenuItem(isSeparator: true) }
}

struct RetroMenu: Identifiable {
    let id: String
    var title: String? = nil
    var icon: [String]? = nil
    var items: [RetroMenuItem]
}

struct MenuTitleFramesKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

/// The System 7 menu bar. Click a title to pull its menu down; while one is open,
/// moving onto another title switches menus, as on the real thing.
struct RetroMenuBar: View {
    let leading: [RetroMenu]
    let trailing: [RetroMenu]
    @Binding var openMenu: String?
    let coordinateSpace: String

    var body: some View {
        HStack(spacing: 0) {
            ForEach(leading) { title(for: $0) }
            Spacer(minLength: 0)
            ForEach(trailing) { title(for: $0) }
        }
        .padding(.horizontal, 8)
        .frame(height: 20)
        .background(Retro.paper)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Retro.ink).frame(height: 1)
        }
    }

    private func title(for menu: RetroMenu) -> some View {
        let isOpen = openMenu == menu.id
        return Group {
            if let icon = menu.icon {
                PixelIcon(rows: icon, pixel: 1)
                    .colorInvert(isOpen)
            } else {
                Text(menu.title ?? "")
                    .font(Retro.chicago(12))
                    .foregroundColor(isOpen ? Retro.paper : Retro.ink)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 19)
        .background(isOpen ? Retro.ink : Retro.paper)
        .contentShape(Rectangle())
        .background(GeometryReader { g in
            Color.clear.preference(key: MenuTitleFramesKey.self, value: [menu.id: g.frame(in: .named(coordinateSpace))])
        })
        .onTapGesture { openMenu = isOpen ? nil : menu.id }
        .onHover { inside in
            if inside, openMenu != nil, openMenu != menu.id { openMenu = menu.id }
        }
    }
}

private extension View {
    @ViewBuilder
    func colorInvert(_ on: Bool) -> some View {
        if on { self.colorInvert() } else { self }
    }
}

/// A pulled-down menu: white box, 1-pixel border and shadow, inverted highlight, gray dotted separators.
struct RetroMenuDropdown: View {
    let menu: RetroMenu
    let close: () -> Void
    @State private var hovered: UUID? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(menu.items) { item in
                if item.isSeparator {
                    DottedDivider()
                        .opacity(0.5)
                        .padding(.vertical, 3)
                } else {
                    row(item)
                }
            }
        }
        .padding(.vertical, 2)
        .fixedSize()
        .background(Retro.paper)
        .overlay(Rectangle().strokeBorder(Retro.ink, lineWidth: 1))
        .background(Rectangle().fill(Retro.ink).offset(x: 1, y: 1))
    }

    private func row(_ item: RetroMenuItem) -> some View {
        let highlighted = hovered == item.id && item.isEnabled
        let color = highlighted ? Retro.paper : (item.isEnabled ? Retro.ink : Retro.dimInk)
        return HStack(spacing: 0) {
            Text(item.isChecked ? "\u{2713}" : " ")
                .frame(width: 16, alignment: .center)
            Text(item.title)
            Spacer(minLength: 24)
            if let shortcut = item.shortcut {
                Text(shortcut)
            }
        }
        .font(Retro.chicago(12))
        .foregroundColor(color)
        .padding(.trailing, 12)
        .frame(minWidth: 180, minHeight: 18, alignment: .leading)
        .background(highlighted ? Retro.ink : Retro.paper)
        .contentShape(Rectangle())
        .onHover { inside in
            if inside { hovered = item.id } else if hovered == item.id { hovered = nil }
        }
        .onTapGesture {
            guard item.isEnabled else { return }
            close()
            item.action()
        }
    }
}
#endif
