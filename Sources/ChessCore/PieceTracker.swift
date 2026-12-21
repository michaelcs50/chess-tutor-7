import Foundation

/// How a piece travelled on its most recent move.
public enum PieceTravel: Hashable, Sendable {
    /// Glides in a straight line.
    case slide
    /// Hops over whatever is in the way (knights, and the rook when castling).
    case jump
}

/// A piece with a stable identity, so the board can animate it from square to square.
public struct TrackedPiece: Identifiable, Hashable, Sendable {
    public let id: Int
    public var piece: Piece
    public var square: Int
    /// How it got to `square`; nil if it hasn't moved since the board was set up.
    public var travel: PieceTravel?
    /// The square it came from on that move.
    public var from: Int?
    /// Captured this move: still shown on its square until the capturing piece lands.
    public var isCaptured: Bool

    public init(id: Int, piece: Piece, square: Int, travel: PieceTravel? = nil, isCaptured: Bool = false) {
        self.id = id
        self.piece = piece
        self.square = square
        self.travel = travel
        self.isCaptured = isCaptured
    }
}

/// Follows every piece through a game, giving each one an identity that survives its moves.
/// - A captured piece (including one taken en passant) is marked `isCaptured` until `removeCaptured()`.
/// - In castling the rook keeps its identity and jumps over the king.
/// - A promoted pawn keeps its identity and becomes the new piece.
public struct PieceTracker: Sendable {
    public private(set) var pieces: [TrackedPiece] = []
    private var nextID = 0

    public init(position: Position) {
        reset(to: position)
    }

    /// Sets up the pieces from scratch (new game, take back). Identities are never reused.
    public mutating func reset(to position: Position) {
        pieces = []
        for sq in 0..<64 {
            if let p = position.board[sq] {
                pieces.append(TrackedPiece(id: nextID, piece: p, square: sq))
                nextID += 1
            }
        }
    }

    /// The piece standing on `sq` (ignoring ones already captured).
    public func piece(on sq: Int) -> TrackedPiece? {
        pieces.first { $0.square == sq && !$0.isCaptured }
    }

    /// The travel style for a move made in `position`.
    public static func travel(for m: Move, in position: Position) -> PieceTravel {
        position.board[m.from]?.kind == .knight ? .jump : .slide
    }

    /// Plays `m`, made in `position` (the position before the move).
    /// Returns the square of a captured piece, if any.
    @discardableResult
    public mutating func apply(_ m: Move, in position: Position) -> Int? {
        removeCaptured()
        guard let mover = position.board[m.from],
              let moverIndex = pieces.firstIndex(where: { $0.square == m.from }) else {
            reset(to: position.making(m))
            return nil
        }

        var capturedSquare: Int?
        if position.isCapture(m) {
            let victimSquare = position.isEnPassant(m) ? m.to - 8 * mover.color.forward : m.to
            if let v = pieces.firstIndex(where: { $0.square == victimSquare }) {
                pieces[v].isCaptured = true
                capturedSquare = victimSquare
            }
        }

        var moved: Set<Int> = [pieces[moverIndex].id]
        pieces[moverIndex].from = m.from
        pieces[moverIndex].square = m.to
        pieces[moverIndex].travel = PieceTracker.travel(for: m, in: position)
        if let promo = m.promotion {
            pieces[moverIndex].piece = Piece(promo, mover.color)
        }

        if position.isCastle(m) {
            let kingside = m.to > m.from
            let rookFrom = kingside ? m.from + 3 : m.from - 4
            let rookTo = kingside ? m.from + 1 : m.from - 1
            if let r = pieces.firstIndex(where: { $0.square == rookFrom && !$0.isCaptured }) {
                pieces[r].from = rookFrom
                pieces[r].square = rookTo
                pieces[r].travel = .jump
                moved.insert(pieces[r].id)
            }
        }

        // Only the pieces that moved this turn keep a travel style.
        for i in pieces.indices where !moved.contains(pieces[i].id) {
            pieces[i].travel = nil
            pieces[i].from = nil
        }
        return capturedSquare
    }

    /// Drops pieces captured on the last move.
    public mutating func removeCaptured() {
        pieces.removeAll { $0.isCaptured }
    }

    /// The board the tracked pieces describe (captured pieces excluded).
    public var board: [Piece?] {
        var b = [Piece?](repeating: nil, count: 64)
        for p in pieces where !p.isCaptured { b[p.square] = p.piece }
        return b
    }
}
