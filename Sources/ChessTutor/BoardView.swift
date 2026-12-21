#if canImport(SwiftUI)
import SwiftUI
import ChessCore

/// The 1-bit chessboard: white squares and dithered gray squares, with pixel-art pieces that
/// slide from square to square (knights, and the castling rook, hop).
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
                                .font(Retro.chicago(10))
                                .frame(width: labelSize, height: sq)
                        }
                    }
                    ZStack(alignment: .topLeading) {
                        grid(size: sq) { SquareView(sq: $0, size: sq) }
                        PiecesLayer(size: sq, point: { point(for: $0, size: sq) })
                        grid(size: sq) { SquareMarks(sq: $0, size: sq) }
                            .allowsHitTesting(false)
                    }
                    .frame(width: sq * 8, height: sq * 8)
                    .compositingGroup()
                    .overlay(Rectangle().strokeBorder(Retro.ink, lineWidth: 1).padding(-1))
                }
                HStack(spacing: 0) {
                    Color.clear.frame(width: labelSize, height: labelSize)
                    ForEach(0..<8, id: \.self) { col in
                        Text(Square.fileLetter(square(row: 7, col: col)))
                            .font(Retro.chicago(10))
                            .frame(width: sq, height: labelSize)
                    }
                }
            }
            .foregroundColor(Retro.ink)
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func grid<Cell: View>(size: CGFloat, @ViewBuilder cell: @escaping (Int) -> Cell) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<8, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { col in
                        cell(square(row: row, col: col))
                    }
                }
            }
        }
    }

    /// Board orientation: the player's pieces are always at the bottom.
    private func square(row: Int, col: Int) -> Int {
        game.playerColor == .white ? (7 - row) * 8 + col : row * 8 + (7 - col)
    }

    /// Top-left corner of a square, in board coordinates.
    private func point(for sq: Int, size: CGFloat) -> CGPoint {
        let file = Square.file(sq), rank = Square.rank(sq)
        let col = game.playerColor == .white ? file : 7 - file
        let row = game.playerColor == .white ? 7 - rank : rank
        return CGPoint(x: CGFloat(col) * size, y: CGFloat(row) * size)
    }
}

/// A square's background: light or dithered, the last move's dotted box, and the check highlight.
/// It also takes the clicks.
struct SquareView: View {
    let sq: Int
    let size: CGFloat
    @EnvironmentObject private var game: GameModel

    var body: some View {
        let last = game.displayedLastMove
        let isLast = last?.from == sq || last?.to == sq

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
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .onTapGesture { game.tap(sq) }
    }
}

/// Drawn above the pieces: legal-move dots and rings, the inverted selection, and the hint's marching ants.
struct SquareMarks: View {
    let sq: Int
    let size: CGFloat
    @EnvironmentObject private var game: GameModel

