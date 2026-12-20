#if canImport(SwiftUI)
import SwiftUI
import ChessCore
import CoreText
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

// MARK: - Fonts

/// System 7 look: 1-bit black and white, dithered grays, and Chicago everywhere.
enum Retro {
    static let ink = Color.black
    static let paper = Color.white
    static let dimInk = Color(white: 0.55)

    /// Registers the bundled ChicagoFLF (a public-domain Chicago clone). Call once at launch.
    static func registerFonts() {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: "ChicagoFLF", withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }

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

    static let chicagoName = firstAvailableFont(["ChicagoFLF", "Chicago", "Charcoal", "Geneva"])
    static let monoName = firstAvailableFont(["Monaco", "Menlo", "Courier"])

    /// Chicago: menus, titles, buttons, dialogs and the tutor's text, just like System 7.
    static func chicago(_ size: CGFloat = 12) -> Font {
        guard let name = chicagoName else { return .system(size: size, weight: .bold) }
        let font = Font.custom(name, size: size)
        return name == "Geneva" ? font.bold() : font
    }

    static func title(_ size: CGFloat = 12) -> Font { chicago(size) }
    static func body(_ size: CGFloat = 12) -> Font { chicago(size) }

    static func mono(_ size: CGFloat = 10) -> Font {
        monoName.map { .custom($0, size: size) } ?? .system(size: size, design: .monospaced)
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

    /// A tile in which each pattern pixel is one point (a 72 dpi screen), drawn with crisp device pixels.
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

// MARK: - Pixel art

/// Draws ASCII pixel art: '#' black, '.' white, anything else transparent.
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
    /// The tutor: a knight's head.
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

    /// System 7 "Note" alert icon: a face with a speech balloon.
    static let note = [
        "        #####   ",
        "       #.....#  ",
        "      #.#.#.#.# ",
        "      #.......# ",
        "  ####.#.....#  ",
        " #....##.####   ",
        "#.#..#.#.#      ",
        "#......##       ",
        "#.#..#.#        ",
        "#..##..#        ",
        " #....#         ",
        "  ####          ",
        "  #..#          ",
        " #....#         ",
        " ######         ",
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

    /// An open book, for opening lessons.
    static let book = [
        "                ",
        " #####    ##### ",
        "#.....#  #.....#",
        "#.###..##..###.#",
        "#......##......#",
        "#.###..##..###.#",
        "#......##......#",
        "#.###..##..###.#",
        "#......##......#",
        "#.###..##..###.#",
        "#......##......#",
        "#######..#######",
        "       ##       ",
        "                ",
        "                ",
        "                ",
    ]

    /// Menu bar "app" icon: a pawn.
    static let pawn = [
        "    ###     ",
        "   #...#    ",
        "   #...#    ",
        "    #.#     ",
        "   #...#    ",
        "    #.#     ",
        "   #...#    ",
        "  #.....#   ",
        " #########  ",
    ]

    /// System 7 Balloon Help menu icon.
    static let balloon = [
        "   #######   ",
        "  #.......#  ",
        " #...###...# ",
        " #..#...#..# ",
        " #......#..# ",
        " #.....#...# ",
        " #....#....# ",
        "  #.......#  ",
        "   ###.###   ",
        "     #.#     ",
        "     ##      ",
        "     #       ",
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

    static let arrowUp = [
        "     #     ",
        "    #.#    ",
        "   #...#   ",
        "  #.....#  ",
        " #.......# ",
        "####...####",
        "   #...#   ",
        "   #...#   ",
        "   #####   ",
    ]
    static let arrowDown = Array(arrowUp.reversed())

    static let growBox = [
        "#######    ",
        "#.....#    ",
        "#.....#####",
        "#.....#...#",
        "#.....#...#",
        "#######...#",
        "   #......#",
        "   #......#",
        "   ########",
    ]

    static func forTone(_ tone: TutorNote.Tone, kind: TutorNote.Kind) -> [String] {
        if kind == .opening { return book }
        switch tone {
        case .info: return kind == .hint ? note : knight
        case .good: return good
        case .caution: return caution
        case .bad: return stop
        }
    }
}

// MARK: - Controls

/// System 7 push button: rounded rectangle, inverted while pressed; the default button gets a thick ring.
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
            .font(Retro.chicago(12))
            .foregroundColor(inverted ? Retro.paper : (isEnabled ? Retro.ink : Retro.dimInk))
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(minWidth: 58, minHeight: 20)
            .background(RoundedRectangle(cornerRadius: 8).fill(inverted ? Retro.ink : Retro.paper))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isEnabled ? Retro.ink : Retro.dimInk, lineWidth: 1))
            .padding(isDefault ? 4 : 0)
            .overlay {
                if isDefault {
                    RoundedRectangle(cornerRadius: 11).strokeBorder(isEnabled ? Retro.ink : Retro.dimInk, lineWidth: 3)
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
                            p.move(to: CGPoint(x: 1.5, y: 1.5)); p.addLine(to: CGPoint(x: 10.5, y: 10.5))
                            p.move(to: CGPoint(x: 10.5, y: 1.5)); p.addLine(to: CGPoint(x: 1.5, y: 10.5))
                        }
                        .stroke(Retro.ink, lineWidth: 1)
                    }
                }
                .frame(width: 12, height: 12)
                Text(label).font(Retro.chicago(12)).foregroundColor(Retro.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// System 7 group box / divider: a dotted gray rule.
struct DottedDivider: View {
    var body: some View {
        GeometryReader { geo in
            Path { p in
                p.move(to: CGPoint(x: 0, y: 0.5))
                p.addLine(to: CGPoint(x: geo.size.width, y: 0.5))
            }
            .stroke(Retro.ink, style: StrokeStyle(lineWidth: 1, dash: [1, 1]))
        }
        .frame(height: 1)
    }
}

// MARK: - Glossary-linked text

/// Tutor text in which chess terms are dotted-underlined links to the Glossary window.
struct GlossaryText: View {
    let text: String
    var font: Font = Retro.chicago(12)
    @EnvironmentObject private var game: GameModel

    var body: some View {
        Text(attributed)
            .font(font)
            .foregroundColor(Retro.ink)
            .tint(Retro.ink)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme == "glossary", let id = url.host else { return .systemAction }
                game.openGlossary(termID: id)
                return .handled
            })
    }

    private var attributed: AttributedString {
        var result = AttributedString()
        for segment in Glossary.segments(in: text) {
            var part = AttributedString(segment.text)
            if let id = segment.termID, let url = URL(string: "glossary://\(id)") {
                part.link = url
                part.swiftUI.underlineStyle = Text.LineStyle(pattern: .dot, color: Retro.ink)
                part.swiftUI.foregroundColor = Retro.ink
            }
            result += part
        }
        return result
    }
}

// MARK: - Modal dialogs

struct RetroAlertButton: Identifiable {
    let id = UUID()
    let label: String
    var isDefault = false
    var action: () -> Void = {}
}

struct RetroAlertModel: Identifiable {
    let id = UUID()
    var icon: [String] = Icons.note
    var title: String
    var message: String
    var buttons: [RetroAlertButton]
}

/// The System 7 modal dialog frame: thin outer line, white gap, thick inner border.
/// Nothing behind it can be clicked while it is up.
struct RetroDialogFrame<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            Color.white.opacity(0.001).ignoresSafeArea()
            content()
                .padding(20)
                .background(Retro.paper)
                .overlay(Rectangle().strokeBorder(Retro.ink, lineWidth: 3).padding(3))
                .overlay(Rectangle().strokeBorder(Retro.ink, lineWidth: 1))
                .background(Rectangle().fill(Retro.ink).offset(x: 1, y: 1))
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
                        Text(model.title).font(Retro.chicago(12))
                        Text(model.message)
                            .font(Retro.chicago(12))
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

/// "Marching ants" outline.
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
