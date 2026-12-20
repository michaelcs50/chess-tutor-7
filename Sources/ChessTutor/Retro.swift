#if canImport(SwiftUI)
import SwiftUI
import ChessCore
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

// MARK: - Fonts

/// Early-90s Macintosh look: 1-bit black & white, dithered grays, Chicago/Geneva/Monaco type.
enum Retro {
    static let ink = Color.black
    static let paper = Color.white
    static let dimInk = Color(white: 0.55)

    private static func firstAvailableFont(_ names: [String]) -> String? {
        for name in names {
            #if canImport(AppKit)
            if NSFont(name: name, size: 12) != nil { return name }
            #else
            if UIFont(name: name, size: 12) != nil { return name }
            #endif
        }
        return nil
    }

    /// Drop a Chicago-style TTF (e.g. the free "ChicagoFLF") into the app to get the full effect;
    /// otherwise Geneva (which ships with macOS) or the system font is used.
    static let titleFontName = firstAvailableFont(["ChicagoFLF", "Chicago", "Charcoal", "Geneva"])
    static let bodyFontName = firstAvailableFont(["Geneva", "Verdana"])
    static let monoFontName = firstAvailableFont(["Monaco", "Menlo", "Courier"])

    static func title(_ size: CGFloat = 12) -> Font {
        guard let name = titleFontName else { return .system(size: size, weight: .bold) }
        let font = Font.custom(name, size: size)
        return name == "Geneva" ? font.bold() : font
    }

    static func body(_ size: CGFloat = 12) -> Font {
        bodyFontName.map { .custom($0, size: size) } ?? .system(size: size)
    }

    static func mono(_ size: CGFloat = 11) -> Font {
        monoFontName.map { .custom($0, size: size) } ?? .system(size: size, design: .monospaced)
    }
}

// MARK: - Dither patterns

enum DitherPattern: Hashable {
    case gray50, gray25, light

    /// 8x8 1-bit tile; a set bit is a black pixel.
    var rows: [UInt8] {
        switch self {
        case .gray50: return [0xAA, 0x55, 0xAA, 0x55, 0xAA, 0x55, 0xAA, 0x55]
        case .gray25: return [0x88, 0x22, 0x88, 0x22, 0x88, 0x22, 0x88, 0x22]
        case .light: return [0x80, 0x00, 0x08, 0x00, 0x80, 0x00, 0x08, 0x00]
        }
    }
}

enum PatternCache {
    private static var cache: [String: CGImage] = [:]

    /// A tile where every pattern "pixel" is exactly one point (like a 72 dpi screen),
    /// drawn with crisp device pixels at the given scale.
    static func image(_ pattern: DitherPattern, scale: Int) -> CGImage? {
        let key = "\(pattern)-\(scale)"
        if let img = cache[key] { return img }
        let size = 8 * scale
        var pixels = [UInt8](repeating: 255, count: size * size)
        for (y, row) in pattern.rows.enumerated() {
            for x in 0..<8 where row & (0x80 >> UInt8(x)) != 0 {
                for dy in 0..<scale {
                    for dx in 0..<scale {
                        pixels[(y * scale + dy) * size + x * scale + dx] = 0
                    }
                }
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let img = CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 8,
                                bytesPerRow: size, space: CGColorSpaceCreateDeviceGray(),
                                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                                provider: provider, decode: nil, shouldInterpolate: false,
                                intent: .defaultIntent)
        else { return nil }
        cache[key] = img
        return img
    }
}

struct PatternFill: View {
    let pattern: DitherPattern
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let scale = max(1, Int(displayScale.rounded()))
        if let cg = PatternCache.image(pattern, scale: scale) {
            Rectangle().fill(ImagePaint(image: Image(decorative: cg, scale: CGFloat(scale)), scale: 1))
        } else {
            Rectangle().fill(Color.gray)
        }
    }
}

// MARK: - Pixel icons

struct PixelIcon: View {
    let rows: [String]
    var pixel: CGFloat = 2