    var body: some View {
        let target = game.targets[sq]
        let hint = game.displayedHintMove
        let isHint = hint?.from == sq || hint?.to == sq

        ZStack {
            Color.clear

            if let target {
                if game.position.isCapture(target) {
                    Circle().strokeBorder(Retro.paper, lineWidth: 4).padding(2)
                    Circle().strokeBorder(Retro.ink, lineWidth: 2).padding(3)
                } else {
                    Circle()
                        .fill(Retro.ink)
                        .overlay(Circle().strokeBorder(Retro.paper, lineWidth: 1.5))
                        .frame(width: size * 0.26, height: size * 0.26)
                }
            }

            if game.selected == sq {
                // Classic inverted highlight: inverts the square and the piece standing on it.
                Retro.paper.blendMode(.difference)
            }

            if isHint {
                MarchingAnts(lineWidth: 2).padding(1)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Every piece, drawn once and moved with an animation rather than redrawn on each square.
struct PiecesLayer: View {
    let size: CGFloat
    let point: (Int) -> CGPoint
    @EnvironmentObject private var game: GameModel

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(game.displayedPieces) { p in
                PixelPiece(piece: p.piece, size: size)
                    .frame(width: size, height: size)
                    .modifier(PieceGlide(
                        position: point(p.square),
                        from: p.from.map(point) ?? point(p.square),
                        lift: p.travel == .jump ? size * 0.6 : 0,
                        size: size
                    ))
                    .zIndex(p.isCaptured ? 0 : (p.travel != nil ? 2 : 1))
            }
            if let flash = game.captureFlash {
                ZoomRects(size: size)
                    .frame(width: size, height: size)
                    .offset(x: point(flash.square).x, y: point(flash.square).y)
                    .id(flash.id)
                    .zIndex(3)
            }
        }
        .frame(width: size * 8, height: size * 8, alignment: .topLeading)
        // Review shows a different position: swap the pieces in without animating them across.
        .id(game.reviewPly.map { "review-\($0)" } ?? "live")
        .allowsHitTesting(false)
    }
}

/// Places a piece at `position`. While SwiftUI animates `position`, a jumping piece follows an arc
/// of height `lift` and grows a little at the top of its hop. Positions stay on whole points so
/// the pixel art stays crisp.
struct PieceGlide: GeometryEffect {
    /// Animated: where the piece is drawn right now.
    var position: CGPoint
    /// Not animated (these take their new values at once): the trip's start and end.
    let from: CGPoint
    let to: CGPoint
    let lift: CGFloat
    let size: CGFloat

    init(position: CGPoint, from: CGPoint, lift: CGFloat, size: CGFloat) {
        self.position = position
        self.from = from
        self.to = position
        self.lift = lift
        self.size = size
    }

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(position.x, position.y) }
        set { position = CGPoint(x: newValue.first, y: newValue.second) }
    }

    func effectValue(size _: CGSize) -> ProjectionTransform {
        var y = position.y
        var scale: CGFloat = 1
        let span = hypot(to.x - from.x, to.y - from.y)
        if lift > 0, span > 0 {
            // How far along the trip the piece is: 0 at `from`, 1 when it lands.
            let t = min(1, hypot(position.x - from.x, position.y - from.y) / span)
            let arc = 4 * t * (1 - t)
            y -= lift * arc
            scale = 1 + 0.12 * arc
        }
        let half = size / 2
        let transform = CGAffineTransform(translationX: position.x.rounded() + half, y: y.rounded() + half)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -half, y: -half)
        return ProjectionTransform(transform)
    }
}

/// The System 7 "zoom rects": a few dotted rectangles that spring outward and vanish.
struct ZoomRects: View {
    let size: CGFloat
    @State private var grown = false

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                Rectangle()
                    .strokeBorder(Retro.ink, style: StrokeStyle(lineWidth: 1, dash: [2, 1]))
                    .scaleEffect(grown ? 1.0 - CGFloat(i) * 0.25 : 0.15)
            }
        }
        .opacity(grown ? 0 : 1)
        .onAppear {
            withAnimation(.easeOut(duration: 0.25)) { grown = true }
        }
    }
}

/// Strip under the board: whose turn it is, the opening's name, and the material each side has won.
struct BoardStatusBar: View {
    @EnvironmentObject private var game: GameModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if game.isThinking {
                    PixelIcon(rows: Icons.watch, pixel: 1)
                }
                Text(game.statusText).font(Retro.chicago(12))
                Spacer()
                Text("Level \(game.level): \(game.levelName)").font(Retro.chicago(10))
            }
            HStack(spacing: 6) {
                PixelIcon(rows: Icons.book, pixel: 1)
                Text(game.openingName.map { "Opening: \($0)" } ?? "Opening: \u{2014}")
                    .font(Retro.chicago(10))
                    .lineLimit(1)
                if game.practice != nil {
                    Text("(lesson)").font(Retro.chicago(10)).foregroundColor(Retro.dimInk)
                }
                Spacer(minLength: 0)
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
        HStack(spacing: 0) {
            Text(label).font(Retro.chicago(10)).padding(.trailing, 3)
            if pieces.isEmpty {
                Text("\u{2014}").font(Retro.chicago(10))
            }
            ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in
                PixelPiece(piece: piece, size: 16)
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
#endif
