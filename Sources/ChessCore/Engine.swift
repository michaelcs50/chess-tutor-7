import Foundation

public struct EngineSettings: Sendable, Hashable {
    /// Maximum search depth in plies.
    public var maxDepth: Int
    /// Wall-clock budget for the search (iterative deepening stops when it runs out).
    public var timeLimit: TimeInterval
    /// Random noise (centipawns) added to each root move's score before choosing.
    public var randomness: Int
    /// Probability of playing a random legal move instead of thinking.
    public var blunderChance: Double
    /// Search captures to the end of exchanges at the horizon.
    public var quiescence: Bool
    /// Score every root move exactly (needed for tutoring feedback).
    public var exactRootScores: Bool

    public init(maxDepth: Int, timeLimit: TimeInterval, randomness: Int = 0, blunderChance: Double = 0,
                quiescence: Bool = true, exactRootScores: Bool = false) {
        self.maxDepth = maxDepth
        self.timeLimit = timeLimit
        self.randomness = randomness
        self.blunderChance = blunderChance
        self.quiescence = quiescence
        self.exactRootScores = exactRootScores
    }

    /// The tutor always thinks at a solid, fixed strength regardless of the opponent's level.
    public static let tutor = EngineSettings(maxDepth: 3, timeLimit: 2.5, quiescence: true, exactRootScores: true)
}

public struct Analysis: Sendable {
    /// Best move found (nil only if there are no legal moves).
    public var bestMove: Move?
    /// Score of the best move from the side-to-move's point of view, in centipawns.
    public var score: Int
    /// Score of each root move (side-to-move's view). Exact if requested in settings.
    public var moveScores: [Move: Int]
    public var depth: Int
    public var nodes: Int

    /// Moves sorted best first.
    public var rankedMoves: [Move] {
        moveScores.keys.sorted { (moveScores[$0] ?? .min) > (moveScores[$1] ?? .min) }
    }
}

/// A small alpha-beta engine with quiescence search and piece-square tables.
/// Not a grandmaster, but plenty for teaching — and it can be dialled down.
public final class Engine {
    public static let mateScore = 100_000

    private var nodes = 0
    private var deadline = Date.distantFuture
    private var aborted = false
    private var settings = EngineSettings(maxDepth: 3, timeLimit: 2)

    public init() {}

    public static func isMateScore(_ s: Int) -> Bool { abs(s) > mateScore - 1000 }

    /// Moves until mate for a mate score (positive = we mate).
    public static func mateDistance(_ s: Int) -> Int { (mateScore - abs(s) + 1) / 2 }

    // MARK: Public API

    public func analyze(_ pos: Position, settings: EngineSettings) -> Analysis {
        self.settings = settings
        nodes = 0
        aborted = false
        deadline = Date().addingTimeInterval(settings.timeLimit)

        var rootMoves = pos.legalMoves()
        guard !rootMoves.isEmpty else {
            return Analysis(bestMove: nil, score: pos.inCheck ? -Engine.mateScore : 0, moveScores: [:], depth: 0, nodes: 0)
        }
        rootMoves = order(rootMoves, in: pos)

        var result = Analysis(bestMove: rootMoves[0], score: 0, moveScores: [:], depth: 0, nodes: 0)
        let exact = settings.exactRootScores || settings.randomness > 0

        for depth in 1...max(1, settings.maxDepth) {
            var scores: [Move: Int] = [:]
            var alpha = -Engine.mateScore - 1
            let beta = Engine.mateScore + 1
            var best: Move? = nil
            var bestScore = -Engine.mateScore - 1
            for m in rootMoves {
                let child = pos.making(m)
                let a = exact ? -Engine.mateScore - 1 : alpha
                let s = -negamax(child, depth: depth - 1, alpha: -beta, beta: -a, ply: 1)
                if aborted { break }
                scores[m] = s
                if s > bestScore { bestScore = s; best = m }
                if s > alpha { alpha = s }
            }
            if aborted && depth > 1 { break } // keep the last fully searched depth
            if let best {
                result = Analysis(bestMove: best, score: bestScore, moveScores: scores, depth: depth, nodes: nodes)
            }
            // Search the best moves first next iteration.
            rootMoves.sort { (scores[$0] ?? .min) > (scores[$1] ?? .min) }
            if aborted || Engine.isMateScore(bestScore) && bestScore > 0 { break }
        }
        result.nodes = nodes
        return result
    }