    var body: some View {
        let width = CGFloat(rows.map(\.count).max() ?? 0) * pixel
        let height = CGFloat(rows.count) * pixel
        Canvas { ctx, _ in
            for (y, row) in rows.enumerated() {
                for (x, ch) in row.enumerated() {
                    let rect = CGRect(x: CGFloat(x) * pixel, y: CGFloat(y) * pixel, width: pixel, height: pixel)
                    if ch == "#" {
                        ctx.fill(Path(rect), with: .color(.black))
                    } else if ch == "." {
                        ctx.fill(Path(rect), with: .color(.white))
                    }
                }
            }
        }
        .frame(width: width, height: height)
    }
}

enum Icons {
    static let knight = [
        "      ##        ",
        "     #..##      ",
        "    #.....##    ",
        "   #..#.....#   ",
        "  #.........#   ",
        " #..........#   ",
        "#...........#   ",
        "#..##.......#   ",
        " ## #.......#   ",
        "    #......#    ",
        "   #.......#    ",
        "  #.........#   ",
        "  ###########   ",
        " #...........#  ",
        " #############  ",
        "                ",
    ]

    static let caution = [
        "       ##       ",
        "      #..#      ",
        "      #..#      ",
        "     #....#     ",
        "     #.##.#     ",
        "    #..##..#    ",
        "    #..##..#    ",
        "   #...##...#   ",
        "   #...##...#   ",
        "  #....##....#  ",
        "  #..........#  ",
        " #.....##.....# ",
        " #.....##.....# ",
        "#..............#",
        "################",
        "                ",
    ]

    static let stop = [
        "     ######     ",
        "    ########    ",
        "   ####..####   ",
        "  #####..#####  ",
        " ######..###### ",
        "#######..#######",
        "#######..#######",
        "#######..#######",
        "#######..#######",
        "################",
        " ######..###### ",
        "  #####..#####  ",
        "   ##########   ",
        "    ########    ",
        "     ######     ",
        "                ",
    ]

    static let good = [
        "################",
        "#..............#",
        "#............#.#",
        "#...........##.#",
        "#..........##..#",
        "#.........##...#",
        "#.#......##....#",
        "#.##....##.....#",
        "#..##..##......#",
        "#...####.......#",
        "#....##........#",
        "#..............#",
        "#..............#",
        "################",
        "                ",
        "                ",
    ]

    static let pawn = [
        "     ###    ",
        "    #...#   ",
        "    #...#   ",
        "     #.#    ",
        "    #...#   ",
        "     #.#    ",
        "    #...#   ",
        "   #.....#  ",
        "  #########  ",
    ]

    static let watch = [
        "   ######   ",
        "  #......#  ",
        " #...#....# ",
        "#....#.....#",
        "#....#.....#",
        "#....####..#",
        "#..........#",
        " #........# ",
        "  #......#  ",
        "   ######   ",
    ]

    static func forTone(_ tone: TutorNote.Tone) -> [String] {
        switch tone {
        case .info: return knight
        case .good: return good
        case .caution: return caution
        case .bad: return stop
        }
    }
}

// MARK: - Windows

struct RetroTitleBar: View {
    let title: String
    var onClose: (() -> Void)? = nil

    var body: some View {
        ZStack {
            VStack(spacing: 1) {
                ForEach(0..<6, id: \.self) { _ in
                    Rectangle().fill(Retro.ink).frame(height: 1)
                }
            }
            .padding(.horizontal, 2)
            HStack {
                if let onClose {
                    Button(action: onClose) {
                        Rectangle()
                            .fill(Retro.paper)
                            .frame(width: 11, height: 11)
                            .overlay(Rectangle().strokeBorder(Retro.ink, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 2)
                    .background(Retro.paper)
                }
                Spacer()
            }
            .padding(.leading, 8)
            Text(title)
                .font(Retro.title(12))
                .foregroundColor(Retro.ink)
                .lineLimit(1)
                .padding(.horizontal, 6)
                .background(Retro.paper)
        }
        .frame(height: 19)
        .background(Retro.paper)
    }
}

/// A System 7-style document window: pinstriped title bar, 1-pixel frame, hard drop shadow.
struct RetroWindow<Content: View>: View {
    let title: String
    var onClose: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            RetroTitleBar(title: title, onClose: onClose)
            Rectangle().fill(Retro.ink).frame(height: 1)
            content()
        }
        .background(Retro.paper)
        .overlay(Rectangle().strokeBorder(Retro.ink, lineWidth: 1))
        .background(Rectangle().fill(Retro.ink).offset(x: 2, y: 2))
    }
}

