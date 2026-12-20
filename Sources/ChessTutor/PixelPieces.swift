#if canImport(SwiftUI)
import SwiftUI
import ChessCore

/// 16x16 1-bit chess piece sprites, drawn the way early Mac games did.
/// '#' outline, '.' body (white for White, black for Black), 'o' detail (the opposite color).
/// A one-pixel white halo is added so pieces stay readable on dithered squares.
enum PieceSprites {
    static func rows(_ kind: PieceKind) -> [String] {
        switch kind {
        case .pawn: return [
            "                ",
            "                ",
            "                ",
            "      ####      ",
            "     #....#     ",
            "     #....#     ",
            "      #..#      ",
            "     #....#     ",
            "      #..#      ",
            "      #..#      ",
            "     #....#     ",
            "    #......#    ",
            "   #........#   ",
            "   ##########   ",
            "                ",
            "                ",
        ]
        case .knight: return [
            "                ",
            "      # #       ",
            "     #.#.#      ",
            "    #......#    ",
            "   #..o.....#   ",
            "  #..........#  ",
            "  #.....#....#  ",
            "   ####.#....#  ",
            "      #.....#   ",
            "     #......#   ",
            "    #.......#   ",
            "    #........#  ",
            "   #..........# ",
            "   ############ ",
            "                ",
            "                ",
        ]
        case .bishop: return [
            "                ",
            "       ##       ",
            "      #..#      ",
            "      #..#      ",
            "     #..o.#     ",
            "    #..o...#    ",
            "    #.o....#    ",
            "    #......#    ",
            "     #....#     ",
            "      #..#      ",
            "     ######     ",
            "     #....#     ",
            "    #......#    ",
            "   ##########   ",
            "                ",
            "                ",
        ]
        case .rook: return [
            "                ",
            "  ### #### ###  ",
            "  #.# #..# #.#  ",
            "  #.###..###.#  ",
            "  #..........#  ",
            "   #oooooooo#   ",
            "    #......#    ",
            "    #......#    ",
            "    #......#    ",
            "    #......#    ",
            "    #......#    ",
            "   #oooooooo#   ",
            "  #..........#  ",
            "  ############  ",
            "                ",
            "                ",
        ]
        case .queen: return [
            "                ",
            "  #    ##    #  ",
            " #.#  #..#  #.# ",
            "  #.# #..# #.#  ",
            "  #..##..##..#  ",
            "  #..........#  ",
            "   #........#   ",
            "   #oooooooo#   ",
            "    #......#    ",
            "    #......#    ",
            "   #........#   ",
            "   #oooooooo#   ",
            "  #..........#  ",
            "  ############  ",
            "                ",
            "                ",
        ]
        case .king: return [
            "       ##       ",
            "     ######     ",
            "       ##       ",
            "   ##  ##  ##   ",
            "  #..#.##.#..#  ",
            "  #...#..#...#  ",
            "  #..........#  ",
            "   #........#   ",
            "   #oooooooo#   ",
            "    #......#    ",
            "    #......#    ",
            "   #........#   ",
            "   #oooooooo#   ",
            "  #..........#  ",
            "  ############  ",
            "                ",
        ]
        }
    }

    struct Pixel { let x: Int; let y: Int; let black: Bool }

    private static var cache: [Piece: [Pixel]] = [:]

    static func pixels(_ piece: Piece) -> [Pixel] {
        if let p = cache[piece] { return p }
        let grid = rows(piece.kind).map { Array($0) }
        let h = grid.count, w = grid.map(\.count).max() ?? 16
        func at(_ x: Int, _ y: Int) -> Character {
            guard y >= 0, y < h, x >= 0, x < grid[y].count else { return " " }
            return grid[y][x]
        }
        var out: [Pixel] = []
        // Halo first, so the sprite draws on top.
        for y in -1...h {
            for x in -1...w where at(x, y) == " " {
                var near = false
                for dy in -1...1 { for dx in -1...1 where at(x + dx, y + dy) != " " { near = true } }
                if near { out.append(Pixel(x: x, y: y, black: false)) }
            }
        }
        let white = piece.color == .white
        for y in 0..<h {
            for x in 0..<w {
                switch at(x, y) {
                case "#": out.append(Pixel(x: x, y: y, black: true))
                case ".": out.append(Pixel(x: x, y: y, black: !white))
                case "o": out.append(Pixel(x: x, y: y, black: white))
                default: break
                }
            }
        }
        cache[piece] = out
        return out
    }
}

struct PixelPiece: View {
    let piece: Piece
    let size: CGFloat

    var body: some View {
        // Whole-point pixels keep the art crisp.
        let px = max(1, floor(size * 0.92 / 17))
        Canvas { ctx, canvas in
            let ox = floor((canvas.width - 16 * px) / 2)
            let oy = floor((canvas.height - 16 * px) / 2)
            for p in PieceSprites.pixels(piece) {
                let rect = CGRect(x: ox + CGFloat(p.x) * px, y: oy + CGFloat(p.y) * px, width: px, height: px)
                ctx.fill(Path(rect), with: .color(p.black ? .black : .white))
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }
}
#endif