    /// Picks the move to actually play at the given settings (with level-based imperfection).
    public func chooseMove(_ pos: Position, settings: EngineSettings) -> (move: Move?, analysis: Analysis) {
        let legal = pos.legalMoves()
        if settings.blunderChance > 0, Double.random(in: 0..<1) < settings.blunderChance, let m = legal.randomElement() {
            let a = Analysis(bestMove: m, score: 0, moveScores: [:], depth: 0, nodes: 0)
            return (m, a)
        }
        let analysis = analyze(pos, settings: settings)
        guard settings.randomness > 0, !analysis.moveScores.isEmpty else { return (analysis.bestMove, analysis) }
        // Never randomize away a forced mate we have found.
        if Engine.isMateScore(analysis.score) && analysis.score > 0 { return (analysis.bestMove, analysis) }
        let noisy = analysis.moveScores.map { ($0.key, $0.value + Int.random(in: -settings.randomness...settings.randomness)) }
        let pick = noisy.max { $0.1 < $1.1 }?.0
        return (pick ?? analysis.bestMove, analysis)
    }

    // MARK: Search

    private func negamax(_ pos: Position, depth: Int, alpha: Int, beta: Int, ply: Int) -> Int {
        nodes += 1
        if nodes & 1023 == 0 && Date() > deadline { aborted = true }
        if aborted { return 0 }
        if pos.halfmoveClock >= 100 { return 0 }

        let inCheck = pos.inCheck
        var depth = depth
        if depth <= 0 {
            // Never stand still while in check: look at every escape.
            if inCheck && ply < 24 { depth = 1 } else {
                return settings.quiescence ? quiesce(pos, alpha: alpha, beta: beta, ply: ply) : Engine.evaluate(pos)
            }
        }

        var alpha = alpha
        var best = -Engine.mateScore - 1
        var legalCount = 0
        for m in order(pos.pseudoLegalMoves(), in: pos) {
            let child = pos.making(m)
            if child.isInCheck(pos.sideToMove) { continue }
            legalCount += 1
            let s = -negamax(child, depth: depth - 1, alpha: -beta, beta: -alpha, ply: ply + 1)
            if aborted { return 0 }
            if s > best { best = s }
            if s > alpha { alpha = s }
            if alpha >= beta { break }
        }
        if legalCount == 0 {
            return inCheck ? -(Engine.mateScore - ply) : 0
        }
        return best
    }

    private func quiesce(_ pos: Position, alpha: Int, beta: Int, ply: Int) -> Int {
        nodes += 1
        if nodes & 1023 == 0 && Date() > deadline { aborted = true }
        if aborted { return 0 }
        let stand = Engine.evaluate(pos)
        if stand >= beta || ply > 40 { return stand }
        var alpha = max(alpha, stand)
        for m in order(pos.pseudoLegalMoves(capturesOnly: true), in: pos) {
            // Delta pruning: skip captures that can't possibly raise alpha.
            let gain = (pos.capturedPiece(m)?.value ?? 0) + (m.promotion.map { $0.value - 100 } ?? 0)
            if stand + gain + 200 < alpha { continue }
            let child = pos.making(m)
            if child.isInCheck(pos.sideToMove) { continue }
            let s = -quiesce(child, alpha: -beta, beta: -alpha, ply: ply + 1)
            if aborted { return 0 }
            if s >= beta { return s }
            if s > alpha { alpha = s }
        }
        return alpha
    }

    /// MVV-LVA ordering: big captures with small pieces first, then promotions, then quiet moves.
    private func order(_ moves: [Move], in pos: Position) -> [Move] {
        func key(_ m: Move) -> Int {
            var k = 0
            if let victim = pos.capturedPiece(m) {
                k += 10_000 + victim.value * 10 - (pos[m.from]?.value ?? 0) / 10
            }
            if let promo = m.promotion { k += 9_000 + promo.value }
            if pos.isCastle(m) { k += 50 }
            return k
        }
        return moves.map { ($0, key($0)) }.sorted { $0.1 > $1.1 }.map { $0.0 }
    }

    // MARK: Evaluation

    /// Static evaluation from the side-to-move's point of view.
    public static func evaluate(_ pos: Position) -> Int {
        let s = evaluateWhite(pos)
        return pos.sideToMove == .white ? s : -s
    }

    /// Static evaluation from White's point of view, in centipawns.
    public static func evaluateWhite(_ pos: Position) -> Int {
        var score = 0
        var bishops = [0, 0]
        var nonPawnMaterial = 0
        var queens = 0
        for p in pos.board.compactMap({ $0 }) where p.kind != .pawn && p.kind != .king {
            nonPawnMaterial += p.value
            if p.kind == .queen { queens += 1 }
        }
        let endgame = queens == 0 || nonPawnMaterial <= 2 * 900 + 2 * 330

        for sq in 0..<64 {
            guard let p = pos.board[sq] else { continue }
            let idx = PST.index(sq, p.color)
            var v = p.kind == .king ? 0 : p.value
            switch p.kind {
            case .pawn: v += PST.pawn[idx]
            case .knight: v += PST.knight[idx]
            case .bishop: v += PST.bishop[idx]; bishops[p.color.rawValue] += 1
            case .rook: v += PST.rook[idx]
            case .queen: v += PST.queen[idx]
            case .king: v += endgame ? PST.kingEnd[idx] : PST.kingMiddle[idx]
            }
            score += p.color == .white ? v : -v
        }
        if bishops[0] >= 2 { score += 30 }
        if bishops[1] >= 2 { score -= 30 }
        return score
    }