// MARK: - Controls

struct RetroButtonStyle: ButtonStyle {
    var isDefault = false

    func makeBody(configuration: Configuration) -> some View {
        RetroButtonBody(label: configuration.label, isPressed: configuration.isPressed, isDefault: isDefault)
    }
}

private struct RetroButtonBody<Label: View>: View {
    let label: Label
    let isPressed: Bool
    let isDefault: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let inverted = isPressed && isEnabled
        label
            .font(Retro.title(12))
            .foregroundColor(inverted ? Retro.paper : (isEnabled ? Retro.ink : Retro.dimInk))
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .frame(minWidth: 58)
            .background(RoundedRectangle(cornerRadius: 6).fill(inverted ? Retro.ink : Retro.paper))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(isEnabled ? Retro.ink : Retro.dimInk, lineWidth: 1))
            .padding(isDefault ? 4 : 0)
            .overlay {
                if isDefault {
                    RoundedRectangle(cornerRadius: 9).strokeBorder(isEnabled ? Retro.ink : Retro.dimInk, lineWidth: 3)
                }
            }
            .contentShape(Rectangle())
    }
}

struct RetroCheckbox: View {
    let label: String
    @Binding var isOn: Bool

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack(spacing: 6) {
                ZStack {
                    Rectangle().fill(Retro.paper)
                    Rectangle().strokeBorder(Retro.ink, lineWidth: 1)
                    if isOn {
                        Path { p in
                            p.move(to: CGPoint(x: 2, y: 2)); p.addLine(to: CGPoint(x: 10, y: 10))
                            p.move(to: CGPoint(x: 10, y: 2)); p.addLine(to: CGPoint(x: 2, y: 10))
                        }
                        .stroke(Retro.ink, lineWidth: 1)
                    }
                }
                .frame(width: 12, height: 12)
                Text(label).font(Retro.body(12)).foregroundColor(Retro.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Modal alerts

struct RetroAlertButton: Identifiable {
    let id = UUID()
    let label: String
    var isDefault = false
    var action: () -> Void = {}
}

struct RetroAlertModel: Identifiable {
    let id = UUID()
    var icon: [String] = Icons.knight
    var title: String
    var message: String
    var buttons: [RetroAlertButton]
}

/// The classic double-bordered modal dialog. Nothing behind it can be clicked while it's up.
struct RetroDialogFrame<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            Color.white.opacity(0.001).ignoresSafeArea() // swallow clicks behind the modal
            content()
                .padding(20)
                .background(Retro.paper)
                .overlay(Rectangle().strokeBorder(Retro.ink, lineWidth: 3).padding(3))
                .overlay(Rectangle().strokeBorder(Retro.ink, lineWidth: 1))
                .background(Rectangle().fill(Retro.ink).offset(x: 2, y: 2))
                .padding(20)
        }
    }
}

struct RetroAlertView: View {
    let model: RetroAlertModel
    let dismiss: () -> Void

    var body: some View {
        RetroDialogFrame {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 16) {
                    PixelIcon(rows: model.icon, pixel: 2)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(model.title).font(Retro.title(13))
                        Text(model.message)
                            .font(Retro.body(12))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack(spacing: 10) {
                    Spacer()
                    ForEach(model.buttons) { b in
                        Button(b.label) {
                            dismiss()
                            b.action()
                        }
                        .buttonStyle(RetroButtonStyle(isDefault: b.isDefault))
                        .keyboardShortcut(b.isDefault ? .defaultAction : nil)
                    }
                }
            }
            .foregroundColor(Retro.ink)
            .frame(maxWidth: 440)
        }
    }
}

/// "Marching ants" selection outline, as seen in every early paint program.
struct MarchingAnts: View {
    var lineWidth: CGFloat = 2

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12.0, paused: false)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let phase = CGFloat((t * 10).truncatingRemainder(dividingBy: 8))
            ZStack {
                Rectangle().strokeBorder(Retro.paper, lineWidth: lineWidth)
                Rectangle().strokeBorder(Retro.ink, style: StrokeStyle(lineWidth: lineWidth, dash: [4, 4], dashPhase: phase))
            }
        }
        .allowsHitTesting(false)
    }
}
#endif
