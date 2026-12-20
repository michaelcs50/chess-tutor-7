#if canImport(SwiftUI)
import SwiftUI
import ChessCore

/// The 1-bit chessboard: white squares and dithered "gray" squares, like a 1991 monochrome screen.
struct BoardView: View {
    @EnvironmentObject private var game: GameModel

    var body: some View {
        GeometryReader { geo in
            let labelSize: CGFloat = 14
            let side = min(geo.size.width, geo.size.height) - labelSize
            let sq = max(8, floor(side / 8))
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    VStack(spacing: 0) {
                        ForEach(0..<8, id: \.self) { row in
                            Text("\(Square.rank(square(row: row, col: 0)) + 1)")
                                .font(Retro.body(10))
                                .frame(width: labelSize, height: sq)
                        }
                    }
                    VStack(spacing: 0) {
                        ForEach(0..<8, id: \.self) { row in
                            HStack(spacing: 0) {
                                ForEach(0..<8, id: \.self) { col in
                                    SquareView(sq: square(row: row, col: col), size: sq)
                                }
                            }
                        }
                    }
                    .overlay(Rectangle().strokeBorder(Retro.ink, lineWidth: 1).padding(-1))
                }
                HStack(spacing: 0) {
                    Color.clear.frame(width: labelSize, height: labelSize)
                    ForEach(0..<8, id: \.self) { col in
                        Text(Square.fileLetter(square(row: 7, col: col)))
                            .font(Retro.body(10))
                            .frame(width: sq, height: labelSize)
                    }
                }
            }
            .foregroundColor(Retro.ink)
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// Board orientation: the player's pieces are always at the bottom.
    private func square(row: Int, col: Int) -> Int {
        game.playerColor == .white ? (7 - row) * 8 + col : row * 8 + (7 - col)
    }
}

struct SquareView: View {
    let sq: Int
    let size: CGFloat
    @EnvironmentObject private var game: GameModel

    var body: some View {
        let piece = game.position[sq]
        let target = game.targets[sq]
        let isHint = game.showsHintOnBoard && (game.hintMove?.from == sq || game.hintMove?.to == sq)
        let isLast = game.lastMove?.from == sq || game.lastMove?.to == sq

        ZStack {
            if Square.isLight(sq) {
                Retro.paper
            } else {
                PatternFill(pattern: .gray25)
            }

            if isLast {
                Rectangle()
                    .strokeBorder(Retro.ink, style: StrokeStyle(lineWidth: 1, dash: [1, 1]))
                    .padding(2)
            }

            if game.checkedKingSquare == sq {
                ZStack {
                    PatternFill(pattern: .gray50)
                    Rectangle().strokeBorder(Retro.ink, lineWidth: 3)
                }
            }

            if let piece {
                PieceGlyph(piece: piece, size: size)
            }

            if let target {
                if game.position.isCapture(target) {
                    Circle().strokeBorder(Retro.paper, lineWidth: 4).padding(2)
                    Circle().strokeBorder(Retro.ink, lineWidth: 2).padding(3)
                } else {
                    Circle()
                        .fill(Retro.ink)
                        .overlay(Circle().strokeBorder(Retro.paper, lineWidth: 1.5))
                        .frame(width: size * 0.28, height: size * 0.28)
                }
            }

            if game.selected == sq {
                // Classic inverted highlight.
                Retro.paper.blendMode(.difference)
            }

            if isHint {
                MarchingAnts(lineWidth: 2).padding(1)
            }
        }
        .compositingGroup()
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .onTapGesture { game.tap(sq) }
    }
}

/// Unicode chess glyphs drawn 1-bit style: white pieces are white-filled outlines,
/// and every piece gets a white halo so it reads on dithered squares.
struct PieceGlyph: View {
    let piece: Piece
    let size: CGFloat

    private static let halo: [(CGFloat, CGFloat)] = [(-1, 0), (1, 0), (0, -1), (0, 1)]

    var body: some View {
        let font = Font.system(size: size * 0.78)
        ZStack {
            ForEach(0..<PieceGlyph.halo.count, id: \.self) { i in
                Text(piece.solidGlyph)
                    .foregroundColor(Retro.paper)
                    .offset(x: PieceGlyph.halo[i].0, y: PieceGlyph.halo[i].1)
            }
            if piece.color == .white {
                Text(piece.solidGlyph).foregroundColor(Retro.paper)
                Text(piece.outlineGlyph).foregroundColor(Retro.ink)
            } else {
                Text(piece.solidGlyph).foregroundColor(Retro.ink)
            }
        }
        .font(font)
        .allowsHitTesting(false)
    }
}

/// Strip under the board: whose turn it is, and the material each side has won.
struct BoardStatusBar: View {
    @EnvironmentObject private var game: GameModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if game.isThinking {
                    PixelIcon(rows: Icons.watch, pixel: 1)
                }
                Text(game.statusText).font(Retro.title(12))
                Spacer()
                Text("Level \(game.level): \(game.levelName)").font(Retro.body(11))
            }
            HStack(spacing: 10) {
                capturedRow(label: "You took:", pieces: game.captured(by: game.playerColor))
                capturedRow(label: "Computer took:", pieces: game.captured(by: game.playerColor.opposite))
            }
        }
        .foregroundColor(Retro.ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    private func capturedRow(label: String, pieces: [Piece]) -> some View {
        HStack(spacing: 2) {
            Text(label).font(Retro.body(10))
            Text(pieces.isEmpty ? "\u{2014}" : pieces.map(\.solidGlyph).joined())
                .font(.system(size: 13))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
#endif