    /// Positional bonus for a piece on a square (used by the tutor to explain "better square").
    public static func placementBonus(_ piece: Piece, at sq: Int, endgame: Bool = false) -> Int {
        let idx = PST.index(sq, piece.color)
        switch piece.kind {
        case .pawn: return PST.pawn[idx]
        case .knight: return PST.knight[idx]
        case .bishop: return PST.bishop[idx]
        case .rook: return PST.rook[idx]
        case .queen: return PST.queen[idx]
        case .king: return endgame ? PST.kingEnd[idx] : PST.kingMiddle[idx]
        }
    }
}

/// Piece-square tables (simplified evaluation function), written from White's view with a8 first.
enum PST {
    static func index(_ sq: Int, _ color: PieceColor) -> Int {
        let f = Square.file(sq), r = Square.rank(sq)
        return color == .white ? (7 - r) * 8 + f : r * 8 + f
    }

    static let pawn = [
        0, 0, 0, 0, 0, 0, 0, 0,
        50, 50, 50, 50, 50, 50, 50, 50,
        10, 10, 20, 30, 30, 20, 10, 10,
        5, 5, 10, 25, 25, 10, 5, 5,
        0, 0, 0, 20, 20, 0, 0, 0,
        5, -5, -10, 0, 0, -10, -5, 5,
        5, 10, 10, -20, -20, 10, 10, 5,
        0, 0, 0, 0, 0, 0, 0, 0,
    ]
    static let knight = [
        -50, -40, -30, -30, -30, -30, -40, -50,
        -40, -20, 0, 0, 0, 0, -20, -40,
        -30, 0, 10, 15, 15, 10, 0, -30,
        -30, 5, 15, 20, 20, 15, 5, -30,
        -30, 0, 15, 20, 20, 15, 0, -30,
        -30, 5, 10, 15, 15, 10, 5, -30,
        -40, -20, 0, 5, 5, 0, -20, -40,
        -50, -40, -30, -30, -30, -30, -40, -50,
    ]
    static let bishop = [
        -20, -10, -10, -10, -10, -10, -10, -20,
        -10, 0, 0, 0, 0, 0, 0, -10,
        -10, 0, 5, 10, 10, 5, 0, -10,
        -10, 5, 5, 10, 10, 5, 5, -10,
        -10, 0, 10, 10, 10, 10, 0, -10,
        -10, 10, 10, 10, 10, 10, 10, -10,
        -10, 5, 0, 0, 0, 0, 5, -10,
        -20, -10, -10, -10, -10, -10, -10, -20,
    ]
    static let rook = [
        0, 0, 0, 0, 0, 0, 0, 0,
        5, 10, 10, 10, 10, 10, 10, 5,
        -5, 0, 0, 0, 0, 0, 0, -5,
        -5, 0, 0, 0, 0, 0, 0, -5,
        -5, 0, 0, 0, 0, 0, 0, -5,
        -5, 0, 0, 0, 0, 0, 0, -5,
        -5, 0, 0, 0, 0, 0, 0, -5,
        0, 0, 0, 5, 5, 0, 0, 0,
    ]
    static let queen = [
        -20, -10, -10, -5, -5, -10, -10, -20,
        -10, 0, 0, 0, 0, 0, 0, -10,
        -10, 0, 5, 5, 5, 5, 0, -10,
        -5, 0, 5, 5, 5, 5, 0, -5,
        0, 0, 5, 5, 5, 5, 0, -5,
        -10, 5, 5, 5, 5, 5, 0, -10,
        -10, 0, 5, 0, 0, 0, 0, -10,
        -20, -10, -10, -5, -5, -10, -10, -20,
    ]
    static let kingMiddle = [
        -30, -40, -40, -50, -50, -40, -40, -30,
        -30, -40, -40, -50, -50, -40, -40, -30,
        -30, -40, -40, -50, -50, -40, -40, -30,
        -30, -40, -40, -50, -50, -40, -40, -30,
        -20, -30, -30, -40, -40, -30, -30, -20,
        -10, -20, -20, -20, -20, -20, -20, -10,
        20, 20, 0, 0, 0, 0, 20, 20,
        20, 30, 10, 0, 0, 10, 30, 20,
    ]
    static let kingEnd = [
        -50, -40, -30, -20, -20, -30, -40, -50,
        -30, -20, -10, 0, 0, -10, -20, -30,
        -30, -10, 20, 30, 30, 20, -10, -30,
        -30, -10, 30, 40, 40, 30, -10, -30,
        -30, -10, 30, 40, 40, 30, -10, -30,
        -30, -10, 20, 30, 30, 20, -10, -30,
        -30, -30, 0, 0, 0, 0, -30, -30,
        -50, -30, -30, -30, -30, -30, -30, -50,
    ]
}
