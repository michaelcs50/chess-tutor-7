import Foundation

/// A complete chess position with full rules: legal move generation, check,
/// castling, en passant, promotion, and algebraic notation.
public struct Position: Hashable, Sendable {
    public var board: [Piece?]
    public var sideToMove: PieceColor
    public var castling: CastlingRights
    /// The square a pawn may capture onto en passant, if any.
    public var enPassant: Int?
    public var halfmoveClock: Int
    public var fullmoveNumber: Int

    public static let startFEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
    public static let standard = Position(fen: startFEN)!

    public subscript(_ sq: Int) -> Piece? { board[sq] }

    // MARK: FEN

    public init?(fen: String) {
        let parts = fen.split(separator: " ").map(String.init)
        guard parts.count >= 2 else { return nil }
        var board = [Piece?](repeating: nil, count: 64)
        let rows = parts[0].split(separator: "/")
        guard rows.count == 8 else { return nil }
        for (i, row) in rows.enumerated() {
            let rank = 7 - i
            var file = 0
            for ch in row {
                if let n = ch.wholeNumberValue {
                    file += n
                } else {
                    guard let p = Piece(fen: ch), let sq = Square.index(file: file, rank: rank) else { return nil }
                    board[sq] = p
                    file += 1
                }
            }
            guard file == 8 else { return nil }
        }
        self.board = board
        self.sideToMove = parts[1] == "b" ? .black : .white
        var rights: CastlingRights = []
        if parts.count > 2 {
            if parts[2].contains("K") { rights.insert(.whiteKingside) }
            if parts[2].contains("Q") { rights.insert(.whiteQueenside) }
            if parts[2].contains("k") { rights.insert(.blackKingside) }
            if parts[2].contains("q") { rights.insert(.blackQueenside) }
        }
        self.castling = rights
        self.enPassant = parts.count > 3 ? Square.parse(parts[3]) : nil
        self.halfmoveClock = parts.count > 4 ? Int(parts[4]) ?? 0 : 0
        self.fullmoveNumber = parts.count > 5 ? Int(parts[5]) ?? 1 : 1
    }

    public var fen: String {
        var rows: [String] = []
        for rank in stride(from: 7, through: 0, by: -1) {
            var row = ""
            var empty = 0
            for file in 0..<8 {
                if let p = board[rank * 8 + file] {
                    if empty > 0 { row += "\(empty)"; empty = 0 }
                    row.append(p.fenCharacter)
                } else {
                    empty += 1
                }
            }
            if empty > 0 { row += "\(empty)" }
            rows.append(row)
        }
        var c = ""
        if castling.contains(.whiteKingside) { c += "K" }
        if castling.contains(.whiteQueenside) { c += "Q" }
        if castling.contains(.blackKingside) { c += "k" }
        if castling.contains(.blackQueenside) { c += "q" }
        if c.isEmpty { c = "-" }
        let ep = enPassant.map(Square.name) ?? "-"
        return "\(rows.joined(separator: "/")) \(sideToMove == .white ? "w" : "b") \(c) \(ep) \(halfmoveClock) \(fullmoveNumber)"
    }

    /// Key used for threefold-repetition detection.
    public var repetitionKey: String {
        let f = fen.split(separator: " ")
        return f[0...3].joined(separator: " ")
    }

    // MARK: Geometry tables

    static let knightTargets: [[Int]] = (0..<64).map { sq in
        [(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)].compactMap {
            Square.index(file: Square.file(sq) + $0.0, rank: Square.rank(sq) + $0.1)
        }
    }

    static let kingTargets: [[Int]] = (0..<64).map { sq in
        [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)].compactMap {
            Square.index(file: Square.file(sq) + $0.0, rank: Square.rank(sq) + $0.1)
        }
    }

    /// Directions 0...3 are orthogonal (rook), 4...7 diagonal (bishop).
    static let directions: [(Int, Int)] = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)]

    /// rays[dir][sq] = squares from sq outward in that direction.
    static let rays: [[[Int]]] = directions.map { d in
        (0..<64).map { sq in
            var out: [Int] = []
            var f = Square.file(sq) + d.0, r = Square.rank(sq) + d.1
            while let s = Square.index(file: f, rank: r) {
                out.append(s)
                f += d.0; r += d.1
            }
            return out
        }
    }

    static func directionIndices(for kind: PieceKind) -> Range<Int> {
        switch kind {
        case .rook: return 0..<4
        case .bishop: return 4..<8
        default: return 0..<8
        }
    }

    // MARK: Attacks

    public func kingSquare(_ color: PieceColor) -> Int? {
        board.firstIndex { $0 == Piece(.king, color) }
    }

    public func isInCheck(_ color: PieceColor) -> Bool {
        guard let k = kingSquare(color) else { return false }
        return isAttacked(k, by: color.opposite)
    }

    public var inCheck: Bool { isInCheck(sideToMove) }

    /// Is `sq` attacked by any piece of `color`?
    public func isAttacked(_ sq: Int, by color: PieceColor) -> Bool {
        // Pawns: a pawn of `color` attacks sq from one rank "behind" it.
        let pr = Square.rank(sq) - color.forward
        for df in [-1, 1] {
            if let s = Square.index(file: Square.file(sq) + df, rank: pr), board[s] == Piece(.pawn, color) { return true }
        }
        for s in Position.knightTargets[sq] where board[s] == Piece(.knight, color) { return true }
        for s in Position.kingTargets[sq] where board[s] == Piece(.king, color) { return true }
        for dir in 0..<8 {
            for s in Position.rays[dir][sq] {
                guard let p = board[s] else { continue }
                if p.color == color {
                    if p.kind == .queen { return true }
                    if dir < 4 && p.kind == .rook { return true }
                    if dir >= 4 && p.kind == .bishop { return true }
                }
                break
            }
        }
        return false
    }

    /// Squares of all pieces of `color` that attack `sq`.
    public func attackers(of sq: Int, by color: PieceColor) -> [Int] {
        var out: [Int] = []
        let pr = Square.rank(sq) - color.forward
        for df in [-1, 1] {
            if let s = Square.index(file: Square.file(sq) + df, rank: pr), board[s] == Piece(.pawn, color) { out.append(s) }
        }
        for s in Position.knightTargets[sq] where board[s] == Piece(.knight, color) { out.append(s) }
        for s in Position.kingTargets[sq] where board[s] == Piece(.king, color) { out.append(s) }
        for dir in 0..<8 {
            for s in Position.rays[dir][sq] {
                guard let p = board[s] else { continue }
                if p.color == color {
                    if p.kind == .queen || (dir < 4 && p.kind == .rook) || (dir >= 4 && p.kind == .bishop) {
                        out.append(s)
                    }
                }
                break
            }
        }
        return out
    }

    /// Squares the piece on `sq` attacks (controls), regardless of what stands there.
    public func attackedSquares(from sq: Int) -> [Int] {
        guard let p = board[sq] else { return [] }
        switch p.kind {
        case .pawn:
            return [-1, 1].compactMap { Square.index(file: Square.file(sq) + $0, rank: Square.rank(sq) + p.color.forward) }
        case .knight:
            return Position.knightTargets[sq]
        case .king:
            return Position.kingTargets[sq]
        default:
            var out: [Int] = []
            for dir in Position.directionIndices(for: p.kind) {
                for s in Position.rays[dir][sq] {
                    out.append(s)
                    if board[s] != nil { break }
                }
            }
            return out
        }
    }

    // MARK: Move generation

    /// All moves that follow the movement rules, ignoring whether they leave the king in check.
    public func pseudoLegalMoves(capturesOnly: Bool = false) -> [Move] {
        var moves: [Move] = []
        moves.reserveCapacity(48)
        let us = sideToMove
        for sq in 0..<64 {
            guard let p = board[sq], p.color == us else { continue }
            switch p.kind {
            case .pawn:
                addPawnMoves(from: sq, color: us, capturesOnly: capturesOnly, into: &moves)
            case .knight, .king:
                let targets = p.kind == .knight ? Position.knightTargets[sq] : Position.kingTargets[sq]
                for t in targets {
                    if let q = board[t] {
                        if q.color != us { moves.append(Move(from: sq, to: t)) }
                    } else if !capturesOnly {
                        moves.append(Move(from: sq, to: t))
                    }
                }
                if p.kind == .king && !capturesOnly { addCastling(from: sq, color: us, into: &moves) }
            default:
                for dir in Position.directionIndices(for: p.kind) {
                    for t in Position.rays[dir][sq] {
                        if let q = board[t] {
                            if q.color != us { moves.append(Move(from: sq, to: t)) }
                            break
                        }
                        if !capturesOnly { moves.append(Move(from: sq, to: t)) }
                    }
                }
            }
        }
        return moves
    }

    private func addPawnMoves(from sq: Int, color: PieceColor, capturesOnly: Bool, into moves: inout [Move]) {
        let f = Square.file(sq), r = Square.rank(sq)
        let fwd = color.forward
        func add(_ to: Int) {
            if Square.rank(to) == color.promotionRank {
                for k in [PieceKind.queen, .rook, .bishop, .knight] { moves.append(Move(from: sq, to: to, promotion: k)) }
            } else {
                moves.append(Move(from: sq, to: to))
            }
        }
        if let one = Square.index(file: f, rank: r + fwd), board[one] == nil {
            // Pushes to the last rank count as "tactical" for quiescence search.
            if !capturesOnly || Square.rank(one) == color.promotionRank { add(one) }
            let startRank = color == .white ? 1 : 6
            if !capturesOnly, r == startRank, let two = Square.index(file: f, rank: r + 2 * fwd), board[two] == nil {
                moves.append(Move(from: sq, to: two))
            }
        }
        for df in [-1, 1] {
            guard let t = Square.index(file: f + df, rank: r + fwd) else { continue }
            if let q = board[t], q.color != color {
                add(t)
            } else if t == enPassant {
                moves.append(Move(from: sq, to: t))
            }
        }
    }

    private func addCastling(from sq: Int, color: PieceColor, into moves: inout [Move]) {
        let home = color == .white ? 4 : 60
        guard sq == home else { return }
        let them = color.opposite
        let ks: CastlingRights = color == .white ? .whiteKingside : .blackKingside
        let qs: CastlingRights = color == .white ? .whiteQueenside : .blackQueenside
        if castling.contains(ks), board[home + 3] == Piece(.rook, color),
           board[home + 1] == nil, board[home + 2] == nil,
           !isAttacked(home, by: them), !isAttacked(home + 1, by: them), !isAttacked(home + 2, by: them) {
            moves.append(Move(from: home, to: home + 2))
        }
        if castling.contains(qs), board[home - 4] == Piece(.rook, color),
           board[home - 1] == nil, board[home - 2] == nil, board[home - 3] == nil,
           !isAttacked(home, by: them), !isAttacked(home - 1, by: them), !isAttacked(home - 2, by: them) {
            moves.append(Move(from: home, to: home - 2))
        }
    }

    /// True if, after playing a pseudo-legal move, the mover's king is safe.
    public func isLegal(_ move: Move) -> Bool {
        let after = making(move)
        return !after.isInCheck(sideToMove)
    }

    public func legalMoves() -> [Move] {
        pseudoLegalMoves().filter(isLegal)
    }

    public func legalMoves(from sq: Int) -> [Move] {
        legalMoves().filter { $0.from == sq }
    }

    // MARK: Move classification

    public func isCapture(_ m: Move) -> Bool {
        board[m.to] != nil || isEnPassant(m)
    }

    public func isEnPassant(_ m: Move) -> Bool {
        board[m.from]?.kind == .pawn && m.to == enPassant && board[m.to] == nil && Square.file(m.from) != Square.file(m.to)
    }

    public func isCastle(_ m: Move) -> Bool {
        board[m.from]?.kind == .king && abs(m.to - m.from) == 2
    }

    /// The piece a move captures (handles en passant).
    public func capturedPiece(_ m: Move) -> Piece? {
        if isEnPassant(m) { return Piece(.pawn, sideToMove.opposite) }
        return board[m.to]
    }

    // MARK: Making moves

    public func making(_ m: Move) -> Position {
        var p = self
        guard let piece = board[m.from] else { return p }
        let captured = board[m.to]
        let ep = isEnPassant(m)

        p.board[m.from] = nil
        if ep {
            p.board[m.to - 8 * piece.color.forward] = nil
        }
        p.board[m.to] = m.promotion.map { Piece($0, piece.color) } ?? piece

        if piece.kind == .king && abs(m.to - m.from) == 2 {
            if m.to > m.from {
                p.board[m.from + 1] = p.board[m.from + 3]
                p.board[m.from + 3] = nil
            } else {
                p.board[m.from - 1] = p.board[m.from - 4]
                p.board[m.from - 4] = nil
            }
        }

        // Castling rights
        if piece.kind == .king { p.castling.subtract(CastlingRights.both(piece.color)) }
        for sq in [m.from, m.to] {
            switch sq {
            case 0: p.castling.remove(.whiteQueenside)
            case 7: p.castling.remove(.whiteKingside)
            case 56: p.castling.remove(.blackQueenside)
            case 63: p.castling.remove(.blackKingside)
            default: break
            }
        }

        p.enPassant = (piece.kind == .pawn && abs(m.to - m.from) == 16) ? (m.from + m.to) / 2 : nil
        p.halfmoveClock = (piece.kind == .pawn || captured != nil || ep) ? 0 : halfmoveClock + 1
        if sideToMove == .black { p.fullmoveNumber += 1 }
        p.sideToMove = sideToMove.opposite
        return p
    }

    /// Same position with the other side to move (used to ask "what would I threaten if I moved again?").
    public func passing() -> Position {
        var p = self
        p.sideToMove = sideToMove.opposite
        p.enPassant = nil
        return p
    }

    // MARK: Notation

    /// Standard algebraic notation (e.g. "Nf3", "exd5", "O-O", "e8=Q+").
    public func san(_ m: Move) -> String {
        guard let piece = board[m.from] else { return m.uci }
        var s: String
        if isCastle(m) {
            s = m.to > m.from ? "O-O" : "O-O-O"
        } else if piece.kind == .pawn {
            s = isCapture(m) ? Square.fileLetter(m.from) + "x" : ""
            s += Square.name(m.to)
            if let promo = m.promotion { s += "=" + promo.sanLetter }
        } else {
            s = piece.kind.sanLetter
            let others = legalMoves().filter {
                $0.to == m.to && $0.from != m.from && board[$0.from]?.kind == piece.kind
            }
            if !others.isEmpty {
                let sameFile = others.contains { Square.file($0.from) == Square.file(m.from) }
                let sameRank = others.contains { Square.rank($0.from) == Square.rank(m.from) }
                if !sameFile {
                    s += Square.fileLetter(m.from)
                } else if !sameRank {
                    s += "\(Square.rank(m.from) + 1)"
                } else {
                    s += Square.name(m.from)
                }
            }
            if isCapture(m) { s += "x" }
            s += Square.name(m.to)
        }
        let after = making(m)
        if after.inCheck {
            s += after.legalMoves().isEmpty ? "#" : "+"
        }
        return s
    }

    /// Finds a legal move from SAN or UCI text (handy for tests).
    public func move(fromText text: String) -> Move? {
        let legal = legalMoves()
        if let m = legal.first(where: { $0.uci == text }) { return m }
        let clean = text.replacingOccurrences(of: "+", with: "").replacingOccurrences(of: "#", with: "")
        return legal.first { san($0).replacingOccurrences(of: "+", with: "").replacingOccurrences(of: "#", with: "") == clean }
    }

    // MARK: Material & analysis helpers

    public func material(_ color: PieceColor) -> Int {
        board.reduce(0) { $0 + (($1?.color == color && $1?.kind != .king) ? $1!.value : 0) }
    }

    public func points(_ color: PieceColor) -> Int {
        board.reduce(0) { $0 + ($1?.color == color ? $1!.kind.points : 0) }
    }

    public var hasInsufficientMaterial: Bool {
        var minors = 0
        for p in board.compactMap({ $0 }) {
            switch p.kind {
            case .pawn, .rook, .queen: return false
            case .knight, .bishop: minors += 1
            case .king: break
            }
        }
        return minors <= 1
    }

    /// Static exchange evaluation: material gained by `side` (in centipawns) if it starts
    /// capturing on `sq` (optionally with the piece on `firstFrom`) and both sides keep
    /// recapturing with their least valuable piece while it pays to do so.
    public func staticExchange(on sq: Int, by side: PieceColor, firstFrom: Int? = nil) -> Int {
        guard let victim = board[sq], victim.color != side else { return 0 }
        var b = self
        var gains: [Int] = [victim.value]
        var mover = side
        var from: Int? = firstFrom ?? b.leastValuableAttacker(of: sq, by: side)
        guard let first = from, let firstPiece = b.board[first] else { return 0 }
        if firstPiece.kind == .king && b.isAttacked(sq, by: side.opposite) { return -100_000 }
        var onSquareValue = firstPiece.value
        b.board[sq] = firstPiece
        b.board[first] = nil
        mover = mover.opposite
        var depth = 0
        while true {
            from = b.leastValuableAttacker(of: sq, by: mover)
            guard let f = from, let attacker = b.board[f] else { break }
            if attacker.kind == .king && b.isAttacked(sq, by: mover.opposite) { break }
            depth += 1
            gains.append(onSquareValue - gains[depth - 1])
            onSquareValue = attacker.value
            b.board[sq] = attacker
            b.board[f] = nil
            mover = mover.opposite
        }
        while depth > 0 {
            gains[depth - 1] = -max(-gains[depth - 1], gains[depth])
            depth -= 1
        }
        return gains[0]
    }

    func leastValuableAttacker(of sq: Int, by color: PieceColor) -> Int? {
        attackers(of: sq, by: color).min { (board[$0]?.value ?? 0) < (board[$1]?.value ?? 0) }
    }

    /// A piece is "hanging" if the opponent can win material by capturing it.
    public func isHanging(_ sq: Int) -> Bool {
        guard let p = board[sq], p.kind != .king else { return false }
        guard isAttacked(sq, by: p.color.opposite) else { return false }
        // Ignore near-even swaps such as bishop-for-knight.
        return staticExchange(on: sq, by: p.color.opposite) > 50
    }

    public func hangingPieces(of color: PieceColor) -> [Int] {
        (0..<64).filter { board[$0]?.color == color && isHanging($0) }
            .sorted { (board[$0]?.value ?? 0) > (board[$1]?.value ?? 0) }
    }

    public func isDefended(_ sq: Int) -> Bool {
        guard let p = board[sq] else { return false }
        return !attackers(of: sq, by: p.color).isEmpty
    }

    /// Is the pawn on `sq` passed (no enemy pawns in front of it on its own or adjacent files)?
    public func isPassedPawn(_ sq: Int) -> Bool {
        guard let p = board[sq], p.kind == .pawn else { return false }
        let f = Square.file(sq), r = Square.rank(sq)
        for df in -1...1 {
            var rr = r + p.color.forward
            while let s = Square.index(file: f + df, rank: rr) {
                if board[s] == Piece(.pawn, p.color.opposite) { return false }
                rr += p.color.forward
            }
        }
        return true
    }

    public func pawns(onFile file: Int, color: PieceColor) -> Int {
        (0..<8).filter { board[$0 * 8 + file] == Piece(.pawn, color) }.count
    }
}
